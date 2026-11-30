extends CanvasLayer

const VIEW_W := 320
const ACTION_H := 144
const PANEL_H := 144
const FULL_H := 288
const SLOT_SIZE := Vector2(18, 18)
const SLOT_SHORT := ["WPN", "HED", "CHS", "HND", "LEG"]
const RARITY_COLORS := [
	Color("c8c8c8"), Color("4cd964"), Color("4a90e2"), Color("b45ce6"), Color("f5a623"),
]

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
@onready var detail_label: Label = %DetailLabel

var selected_id: StringName = &""
var _px: int = 0
var _open: bool = true

func _ready() -> void:
	var t := Theme.new()
	t.default_font_size = 8
	panel.theme = t
	
	toggle_button.pressed.connect(func(): set_panel_open(not panel.visible))
	level_button.pressed.connect(func(): GameState.level_up(selected_id))
	GameState.party_changed.connect(_rebuild_tabs)
	# Deferred so Hero nodes re-apply their stats before we read them
	GameState.progress_changed.connect(func(_id): _refresh_hero.call_deferred())
	GameState.inventory_changed.connect(_refresh_inventory)
	GameState.currency_changed.connect(_update_level_button)
	_rebuild_tabs()
	#set_panel_open.call_deferred(true)


func set_panel_open(open: bool) -> void:
	_open = open
	panel.visible = open
	
	var win := get_window()
	if _px == 0:
		_px = maxi(1, int(win.size.x / win.content_scale_size.x))   # captured once
	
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


func _select(id: StringName) -> void:
	selected_id = id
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
			b.mouse_entered.connect(_show_detail.bind(item.describe()))
			b.pressed.connect(GameState.unequip_slot.bind(selected_id, slot))
		else:
			b.self_modulate = Color(1, 1, 1, 0.4)
			b.mouse_entered.connect(_show_detail.bind("Empty %s slot" % GearItem.SLOT_NAMES[slot]))
		gear_slots.add_child(b)


func _refresh_inventory() -> void:
	for c in inventory_grid.get_children():
		c.queue_free()
	for item in GameState.inventory:
		var b := Button.new()
		b.custom_minimum_size = SLOT_SIZE
		b.text = SLOT_SHORT[item.slot]
		b.self_modulate = RARITY_COLORS[item.rarity]
		b.disabled = not GameState.can_equip(selected_id, item)
		b.mouse_entered.connect(_show_detail.bind(item.describe()))
		b.pressed.connect(GameState.equip_item.bind(selected_id, item))
		inventory_grid.add_child(b)


func _show_detail(text: String) -> void:
	detail_label.text = text
