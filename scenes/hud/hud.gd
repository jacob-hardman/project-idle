extends CanvasLayer

enum Mode { STATS, SKILLS, PARTY, WORLD }
enum BagTab { LOOT, THEMES }

const VIEW_W := 320
const ACTION_H := 144
const PANEL_H := 144
const FULL_H := 288
const BAG_MAX_COLUMNS := 6
const SLOT_SIZE := Vector2(24, 24)
const TOAST_TIME := 2.5
const SLOT_SHORT := ["WPN", "HED", "CHS", "HND", "LEG", "BTS"]
const GEAR_SLOT_SIZE := Vector2(18, 18)   # wide enough for 3 letters in Silkscreen 8
const GEAR_LEFT := [GearItem.Slot.HANDS, GearItem.Slot.LEGS, GearItem.Slot.BOOTS]
const GEAR_RIGHT := [GearItem.Slot.WEAPON, GearItem.Slot.HEAD, GearItem.Slot.CHEST]
const RARITY_COLORS := [
	Color("c8c8c8"), Color("4cd964"), 
	Color("4a90e2"), Color("b45ce6"), 
	Color("f5a623"), Color("4ae0d0"), 
	Color("ff5a7a"),
]

const CURRENCIES := [
	# id, icon path, tooltip name, hide_if_zero
	[&"bits", "res://assets/art/ui/bits.png", "BITS", false],
	[&"keys", "res://assets/art/ui/dungeon-key.png", "DUNGEON KEYS", false],
]
const CHEST_BTN_SIZE := Vector2(34, 24)    # taller chest buttons
const CHEST_ICON_W := 16
const CURRENCY_TEXT_COLOR := Color("f4f4f4")      # theme text; try f5c66b for gold-tinted counts
const CURRENCY_OUTLINE_COLOR := Color("1a1c2c")   # darkest palette color

@export var world: Node2D

@onready var starter_picker: PanelContainer = %StarterPicker
@onready var starter_row: HBoxContainer = %StarterRow
@onready var roster_action: Button = %RosterActionButton
@onready var starter_preview_area: Control = %StarterPreviewArea
@onready var starter_preview_sprite: AnimatedSprite2D = %HeroPreviewSprite
@onready var starter_hero_name: Label = %StarterHeroName
@onready var starter_role_label: Label = %StarterRoleLabel
@onready var starter_description: Label = %StarterDescription
@onready var starter_formation_row: HBoxContainer = %FormationRow2
@onready var formation_position_label: Label = %FormationPositionLabel
@onready var confirm_starter_button: Button = %ConfirmStarterButton

@onready var panel: Control = %Panel

@onready var toggle_button: Button = %ToggleButton
@onready var close_button: Button = %CloseButton

@onready var hero_tabs: HBoxContainer = %HeroTabs
@onready var portrait: TextureRect = %Portrait
@onready var name_label: Label = %NameLabel
@onready var level_label: Label = %LevelLabel
@onready var xp_bar: ProgressBar = %XpBar
@onready var stats_label: Label = %StatsLabel
@onready var stats_tab: Button = %StatsTab

@onready var gear_left: VBoxContainer = %GearLeft
@onready var gear_right: VBoxContainer = %GearRight

@onready var inventory_grid: GridContainer = %InventoryGrid
@onready var inventory_scroll: ScrollContainer = %InventoryScroll

@onready var currency_bar: HBoxContainer = %CurrencyBar
@onready var detail_popup: PanelContainer = %DetailPopup
@onready var detail_label: Label = %DetailLabel

@onready var header_panel: PanelContainer = %HeaderPanel
@onready var skill_rank: Label = %SkillRank
@onready var description_panel: PanelContainer = %DescriptionPanel
@onready var next_rank_panel: PanelContainer = %NextRankPanel
@onready var capstone_panel: PanelContainer = %CapstonePanel
@onready var skills_tab: Button = %SkillsTab
@onready var skill_scroll: ScrollContainer = %SkillScroll
@onready var skill_list: HBoxContainer = %SkillList
@onready var skill_view: VBoxContainer = %SkillView
@onready var skill_title: Label = %SkillTitle
@onready var skill_desc: Label = %SkillDesc
@onready var rank_label: Label = %RankLabel
@onready var capstone_header: Label = %CapstoneHeader
@onready var augment_list: VBoxContainer = %CapstoneList

@onready var stage_label: Label = %StageLabel
@onready var farm_button: Button = %FarmButton
@onready var push_button: Button = %PushButton
@onready var stage_progress: ProgressBar = %StageProgress

@onready var party_view: VBoxContainer = %PartyView
@onready var formation_row: HBoxContainer = %FormationRow
@onready var roster_grid: GridContainer = %RosterGrid
@onready var move_front_button: Button = %MoveFrontButton
@onready var move_back_button: Button = %MoveBackButton
@onready var remove_button: Button = %RemoveButton

@onready var party_button: Button = %PartyButton
@onready var bags_button: Button = %BagsButton
@onready var world_button: Button = %WorldButton
@onready var world_view: VBoxContainer = %WorldView
@onready var world_title: Label = %WorldTitle
@onready var stage_grid: GridContainer = %StageGrid

@onready var bag_view: VBoxContainer = %BagView
@onready var loot_tab: Button = %LootTab
@onready var forge_tab: Button = %ForgeTab
@onready var themes_tab: Button = %ThemesTab
@onready var theme_scroll: ScrollContainer = %ThemeScroll
@onready var _theme_row: HFlowContainer = %ThemeRow

var mode: Mode = Mode.STATS
var selected_skill: StringName = &"basic"
var selected_id: StringName = &""
var _px: int = 0
var _open: bool = true
var _killed: int = 0
var _total: int = 0
var _bar_tween: Tween
var _cd_timer: Timer
var roster_pick: HeroData = null

