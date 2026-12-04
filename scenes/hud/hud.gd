extends CanvasLayer

enum Mode { STATS, SKILLS, PARTY }

const VIEW_W := 320
const ACTION_H := 144
const PANEL_H := 144
const FULL_H := 288
const SLOT_SIZE := Vector2(18, 18)
const SLOT_SHORT := ["WPN", "HED", "CHS", "HND", "LEG"]
const RARITY_COLORS := [
	Color("c8c8c8"), Color("4cd964"), Color("4a90e2"), Color("b45ce6"), Color("f5a623"),
]
const BG_DARK := Color("1a1c2c")
const BG_BUTTON := Color("333c57")
const BG_HOVER := Color("41496b")

@export var world: Node2D

@onready var panel: Control = %Panel
@onready var toggle_button: Button = %ToggleButton
@onready var hero_tabs: HBoxContainer = %HeroTabs
@onready var portrait: TextureRect = %Portrait
@onready var name_label: Label = %NameLabel
@onready var level_button: Button = %LevelButton
@onready var stats_label: Label = %StatsLabel
@onready var gear_slots: VBoxContainer = %GearSlots
@onready var inventory_grid: GridContainer = %InventoryGrid
@onready var inventory_scroll: ScrollContainer = %InventoryScroll
@onready var detail_popup: PanelContainer = %DetailPopup
@onready var detail_label: Label = %DetailLabel
@onready var stats_tab: Button = %StatsTab
@onready var skills_tab: Button = %SkillsTab
@onready var skill_list: VBoxContainer = %SkillList
@onready var skill_view: VBoxContainer = %SkillView
@onready var skill_title: Label = %SkillTitle
@onready var skill_desc: Label = %SkillDesc
@onready var upgrade_button: Button = %UpgradeButton
@onready var augment_list: VBoxContainer = %CapstoneList
@onready var stage_label: Label = %StageLabel
@onready var push_button: Button = %PushButton
@onready var party_tab: Button = %PartyTab
@onready var party_view: VBoxContainer = %PartyView
@onready var formation_row: HBoxContainer = %FormationRow
@onready var roster_grid: GridContainer = %RosterGrid
@onready var move_front_button: Button = %MoveFrontButton
@onready var move_back_button: Button = %MoveBackButton
@onready var remove_button: Button = %RemoveButton

var mode: Mode = Mode.STATS
var selected_skill: StringName = &"basic"
var selected_id: StringName = &""
var _px: int = 0
var _open: bool = true
var _killed: int = 0
var _total: int = 0
var _cd_timer: Timer


func _ready() -> void:
	toggle_button.pressed.connect(func(): set_panel_open(not _open))
	level_button.pressed.connect(func(): GameState.level_up(selected_id))
	inventory_scroll.resized.connect(_update_columns)
	stats_tab.pressed.connect(set_mode.bind(Mode.STATS))
	skills_tab.pressed.connect(set_mode.bind(Mode.SKILLS))
	upgrade_button.pressed.connect(_on_upgrade_pressed)
	stats_tab.button_pressed = true
	party_tab.pressed.connect(set_mode.bind(Mode.PARTY))
	move_front_button.pressed.connect(func(): GameState.move_in_party(_selected_hero_data(), -1))
	move_back_button.pressed.connect(func(): GameState.move_in_party(_selected_hero_data(), 1))
	remove_button.pressed.connect(func(): GameState.remove_from_party(_selected_hero_data()))
	set_mode(Mode.STATS)
	push_button.focus_mode = Control.FOCUS_NONE
	push_button.pressed.connect(GameState.resume_push)
	GameState.stage_changed.connect(_refresh_stage)
	world.stage_progress.connect(func(k: int, t: int):
		_killed = k
		_total = t
		_refresh_stage())
	_refresh_stage()
	
	GameState.party_changed.connect(_rebuild_tabs)
	
	# Deferred so Hero nodes re-apply their stats before we read them
	GameState.progress_changed.connect(func(_id): _refresh_hero.call_deferred())
	GameState.inventory_changed.connect(_refresh_inventory)
	GameState.currency_changed.connect(_update_level_button)
	_rebuild_tabs()
	_update_toggle_icon()
	_ready_cooldown_timer()
	#set_panel_open.call_deferred(true)