var _currency_slots: Dictionary = {}   # id -> Control
var _chest_buttons: Dictionary = {}   # chest id -> Button
var _toast_timer: Timer
var _starter_selected: HeroData = null
var _quit_dialog: Control
var _compare_popup: GearComparePopup

var _view_chapter: int = 1    # chapter shown in the World tab
var _seen_chapter: int = 0    # last GameState.chapter the tab synced to
var _prev_chapter_button: Button
var _next_chapter_button: Button

var _node_panel: AbilityNodePanel
var _view_row: HBoxContainer
var _info_button: Button
var _tree_button: Button
var _show_tree: bool = true

var _stats_panel: StatsPanel

var BG_DARK := Color("1a1c2c")
var BG_BUTTON := Color("333c57")
var BG_HOVER := Color("41496b")
var _skin: HudSkin

var _portrait_frame: HudFrame
var _tab_frame: HudFrame


func _ready() -> void:
	roster_action.focus_mode = Control.FOCUS_NONE
	roster_action.pressed.connect(_on_roster_action)
	GameState.roster_changed.connect(func(): if mode == Mode.PARTY: _refresh_party_view())
	GameState.currency_changed.connect(func(_a): if mode == Mode.PARTY: _update_roster_action())
	GameState.wallet_changed.connect(_update_chests)
	
	toggle_button.pressed.connect(func(): set_panel_open(not _open))
	
	# Created before the quit dialog so the dialog still draws on top.
	_compare_popup = GearComparePopup.new()
	add_child(_compare_popup)
	
	close_button.pressed.connect(_open_quit_dialog)
	_build_quit_dialog()
	
	starter_preview_area.resized.connect(_center_starter_sprite)
	confirm_starter_button.focus_mode = Control.FOCUS_NONE
	confirm_starter_button.disabled = true
	confirm_starter_button.pressed.connect(_confirm_starter)
	
	inventory_scroll.resized.connect(_update_columns)
	
	skills_tab.pressed.connect(set_mode.bind(Mode.SKILLS))
	stats_tab.button_pressed = true
	party_button.pressed.connect(set_mode.bind(Mode.PARTY))
	bags_button.pressed.connect(_show_bags)
	world_button.pressed.connect(set_mode.bind(Mode.WORLD))
	GameState.stage_changed.connect(func(): if mode == Mode.WORLD: _refresh_world_view())
	move_front_button.pressed.connect(func(): GameState.move_in_party(_selected_hero_data(), -1))
	move_back_button.pressed.connect(func(): GameState.move_in_party(_selected_hero_data(), 1))
	remove_button.pressed.connect(func(): GameState.remove_from_party(_selected_hero_data()))
	
	_build_chapter_selector() 
	_build_bag_tabs()
	
	set_mode(Mode.STATS)
	
	var mode_group := ButtonGroup.new()
	for b: Button in [farm_button, push_button]:
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.button_group = mode_group
	farm_button.pressed.connect(GameState.stop_push)
	push_button.pressed.connect(GameState.resume_push)
	
	GameState.stage_changed.connect(_refresh_stage)
	world.stage_progress.connect(func(k: int, t: int):
		_killed = k
		_total = t
		_refresh_stage())
	_refresh_stage()
	
	GameState.party_changed.connect(_rebuild_tabs)
	_build_currency_bar()
	GameState.xp_changed.connect(_update_level_display)
	GameState.wallet_changed.connect(_update_currency_bar)
	GameState.currency_changed.connect(func(_a): _update_currency_bar())
	# Deferred so Hero nodes re-apply their stats before we read them
	GameState.progress_changed.connect(func(_id): _refresh_hero.call_deferred())
	GameState.inventory_changed.connect(_refresh_inventory)
	_rebuild_tabs()
	_update_toggle_icon()
	_ready_cooldown_timer()
	_style_skill_panels()
	
	_build_node_panel()
	
	_build_stats_panel()
	
	gear_left.add_theme_constant_override("separation", 1)
	gear_right.add_theme_constant_override("separation", 1)
	
	_toast_timer = Timer.new()
	_toast_timer.one_shot = true
	_toast_timer.timeout.connect(_hide_detail)
	add_child(_toast_timer)
	
	starter_picker.visible = GameState.roster.is_empty()
	if starter_picker.visible:
		_build_starter_picker()
	
	_skin = HudSkin.new()
	add_child(_skin)
	_skin.setup(self, panel)
	
	GameState.hud_theme_changed.connect(_apply_hud_theme)
	
	_portrait_frame = HudFrame.new()
	portrait.add_child(_portrait_frame)
	_apply_hud_theme()
	#set_panel_open.call_deferred(true)


func _build_starter_picker() -> void:
	_clear(starter_row)
	_clear(starter_formation_row)
	
	_starter_selected = null
	
	starter_hero_name.text = "SELECT A HERO"
	starter_role_label.text = ""
	starter_description.text = ""
	
	starter_preview_sprite.stop()
	starter_preview_sprite.sprite_frames = null
	starter_preview_sprite.hide()
	
	formation_position_label.text = ""
	confirm_starter_button.disabled = true
	
	var group := ButtonGroup.new()
	
	for hd in GameState.all_heroes_sorted():
		if hd.unlock != HeroData.Unlock.STARTER:
			continue
		
		var b := Button.new()
		b.custom_minimum_size = Vector2(44, 44)
		b.focus_mode = Control.FOCUS_NONE
		b.toggle_mode = true
		b.button_group = group
		b.icon = _portrait_for(hd)
		b.expand_icon = true
		
		b.pressed.connect(_preview_starter.bind(hd))
		
		_hook_hover(b, "%s\n%s" % [hd.display_name, hd.bio])
		starter_row.add_child(b)
	
	_build_starter_formation()


func _build_starter_formation() -> void:
	_clear(starter_formation_row)
	
	var positions := [
		"FRONT",
		"MID-FRONT",
		"MID-BACK",
		"BACK"
	]
	
	for position in range(4, 0, -1):
		var slot := PanelContainer.new()
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.custom_minimum_size = Vector2(0, 25)
		
		var content := VBoxContainer.new()
		content.add_theme_constant_override("separation", 0)
		content.alignment = BoxContainer.ALIGNMENT_CENTER
		slot.add_child(content)
		
		var number := Label.new()
		number.text = str(position)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		number.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(number)
		
		var position_label := Label.new()
		position_label.text = positions[position - 1]
		position_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		position_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(position_label)
		
		slot.add_theme_stylebox_override(
			"panel",
			_box(BG_DARK, Color("41496b"), 2)
		)
		
		starter_formation_row.add_child(slot)


func _preview_starter(hd: HeroData) -> void:
	_starter_selected = hd
	
	starter_hero_name.text = hd.display_name.to_upper()
	starter_role_label.text = hd.role_name.to_upper()
	starter_description.text = hd.bio
	
	if hd.sprite_frames != null \
			and hd.sprite_frames.has_animation(&"idle"):
		
		starter_preview_sprite.sprite_frames = hd.sprite_frames
		starter_preview_sprite.animation = &"idle"
		starter_preview_sprite.frame = 0
		starter_preview_sprite.show()
		starter_preview_sprite.play(&"idle")
	else:
		starter_preview_sprite.stop()
		starter_preview_sprite.hide()
	
	_center_starter_sprite()
	_update_starter_formation(hd)
	
	formation_position_label.text = "SUGGESTED POSITION: %d — %s" % [
		hd.suggested_party_position,
		_starter_position_name(hd.suggested_party_position)
	]
	
	confirm_starter_button.disabled = false


func _starter_position_name(position: int) -> String:
	var names := [
		"FRONT",
		"MID-FRONT",
		"MID-BACK",
		"BACK"
	]
	
	return names[clampi(position - 1, 0, 3)]


func _update_starter_formation(hd: HeroData) -> void:
	for i in range(starter_formation_row.get_child_count()):
		var slot := starter_formation_row.get_child(i) as PanelContainer
		
		var position := 4 - i
		var selected := position == hd.suggested_party_position
		
		var bg := BG_BUTTON if selected else BG_DARK
		var border := Color("e5bc70") if selected else Color("41496b")
		
		slot.add_theme_stylebox_override(
			"panel",
			_box(bg, border, 2)
		)


func _confirm_starter() -> void:
	if _starter_selected == null:
		return
	
	GameState.choose_starter(_starter_selected)
	starter_picker.hide()


func _center_starter_sprite() -> void:
	starter_preview_sprite.position = starter_preview_area.size / 2.0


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


# Puts < > around the existing WorldTitle label.
func _build_chapter_selector() -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	row.add_theme_constant_override("separation", 6)
	
	var parent := world_title.get_parent()
	var index := world_title.get_index()
	parent.add_child(row)
	parent.move_child(row, index)
	
	_prev_chapter_button = _make_chapter_button("<", -1)
	_next_chapter_button = _make_chapter_button(">", 1)
	row.add_child(_prev_chapter_button)
	world_title.reparent(row, false)
	row.add_child(_next_chapter_button)


func _make_chapter_button(text: String, dir: int) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(16, 16)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(_change_chapter.bind(dir))
	return b


func _change_chapter(dir: int) -> void:
	_view_chapter = clampi(_view_chapter + dir, 1, GameState.best_chapter)
	_refresh_world_view()


func _refresh_world_view() -> void:
	# Jump to the current chapter only when it changes, so clearing a farm
	# stage doesn't yank you away from the chapter you're browsing.
	if GameState.chapter != _seen_chapter:
		_seen_chapter = GameState.chapter
		_view_chapter = GameState.chapter
	
	_clear(stage_grid)
	world_title.text = "CHAPTER %d" % _view_chapter
	_prev_chapter_button.disabled = _view_chapter <= 1
	_next_chapter_button.disabled = _view_chapter >= GameState.best_chapter
	
	var shown: int = _view_chapter
	var frontier: int = GameState.stage_index(GameState.best_chapter, GameState.best_stage)
	for s in range(1, GameState.STAGES_PER_CHAPTER + 1):
		var b := Button.new()
		b.custom_minimum_size = Vector2(26, 20)
		b.focus_mode = Control.FOCUS_NONE
		b.text = "B" if s == 10 else ("M" if s == 5 else str(s))
		b.disabled = GameState.stage_index(shown, s) > frontier
		if shown == GameState.chapter and s == GameState.stage:
			_style_slot(b, RARITY_COLORS[4])   # gold frame on the current stage
		b.pressed.connect(func(): GameState.travel_to(shown, s))
		stage_grid.add_child(b)


func _difficulty_name() -> String:
	return "NORMAL"   # later: GameState.difficulty_name()


func _refresh_stage() -> void:
	var text := "%d-%d" % [GameState.chapter, GameState.stage]
	if GameState.is_boss_stage():
		text += " BOSS"
	elif GameState.stage == 5:
		text += " MINI"
	text += "  " + _difficulty_name()
	if stage_label.text != text:
		stage_label.text = text
	
	_refresh_stage_progress()
	
	var pushing: bool = GameState.auto_advance
	push_button.set_pressed_no_signal(pushing)
	farm_button.set_pressed_no_signal(not pushing)


func _refresh_stage_progress() -> void:
	var max_v: float = maxf(1.0, float(_total))
	if stage_progress.max_value != max_v:
		stage_progress.max_value = max_v
	var target: float = float(_killed)
	if is_equal_approx(stage_progress.value, target):
		return
	if _bar_tween != null and _bar_tween.is_valid():
		_bar_tween.kill()
	if target < stage_progress.value:
		stage_progress.value = target
	else:
		_bar_tween = create_tween()
		_bar_tween.tween_property(stage_progress, "value", target, 0.15)