func set_panel_open(open: bool) -> void:
	_open = open
	panel.visible = open
	_update_toggle_icon()
	
	var win := get_window()
	if _px == 0:
		_px = maxi(1, roundi(float(win.size.x) / win.content_scale_size.x))
	
	var old_h: int = win.content_scale_size.y
	var new_h: int = ACTION_H + (PANEL_H if open else 0)
	
	win.content_scale_size = Vector2i(VIEW_W, new_h)
	win.size = Vector2i(VIEW_W * _px, new_h * _px)
	win.position.y += (old_h - new_h) * _px   # keep the bottom edge in place
	world.position.y = new_h - FULL_H


# Debug: F1 adds a random item to the bag. Remove once drops exist.
func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"test_inventory") and not event.is_echo():
		var slot := GearItem.Slot.values().pick_random() as GearItem.Slot
		var rarity := GearItem.Rarity.values().pick_random() as GearItem.Rarity
		var weapon_stat: StatBlock.Stat = [StatBlock.Stat.STRENGTH,
			StatBlock.Stat.INTELLIGENCE, StatBlock.Stat.AGILITY].pick_random()
		GameState.add_to_inventory(GearItem.roll(slot, rarity, 1, weapon_stat))


func _refresh_stage() -> void:
	var text := "%d-%d" % [GameState.chapter, GameState.stage]
	if GameState.is_boss_stage():
		text += " BOSS"
	if not GameState.auto_advance:
		text += " FARM"
	if _total > 0:
		text += "  %d/%d" % [_killed, _total]
	stage_label.text = text
	push_button.visible = not GameState.auto_advance


func _rebuild_tabs() -> void:
	for c in hero_tabs.get_children():
		c.queue_free()
	for hd in GameState.party:
		var b := Button.new()
		b.icon = _portrait_for(hd)
		b.expand_icon = true
		b.custom_minimum_size = Vector2(26, 26)
		b.pressed.connect(_select.bind(hd.id))
		hero_tabs.add_child(b)
	if not GameState.party.is_empty() \
			and not GameState.party.any(func(h: HeroData): return h.id == selected_id):
		selected_id = GameState.party[0].id
	
	_refresh_hero.call_deferred()
	if _cd_timer != null and _cd_timer.is_stopped():
		_cd_timer.start()


func _update_columns() -> void:
	var sep: int = inventory_grid.get_theme_constant("h_separation")
	var usable: float = inventory_scroll.size.x - 6.0   # leave room for the scrollbar
	var step: float = SLOT_SIZE.x + sep
	inventory_grid.columns = maxi(1, int(usable / step))


func _select(id: StringName) -> void:
	selected_id = id
	selected_skill = &"basic"
	_refresh_hero()


func _portrait_for(hd: HeroData) -> Texture2D:
	if hd.portrait != null:
		return hd.portrait
	if hd.sprite_frames != null and hd.sprite_frames.has_animation(&"idle"):
		return hd.sprite_frames.get_frame_texture(&"idle", 0)
	return null


func _refresh_hero() -> void:
	var hd: HeroData = GameState.hero_db.get(selected_id)
	if hd == null:
		return
	portrait.texture = _portrait_for(hd)
	name_label.text = hd.display_name
	_update_level_button()
	_refresh_stats()
	_refresh_slots()
	_refresh_inventory()
	
	if mode == Mode.SKILLS:
		_refresh_skills()
	
	if mode == Mode.PARTY:
		_refresh_party_view()


# Connected to currency_changed, which fires every frame, so only touch the button when needed.
func _update_level_button(_amount: float = 0.0) -> void:
	if selected_id == &"":
		return
	var cost: float = GameState.level_up_cost(selected_id)
	var text := "Lv %d  (%d)" % [GameState.get_progress(selected_id).level, int(cost)]
	if level_button.text != text:
		level_button.text = text
	level_button.disabled = GameState.currency < cost


func _refresh_stats() -> void:
	var hero := _find_hero(selected_id)
	if hero == null:
		stats_label.text = ""
		return
	stats_label.text = "HP %d  DMG %d\nDEF %d  SPD %.2f\nCRIT %d%% x%.2f" % [
		roundi(hero.max_health), roundi(hero.attack_damage),
		roundi(hero.stats.get_stat(StatBlock.Stat.DEFENSE)), hero.attack_speed,
		roundi(hero.crit_chance * 100.0), hero.crit_damage,
	]


func _find_hero(id: StringName) -> Hero:
	for n in get_tree().get_nodes_in_group("heroes"):
		var h := n as Hero
		if h != null and h.data != null and h.data.id == id:
			return h
	return null