func _rebuild_tabs() -> void:
	for c in hero_tabs.get_children():
		hero_tabs.remove_child(c)
		c.queue_free()
	
	# Empty slots on the left, matching open slots at the back of the line
	for i in range(GameState.party.size(), GameState.MAX_PARTY_SIZE):
		var empty := Button.new()
		empty.custom_minimum_size = Vector2(26, 26)
		empty.disabled = true
		empty.focus_mode = Control.FOCUS_NONE
		hero_tabs.add_child(empty)
	
	# Heroes back to front, so index 0 (the front hero) is the rightmost tab
	for i in range(GameState.party.size() - 1, -1, -1):
		var hd: HeroData = GameState.party[i]
		var b := Button.new()
		b.icon = _portrait_for(hd)
		b.expand_icon = true
		b.custom_minimum_size = Vector2(26, 26)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_select.bind(hd.id))
		b.set_meta(&"hero_id", hd.id)
		hero_tabs.add_child(b)
	
	if not GameState.party.is_empty() \
			and not GameState.party.any(func(h: HeroData): return h.id == selected_id):
		selected_id = GameState.party[0].id
	
	_refresh_hero.call_deferred()
	if _cd_timer != null and _cd_timer.is_stopped():
		_cd_timer.start()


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
	_update_level_display()
	_refresh_stats()
	_refresh_slots()
	_refresh_inventory()
	
	if mode == Mode.SKILLS:
		_refresh_skills()
	
	if mode == Mode.PARTY:
		_refresh_party_view()
	
	if mode == Mode.WORLD:
		_refresh_world_view()
	
	_update_frames()


func _update_frames() -> void:
	var style := HudThemeData.by_id(GameState.hud_theme_id).frame_style
	_portrait_frame.set_style(style)
	
	if is_instance_valid(_tab_frame):
		_tab_frame.queue_free()
	for b in hero_tabs.get_children():
		if b.get_meta(&"hero_id", &"") == selected_id:
			_tab_frame = HudFrame.new()
			b.add_child(_tab_frame)
			_tab_frame.set_style(style)


func _update_level_display(_id: StringName = &"") -> void:
	if selected_id == &"":
		return
	var p: HeroProgress = GameState.get_progress(selected_id)
	var maxed: bool = p.level >= GameState.MAX_LEVEL
	var text := "LV %d%s" % [p.level, " MAX" if maxed else ""]
	if level_label.text != text:
		level_label.text = text
		if _skin != null:
			_skin.pop(level_label, 1.3)
	xp_bar.max_value = GameState.xp_to_next(p.level)
	xp_bar.value = xp_bar.max_value if maxed else p.xp


func _refresh_stats() -> void:
	_stats_panel.set_hero(_find_hero(selected_id))


func _find_hero(id: StringName) -> Hero:
	for n in get_tree().get_nodes_in_group("heroes"):
		var h := n as Hero
		if h != null and h.data != null and h.data.id == id:
			return h
	return null


func _refresh_slots() -> void:
	_hide_detail()
	_clear(gear_left)    # remove_child + queue_free, as the other rebuilds do
	_clear(gear_right)
	
	var p: HeroProgress = GameState.get_progress(selected_id)
	for slot: GearItem.Slot in GEAR_LEFT:
		gear_left.add_child(_make_gear_button(p, slot))
	for slot: GearItem.Slot in GEAR_RIGHT:
		gear_right.add_child(_make_gear_button(p, slot))


func _make_gear_button(p: HeroProgress, slot: GearItem.Slot) -> Button:
	var b := Button.new()
	b.custom_minimum_size = GEAR_SLOT_SIZE
	b.focus_mode = Control.FOCUS_NONE
	
	if p.equipment.has(slot):
		var item: GearItem = p.equipment[slot]
		_set_gear_art(b, item)
		b.mouse_entered.connect(_show_item_card.bind(
			b, item, "EQUIPPED", GearComparePopup.COL_DIM))
		b.mouse_exited.connect(_hide_detail)
		b.pressed.connect(GameState.unequip_slot.bind(selected_id, slot))
	else:
		b.text = SLOT_SHORT[slot]
		b.self_modulate = Color(1, 1, 1, 0.4)
		_hook_hover(b, "Empty %s slot" % GearItem.SLOT_NAMES[slot])
	return b


func _refresh_inventory() -> void:
	_hide_detail()
	_clear(inventory_grid)
	
	for item in GameState.inventory:
		var b := Button.new()
		b.custom_minimum_size = SLOT_SIZE
		_set_gear_art(b, item)
		b.disabled = not GameState.can_equip(selected_id, item)
		_hook_compare(b, item)
		b.pressed.connect(GameState.equip_item.bind(selected_id, item))
		inventory_grid.add_child(b)
	
	var empty_count: int = maxi(0, GameState.INVENTORY_CAPACITY - GameState.inventory.size())
	for i in empty_count:
		var e := Button.new()
		e.custom_minimum_size = SLOT_SIZE
		e.focus_mode = Control.FOCUS_NONE
		e.disabled = true
		e.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_slot(e, BG_BUTTON.lightened(0.1), true)
		inventory_grid.add_child(e)


# Compare against the equipped piece in the same slot, or fall back to the
# single card when that slot is empty.
func _hook_compare(b: Button, item: GearItem) -> void:
	b.mouse_entered.connect(_show_compare.bind(b, item))
	b.mouse_exited.connect(_hide_detail)


func _show_compare(anchor: Button, item: GearItem) -> void:
	_compare_popup.equipment = GameState.get_progress(selected_id).equipment
	var p: HeroProgress = null
	if selected_id != &"":
		p = GameState.get_progress(selected_id)
	if p == null or not p.equipment.has(item.slot):
		if GameState.can_equip(selected_id, item):
			_show_item_card(anchor, item, "NEW", GearComparePopup.COL_BETTER)
		else:
			_show_item_card(anchor, item, "CAN'T EQUIP", GearComparePopup.COL_SAME)
		return
	
	_toast_timer.stop()   # a running chest toast must not close the comparison
	detail_popup.hide()
	_compare_popup.show_compare(anchor, item, p.equipment[item.slot],
		RARITY_COLORS, GameState.can_equip(selected_id, item))