func _refresh_slots() -> void:
	_hide_detail()
	
	for c in gear_slots.get_children():
		c.queue_free()
	var p: HeroProgress = GameState.get_progress(selected_id)
	for slot in GearItem.Slot.values():
		var b := Button.new()
		b.custom_minimum_size = SLOT_SIZE
		b.text = SLOT_SHORT[slot]
		if p.equipment.has(slot):
			var item: GearItem = p.equipment[slot]
			b.self_modulate = RARITY_COLORS[item.rarity]
			_hook_hover(b, item.describe())
			b.pressed.connect(GameState.unequip_slot.bind(selected_id, slot))
		else:
			b.self_modulate = Color(1, 1, 1, 0.4)
			_hook_hover(b, "Empty %s slot" % GearItem.SLOT_NAMES[slot])
		gear_slots.add_child(b)


func _refresh_inventory() -> void:
	_hide_detail()
	
	for c in inventory_grid.get_children():
		c.queue_free()
	for item in GameState.inventory:
		var b := Button.new()
		b.custom_minimum_size = SLOT_SIZE
		b.text = SLOT_SHORT[item.slot]
		b.self_modulate = RARITY_COLORS[item.rarity]
		b.disabled = not GameState.can_equip(selected_id, item)
		_hook_hover(b, item.describe())
		b.pressed.connect(GameState.equip_item.bind(selected_id, item))
		inventory_grid.add_child(b)


func set_mode(m: Mode) -> void:
	mode = m
	stats_label.visible = m == Mode.STATS
	inventory_scroll.visible = m == Mode.STATS
	skill_list.visible = m == Mode.SKILLS
	skill_view.visible = m == Mode.SKILLS
	party_view.visible = m == Mode.PARTY
	_hide_detail()
	if m == Mode.SKILLS:
		_refresh_skills()
	elif m == Mode.PARTY:
		_refresh_party_view()


func _selected_hero_data() -> HeroData:
	return GameState.hero_db.get(selected_id)


func _ready_cooldown_timer() -> void:
	_cd_timer = Timer.new()
	_cd_timer.wait_time = 1.0
	_cd_timer.timeout.connect(_on_cd_tick)
	add_child(_cd_timer)


func _on_cd_tick() -> void:
	if mode == Mode.PARTY:
		_refresh_party_view()
	var any_left := false
	for hd in GameState.roster:
		if GameState.readd_cooldown_left(hd) > 0.0:
			any_left = true
	if not any_left:
		_cd_timer.stop()


func _refresh_party_view() -> void:
	_hide_detail()
	_clear(formation_row)
	for i in range(GameState.MAX_PARTY_SIZE - 1, -1, -1):
		var b := Button.new()
		b.custom_minimum_size = Vector2(26, 26)
		b.focus_mode = Control.FOCUS_NONE
		b.toggle_mode = true
		if i < GameState.party.size():
			var hd: HeroData = GameState.party[i]
			b.icon = _portrait_for(hd)
			b.expand_icon = true
			b.button_pressed = hd.id == selected_id
			b.pressed.connect(_select.bind(hd.id))
			_hook_hover(b, "%d. %s" % [i + 1, hd.display_name])
		else:
			b.text = "+"
			b.disabled = true
		formation_row.add_child(b)
	
	_clear(roster_grid)
	
	for hd in GameState.roster:
		if GameState.party.has(hd):
			continue
		var b := Button.new()
		b.custom_minimum_size = Vector2(26, 26)
		b.focus_mode = Control.FOCUS_NONE
		b.icon = _portrait_for(hd)
		b.expand_icon = true
		var left: float = GameState.readd_cooldown_left(hd)
		b.disabled = GameState.party.size() >= GameState.MAX_PARTY_SIZE or left > 0.0
		if left > 0.0:
			b.text = str(ceili(left))
		b.pressed.connect(func(): GameState.add_to_party(hd))
		_hook_hover(b, hd.display_name)
		roster_grid.add_child(b)
	
	var idx: int = GameState.party.find(_selected_hero_data())
	move_front_button.disabled = idx <= 0
	move_back_button.disabled = idx < 0 or idx >= GameState.party.size() - 1
	remove_button.disabled = GameState.party.size() <= 1


func _refresh_skills() -> void:
	_clear(skill_list)
	var hd: HeroData = _selected_hero_data()
	if hd == null:
		return
	_add_skill_row("basic", "ATK", "BASIC")
	for a in hd.abilities:
		var rank: int = GameState.get_progress(selected_id).get_ability_level(a.id)
		var tag: String = "ULT" if a.slot == AbilityData.Slot.ULT else "SKL"
		_add_skill_row(a.id, "%s R%d" % [tag, rank], a.display_name)
	_refresh_skill_view()