func _show_item_card(anchor: Control, item: GearItem, title: String, color: Color) -> void:
	_compare_popup.equipment = GameState.get_progress(selected_id).equipment
	_toast_timer.stop()   # a running chest toast must not close the card
	detail_popup.hide()
	_compare_popup.show_item(anchor, item, RARITY_COLORS, title, color)


func _show_bags() -> void:
	set_mode(Mode.STATS)   # STATS mode is the bag page


func _update_columns() -> void:
	var sep: int = inventory_grid.get_theme_constant("h_separation")
	var usable: float = inventory_scroll.size.x - 6.0   # leave room for the scrollbar
	var step: float = SLOT_SIZE.x + sep
	var cols: int = clampi(int(usable / step), 1, BAG_MAX_COLUMNS)
	if inventory_grid.columns != cols:
		inventory_grid.columns = cols


func _build_bag_tabs() -> void:
	var group := ButtonGroup.new()
	for b: Button in [loot_tab, themes_tab]:
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
	forge_tab.focus_mode = Control.FOCUS_NONE   # no action yet
	
	loot_tab.pressed.connect(_show_bag_tab.bind(BagTab.LOOT))
	themes_tab.pressed.connect(_show_bag_tab.bind(BagTab.THEMES))
	
	_theme_row.add_theme_constant_override("h_separation", 3)
	_theme_row.add_theme_constant_override("v_separation", 3)
	
	loot_tab.set_pressed_no_signal(true)
	_show_bag_tab(BagTab.LOOT)


func _show_bag_tab(tab: BagTab) -> void:
	_hide_detail()
	inventory_scroll.visible = tab == BagTab.LOOT
	theme_scroll.visible = tab == BagTab.THEMES
	if tab == BagTab.LOOT:
		_update_columns.call_deferred()


func _build_currency_bar() -> void:
	_clear(currency_bar)
	_currency_slots.clear()
	_chest_buttons.clear()
	for c in CURRENCIES:
		var slot := _make_currency_slot(c[0], c[1], c[2])
		currency_bar.add_child(slot)
		_currency_slots[c[0]] = slot
	
	# (chest loop unchanged)
	for cd in GameState.all_chests_sorted():
		var b := _make_chest_button(cd)
		currency_bar.add_child(b)
		_chest_buttons[cd.id] = b
	
	_update_currency_bar()
	_update_chests()


func _make_currency_slot(id: StringName, icon_path: String, title: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = CHEST_BTN_SIZE   # or your wider size
	b.icon = load(icon_path)
	_setup_icon_button(b)
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.add_theme_constant_override("icon_max_width", CHEST_ICON_W)
	_add_count_label(b)
	
	b.mouse_entered.connect(func():
		_show_detail(b, "%s\n%d" % [title, int(_currency_amount(id))]))
	b.mouse_exited.connect(_hide_detail)
	return b


func _make_chest_button(cd: ChestData) -> Button:
	var b := Button.new()
	b.custom_minimum_size = CHEST_BTN_SIZE
	b.icon = cd.icon
	_setup_icon_button(b)
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.add_theme_constant_override("icon_max_width", CHEST_ICON_W)
	b.pressed.connect(_on_chest_pressed.bind(cd.id))
	_hook_hover(b, "%s\nCLICK TO OPEN" % cd.display_name.to_upper())
	_add_count_label(b)
	return b


func _setup_icon_button(b: Button) -> void:
	b.focus_mode = Control.FOCUS_NONE
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER


func _add_count_label(b: Button) -> void:
	var count := Label.new()
	count.name = "Count"
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	count.add_theme_color_override("font_color", CURRENCY_TEXT_COLOR)
	count.add_theme_color_override("font_outline_color", CURRENCY_OUTLINE_COLOR)
	count.add_theme_constant_override("outline_size", 2)
	b.add_child(count)
	count.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	count.grow_horizontal = Control.GROW_DIRECTION_BEGIN   # text grows leftward
	count.grow_vertical = Control.GROW_DIRECTION_BEGIN     # and upward
	count.offset_right = -2
	count.offset_bottom = -1


func _update_chests() -> void:
	for id in _chest_buttons:
		var b: Button = _chest_buttons[id]
		var n: int = GameState.get_wallet(id)
		var count := b.get_node("Count") as Label
		var text := "x%s" % _format_amount(float(n))
		if count.text != text:                 # only write on change
			count.text = text
		b.disabled = n <= 0
		b.modulate = Color(1, 1, 1, 0.45) if n <= 0 else Color.WHITE


func _on_chest_pressed(id: StringName) -> void:
	var result: Dictionary = GameState.open_chest(id)
	if result.is_empty():
		return
	if not result.has("error"):
		_play_chest_effect(id, result)
	_show_toast(_chest_buttons[id], _chest_result_text(id, result))


func _play_chest_effect(id: StringName, result: Dictionary) -> void:
	var btn: Button = _chest_buttons.get(id)
	if btn == null:
		return
	
	_pop_chest_button(btn)
	
	var cd: ChestData = GameState.chest_db.get(id)
	var glow: Color = cd.glow_color if cd != null else Color("ffe9a8")
	
	# Orbs fly into the HUD element they belong to.
	var targets := {}
	var bits_slot: Control = _currency_slots.get(&"bits")
	var keys_slot: Control = _currency_slots.get(&"keys")
	if bits_slot != null:
		targets["gold"] = _center_of(bits_slot)
	if keys_slot != null:
		targets["key"] = _center_of(keys_slot)
	if _open:   # the bag button is hidden when the panel is collapsed
		targets["gear"] = _center_of(bags_button)
	
	var fx := ChestOpenEffect.play(self, _center_of(btn), result, glow, targets)
	
	# Draw under the toast so orbs never cover the result text.
	if detail_popup.get_parent() == self:
		move_child(fx, detail_popup.get_index())


func _center_of(c: Control) -> Vector2:
	return c.global_position + c.size * 0.5


func _pop_chest_button(btn: Button) -> void:
	if btn.has_meta(&"pop_tween"):
		var old = btn.get_meta(&"pop_tween")
		if old is Tween and old.is_valid():
			old.kill()
	
	btn.pivot_offset = btn.size * 0.5
	btn.scale = Vector2.ONE
	var tw := create_tween()
	tw.tween_property(btn, "scale", Vector2(1.3, 1.3), 0.06)
	tw.tween_property(btn, "scale", Vector2.ONE, 0.1)
	btn.set_meta(&"pop_tween", tw)


func _chest_result_text(id: StringName, result: Dictionary) -> String:
	if result.has("error"):
		return str(result["error"])
	var cd: ChestData = GameState.chest_db[id]
	var lines: PackedStringArray = [cd.display_name.to_upper()]
	
	for item: GearItem in result["gear"]:
		lines.append("%s %s" % [GearItem.Rarity.keys()[item.rarity],
			item.display_name().to_upper()])
	
	lines.append("+%d GOLD" % int(result["gold"]))
	
	if int(result["key_count"]) > 0:
		lines.append("+%d KEY" % int(result["key_count"]))
	return "\n".join(lines)


# Reuses the detail popup as a short-lived result readout
func _show_toast(anchor: Control, text: String) -> void:
	_show_detail(anchor, text)
	_toast_timer.start(TOAST_TIME)


func _format_amount(v: float) -> String:
	if v >= 1.0e9: return "%.1fB" % (v / 1.0e9)
	if v >= 1.0e6: return "%.1fM" % (v / 1.0e6)
	if v >= 1.0e3: return "%.1fK" % (v / 1.0e3)
	return str(int(v))


func _currency_amount(id: StringName) -> float:
	return GameState.currency if id == &"bits" else float(GameState.get_wallet(id))


func _update_currency_bar() -> void:
	for c in CURRENCIES:
		var id: StringName = c[0]
		var amount: float = _currency_amount(id)
		var slot: Button = _currency_slots[id]
		slot.visible = not (c[3] and amount <= 0.0)
		var count := slot.get_node("Count") as Label
		var text := _format_amount(amount)
		if count.text != text:      # gold changes every frame, only write on change
			count.text = text


func set_mode(m: Mode) -> void:
	mode = m
	
	bag_view.visible = m == Mode.STATS
	skill_scroll.visible = m == Mode.SKILLS
	skill_list.visible = m == Mode.SKILLS
	skill_view.visible = m == Mode.SKILLS
	party_view.visible = m == Mode.PARTY
	world_view.visible = m == Mode.WORLD
	
	_hide_detail()
	
	match m:
		Mode.SKILLS: _refresh_skills()
		Mode.PARTY: _refresh_party_view()
		Mode.WORLD: 
			_seen_chapter = 0 
			_refresh_world_view()
	
	if _skin != null:
		_skin.fade_in([bag_view, skill_scroll, party_view, world_view])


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
	for hd in GameState.all_heroes_sorted():
		if GameState.party.has(hd):
			continue   # already shown in the formation row
		var st: GameState.BuyState = GameState.buy_state(hd)
		var b := Button.new()
		b.custom_minimum_size = Vector2(26, 26)
		b.focus_mode = Control.FOCUS_NONE
		b.toggle_mode = true
		b.button_pressed = hd == roster_pick
		b.icon = _portrait_for(hd)
		b.expand_icon = true
		if st != GameState.BuyState.OWNED:
			b.self_modulate = Color(0.4, 0.4, 0.5)   # locked heroes look dimmed
		b.pressed.connect(func():
			roster_pick = hd
			_refresh_party_view())
		_hook_hover(b, _hero_blurb(hd, st))
		roster_grid.add_child(b)
	_update_roster_action()
	
	var idx: int = GameState.party.find(_selected_hero_data())
	move_front_button.disabled = idx <= 0
	move_back_button.disabled = idx < 0 or idx >= GameState.party.size() - 1
	remove_button.disabled = GameState.party.size() <= 1


func _hero_blurb(hd: HeroData, st: GameState.BuyState) -> String:
	var status := "OWNED"
	match st:
		GameState.BuyState.BUYABLE, GameState.BuyState.TOO_POOR:
			status = "COST %d" % int(hd.cost)
		GameState.BuyState.DLC_LOCKED:
			status = "DLC"
		GameState.BuyState.REWARD_LOCKED:
			status = "REWARD"
	return "%s\n%s\n%s" % [hd.display_name, status, hd.bio]


func _update_roster_action() -> void:
	var text := "SELECT A HERO"
	var disabled := true
	if roster_pick != null:
		match GameState.buy_state(roster_pick):
			GameState.BuyState.OWNED:
				var left: float = GameState.readd_cooldown_left(roster_pick)
				if left > 0.0:
					text = "WAIT %ds" % ceili(left)
				elif GameState.party.size() >= GameState.MAX_PARTY_SIZE:
					text = "PARTY FULL"
				else:
					text = "ADD TO PARTY"
					disabled = false
			GameState.BuyState.BUYABLE:
				text = "BUY (%d)" % int(roster_pick.cost)
				disabled = false
			GameState.BuyState.TOO_POOR:
				text = "NEED %d" % int(roster_pick.cost)
			GameState.BuyState.DLC_LOCKED:
				text = "GET DLC"
				disabled = false
			GameState.BuyState.REWARD_LOCKED:
				text = "LOCKED"
	if roster_action.text != text:   # currency fires every frame, so only touch it on change
		roster_action.text = text
	roster_action.disabled = disabled


func _on_roster_action() -> void:
	if roster_pick == null:
		return
	match GameState.buy_state(roster_pick):
		GameState.BuyState.OWNED:
			GameState.add_to_party(roster_pick)
		GameState.BuyState.BUYABLE:
			GameState.buy_hero(roster_pick)
		GameState.BuyState.DLC_LOCKED:
			pass   # later: OS.shell_open("steam://store/<app id>") or the Steam overlay


func _refresh_skills() -> void:
	_clear(skill_list)
	var hd: HeroData = _selected_hero_data()
	if hd == null:
		return
	var list := _ability_list(hd)
	
	# Make sure the selection points at something this hero actually has
	if selected_skill == &"basic" and hd.basic_attack != null:
		selected_skill = hd.basic_attack.id
	var valid: bool = selected_skill == &"basic" and hd.basic_attack == null
	for a in list:
		if a.id == selected_skill:
			valid = true
	if not valid and not list.is_empty():
		selected_skill = list[0].id
	
	if hd.basic_attack == null:
		_add_skill_row(&"basic", "ATK", "BASIC")
	var hero := _find_hero(selected_id)
	for a in list:
		var rank := 0
		if hero != null:
			for s in hero.abilities:
				if s.data == a:
					rank = s.rank
		var tag := "ATK" if a.slot == AbilityData.Slot.BASIC \
			else ("ULT" if a.slot == AbilityData.Slot.ULT else "SKL")
		_add_skill_row(a.id, "%s" % [tag], a.display_name)
	
	_refresh_skill_view()



func _refresh_skill_view() -> void:
	_clear(augment_list)
	_node_panel.hide()
	_view_row.hide()
	_node_panel.hide()
	
	var hd: HeroData = _selected_hero_data()
	var hero := _find_hero(selected_id)
	
	if hd == null or hero == null:
		return
	
	header_panel.show()
	description_panel.show()
	next_rank_panel.hide()
	capstone_panel.hide()
	skill_rank.show()
	rank_label.text = ""
	capstone_header.hide()
	
	if selected_skill == &"basic":
		skill_title.text = "BASIC ATTACK"
		skill_rank.hide()
		
		skill_desc.text = "DMG %d  SPD %.2f\nCRIT %d%% x%.2f" % [
			roundi(hero.attack_damage), hero.attack_speed,
			roundi(hero.crit_chance * 100.0), hero.crit_damage]
		return
	
	var data: AbilityData = null
	var state: AbilityState = null
	
	for s in hero.abilities:
		if s.data.id == selected_skill:
			data = s.data
			state = s
			break
	
	if data == null or state == null:
		return
	
	var rank: int = state.rank
	
	# Locked abilities only show their name and unlock level.
	if not state.unlocked:
		skill_title.text = data.display_name.to_upper()
		skill_rank.text = "LOCKED - UNLOCKS AT LEVEL: %d" % data.unlock_level
		
		description_panel.hide()
		next_rank_panel.hide()
		capstone_panel.hide()
		return
	
	# HEADER
	skill_title.text = data.display_name.to_upper()
	skill_rank.text = "CURRENT RANK: %d" % rank
	
	# Unlocked ability information.
	skill_desc.text = data.describe(state.params)
	
	# Next rank preview.
	var last: int = data.max_level
	
	if rank < last and rank < data.rank_levels.size():
		next_rank_panel.show()
		
		if rank == last - 1:
			rank_label.text = "NEXT RANK (LV %d):\nUNLOCKS CAPSTONE" % data.rank_levels[rank]
		elif rank + 1 <= data.rank_levels.size():
			rank_label.text = "NEXT RANK (LV %d):\n%s" % [
				data.rank_levels[rank],
				data.rank_gain_text(rank + 1)
			]
	elif rank >= last:
		next_rank_panel.show()
		rank_label.text = "MAX RANK"
	
	
	_apply_skill_layout(data, rank)
	
	# Capstone section (part of the tree view).
	if data.augments.is_empty() or not _show_tree:
		return
	
	capstone_panel.show()
	capstone_header.show()
	capstone_header.text = "CAPSTONES"
	
	# Show capstone choices, but keep unavailable choices disabled.
	var p: HeroProgress = GameState.get_progress(selected_id)
	var chosen: Array = p.augments.get(data.id, [])
	
	for aug in data.augments:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 32)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # Button has this in 4.4
		
		var title: String = aug.display_name.to_upper()
		var blurb: String = aug.description 
		
		#if aug.short_description != "" \
		#	else aug.description
		
		var sibling_taken := false
		for other in data.augments:
			if aug.group != &"" and other != aug \
					and other.group == aug.group and chosen.has(other.id):
				sibling_taken = true
		
		if chosen.has(aug.id):
			title = "* " + title
			_style_slot(b, RARITY_COLORS[4])
		else:
			b.disabled = rank < aug.required_level or sibling_taken
			if not b.disabled:
				b.pressed.connect(func():
					GameState.choose_augment(selected_id, data, aug)
				)
		
		b.text = "%s\n%s" % [title, blurb]
		augment_list.add_child(b)