func _add_skill_row(id: StringName, label: String, _tooltip: String) -> void:
	var b := Button.new()
	b.text = label
	b.focus_mode = Control.FOCUS_NONE
	b.toggle_mode = true
	b.button_pressed = (id == selected_skill)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(func():
		selected_skill = id
		_refresh_skills())
	skill_list.add_child(b)


func _refresh_skill_view() -> void:
	_clear(augment_list)
	var hd: HeroData = _selected_hero_data()
	var hero := _find_hero(selected_id)
	if hd == null or hero == null:
		return
	
	if selected_skill == &"basic":
		skill_title.text = "BASIC ATTACK"
		skill_desc.text = "DMG %d  SPD %.2f\nCRIT %d%% x%.2f\nScales with level and gear." % [
			roundi(hero.attack_damage), hero.attack_speed,
			roundi(hero.crit_chance * 100.0), hero.crit_damage]
		upgrade_button.hide()
		return
	
	var data: AbilityData = null
	var state: AbilityState = null
	for s in hero.abilities:
		if s.data.id == selected_skill:
			data = s.data
			state = s
	if data == null:
		return
	
	var p: HeroProgress = GameState.get_progress(selected_id)
	var rank: int = p.get_ability_level(data.id)
	skill_title.text = "%s  R%d/%d" % [data.display_name.to_upper(), rank, data.max_level]
	skill_desc.text = data.describe(state.params)
	
	upgrade_button.show()
	var cost: float = GameState.ability_rank_cost(selected_id, data.id)
	upgrade_button.text = "MAX" if rank >= data.max_level else "RANK UP (%d)" % int(cost)
	upgrade_button.disabled = rank >= data.max_level or GameState.currency < cost
	
	var chosen: Array = p.augments.get(data.id, [])
	for aug in data.augments:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var blocked: bool = false
		for other in data.augments:
			if aug.group != &"" and other != aug and other.group == aug.group and chosen.has(other.id):
				blocked = true
		if chosen.has(aug.id):
			b.text = "* " + aug.display_name
			_style_slot(b, RARITY_COLORS[4])
		elif rank < aug.required_level:
			b.text = "R%d: ???" % aug.required_level
			b.disabled = true
		else:
			b.text = aug.display_name
			b.disabled = blocked
		if not b.disabled and not chosen.has(aug.id):
			b.pressed.connect(func(): GameState.choose_augment(selected_id, data, aug))
		_hook_hover(b, aug.description)
		augment_list.add_child(b)


func _on_upgrade_pressed() -> void:
	var data: AbilityData = null
	for a in _selected_hero_data().abilities:
		if a.id == selected_skill:
			data = a
	if data != null:
		GameState.upgrade_ability(selected_id, data)


func _clear(container: Node) -> void:
	for c in container.get_children():
		container.remove_child(c)
		c.queue_free()


func _box(bg: Color, border: Color, margin: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(0)
	sb.anti_aliasing = false
	sb.set_content_margin_all(margin)
	return sb


func _style_slot(b: Button, border: Color, dim: bool = false) -> void:
	var bg: Color = BG_DARK if dim else BG_BUTTON
	b.add_theme_stylebox_override("normal", _box(bg, border))
	b.add_theme_stylebox_override("hover", _box(BG_HOVER, border.lightened(0.3)))
	b.add_theme_stylebox_override("pressed", _box(BG_DARK, border))
	b.add_theme_stylebox_override("disabled", _box(BG_DARK, border.darkened(0.6)))


func _update_toggle_icon() -> void:
	toggle_button.text = "-" if _open else "+"


func _show_detail(anchor: Control, text: String) -> void:
	detail_label.text = text
	detail_popup.reset_size()
	detail_popup.show()
	
	var view: Vector2 = get_viewport().get_visible_rect().size
	var r: Rect2 = anchor.get_global_rect()
	var sz: Vector2 = detail_popup.get_combined_minimum_size()
	
	# Below the slot if it fits, otherwise above, so the hovered slot is never covered
	var pos := Vector2(r.position.x, r.end.y + 2.0)
	if pos.y + sz.y > view.y:
		pos.y = r.position.y - sz.y - 2.0
	pos.x = clampf(pos.x, 0.0, view.x - sz.x)
	pos.y = maxf(pos.y, 0.0)
	detail_popup.position = pos


func _hide_detail() -> void:
	detail_popup.hide()


func _hook_hover(b: Button, text: String) -> void:
	b.mouse_entered.connect(_show_detail.bind(b, text))
	b.mouse_exited.connect(_hide_detail)