func _ability_list(hd: HeroData) -> Array[AbilityData]:
	var out: Array[AbilityData] = []
	if hd.basic_attack != null:
		out.append(hd.basic_attack)
	out.append_array(hd.abilities)
	return out


func _add_skill_row(id: StringName, label: String, _tooltip: String) -> void:
	var b := Button.new()
	b.text = label
	b.focus_mode = Control.FOCUS_NONE
	b.toggle_mode = true
	b.button_pressed = (id == selected_skill)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(35.0, 0)
	b.pressed.connect(func():
		selected_skill = id
		_refresh_skills())
	skill_list.add_child(b)


# Takes the old StatsLabel's place in the hero column.
func _build_stats_panel() -> void:
	_stats_panel = StatsPanel.new()
	_stats_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stats_panel.custom_minimum_size.y = 28 
	_stats_panel.detail_requested.connect(_show_detail)
	_stats_panel.detail_closed.connect(_hide_detail)
	var parent := stats_label.get_parent()
	parent.add_child(_stats_panel)
	parent.move_child(_stats_panel, stats_label.get_index())
	stats_label.hide()


func _build_node_panel() -> void:
	_view_row = HBoxContainer.new()
	var group := ButtonGroup.new()
	_info_button = Button.new()
	_tree_button = Button.new()
	for b: Button in [_info_button, _tree_button]:
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_view_row.add_child(b)
	_info_button.text = "INFO"
	_tree_button.text = "TREE"
	_info_button.pressed.connect(_set_show_tree.bind(false))
	_tree_button.pressed.connect(_set_show_tree.bind(true))
	
	skill_view.add_child(_view_row)
	if header_panel.get_parent() == skill_view:
		skill_view.move_child(_view_row, header_panel.get_index())
	
	_node_panel = AbilityNodePanel.new()
	_node_panel.detail_requested.connect(_show_detail)
	_node_panel.detail_closed.connect(_hide_detail)
	skill_view.add_child(_node_panel)
	if capstone_panel.get_parent() == skill_view:
		skill_view.move_child(_node_panel, capstone_panel.get_index())


func _set_show_tree(value: bool) -> void:
	_show_tree = value
	_refresh_skill_view()


func _apply_skill_layout(data: AbilityData, rank: int) -> void:
	_view_row.show()
	_info_button.set_pressed_no_signal(not _show_tree)
	_tree_button.set_pressed_no_signal(_show_tree)
	header_panel.visible = not _show_tree
	description_panel.visible = not _show_tree
	if _show_tree:
		next_rank_panel.hide()
		_node_panel.show_for(selected_id, data, rank)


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


func _set_gear_art(b: Button, item: GearItem) -> void:
	var tex := item.icon()
	if tex == null:   # no art yet: keep the text label
		b.text = SLOT_SHORT[item.slot]
		b.self_modulate = RARITY_COLORS[item.rarity]
		return
	b.icon = tex
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_slot(b, RARITY_COLORS[item.rarity])   # rarity shows on the border


func _style_skill_panels() -> void:
	var t := HudThemeData.by_id(GameState.hud_theme_id)
	header_panel.add_theme_stylebox_override("panel", _box(t.button, t.border, 3))
	for p: PanelContainer in [description_panel, next_rank_panel, capstone_panel]:
		p.add_theme_stylebox_override("panel", _box(t.bg_dark, t.border, 3))
	skill_view.add_theme_constant_override("separation", 3)
	skill_title.add_theme_color_override("font_color", t.accent)
	skill_rank.add_theme_color_override("font_color", t.dim_text)
	capstone_header.add_theme_color_override("font_color", t.accent)


func _update_toggle_icon() -> void:
	toggle_button.text = "-" if _open else "+"


# --- Quit confirmation ---------------------------------------------------

func _build_quit_dialog() -> void:
	# Full-rect overlay. PROCESS_MODE_ALWAYS lets its buttons work while paused,
	# and children inherit it.
	_quit_dialog = Control.new()
	_quit_dialog.process_mode = Node.PROCESS_MODE_ALWAYS
	_quit_dialog.mouse_filter = Control.MOUSE_FILTER_STOP   # blocks clicks behind it
	_quit_dialog.hide()
	add_child(_quit_dialog)   # added last, so it draws above everything
	_quit_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	
	var dim := ColorRect.new()
	dim.color = Color(BG_DARK, 0.7)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quit_dialog.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quit_dialog.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	
	var box := PanelContainer.new()
	center.add_child(box)
	
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	box.add_child(vb)
	
	var title := Label.new()
	title.text = "QUIT GAME?"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	vb.add_child(row)
	
	var yes := Button.new()
	yes.text = "YES"
	yes.custom_minimum_size = Vector2(40, 16)
	yes.focus_mode = Control.FOCUS_NONE
	yes.pressed.connect(_confirm_quit)
	row.add_child(yes)
	
	var no := Button.new()
	no.text = "NO"
	no.custom_minimum_size = Vector2(40, 16)
	no.focus_mode = Control.FOCUS_NONE
	no.pressed.connect(_cancel_quit)
	row.add_child(no)


func _open_quit_dialog() -> void:
	_hide_detail()
	get_tree().paused = true
	_quit_dialog.show()


func _cancel_quit() -> void:
	_quit_dialog.hide()
	get_tree().paused = false


func _confirm_quit() -> void:
	# get_tree().quit() does NOT send NOTIFICATION_WM_CLOSE_REQUEST,
	# so save explicitly. close_slot() calls save_game() then sets active_slot = 0.
	SaveManager.close_slot()
	get_tree().quit()


func _show_detail(anchor: Control, text: String) -> void:
	_compare_popup.hide()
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
	if _compare_popup != null:
		_compare_popup.hide()


func _hook_hover(b: Button, text: String) -> void:
	b.mouse_entered.connect(_show_detail.bind(b, text))
	b.mouse_exited.connect(_hide_detail)


func _apply_hud_theme() -> void:
	var t := HudThemeData.by_id(GameState.hud_theme_id)
	BG_DARK = t.bg_dark
	BG_BUTTON = t.button
	BG_HOVER = t.hover
	_skin.apply(t)
	_stats_panel.apply_palette(t)
	_style_skill_panels()
	_build_theme_row()
	_refresh_hero()


func _build_theme_row() -> void:
	_hide_detail()
	_clear(_theme_row)
	for t in HudThemeData.all():
		var b := Button.new()
		b.custom_minimum_size = Vector2(16, 16)
		b.focus_mode = Control.FOCUS_NONE
		_style_slot(b, t.accent)
		b.add_theme_stylebox_override("normal", _box(t.button, t.accent))
		if t.id == GameState.hud_theme_id:
			b.text = "*"
		var need := ""
		if not GameState.owned_hud_themes.has(t.id):
			if t.required_stage > 0:
				need = "\nREACH STAGE %d" % t.required_stage
			elif t.cost > 0:
				need = "\n%d BITS" % t.cost
		_hook_hover(b, t.display_name.to_upper() + need)
		b.pressed.connect(func(): GameState.select_hud_theme(t))
		_theme_row.add_child(b)
