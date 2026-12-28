class_name StatsPanel
extends ScrollContainer
## Scrollable, striped stat list for the hero column. Hover a row for details.

signal detail_requested(anchor: Control, text: String)
signal detail_closed

const MIN_HEIGHT := 36.0   # about 3 rows, with a peek of the next to hint at scrolling

# Matched to the current red/orange HUD
const ROW_BG := [Color("2a1a1d"), Color("391c1d")]
const PRIMARY_BG := Color("4a2a1c")
const ACCENT := Color("d9622b")
const NAME_COLOR := Color("c9a59c")
const VALUE_COLOR := Color("f4f4f4")
const PRIMARY_COLOR := Color("f5c66b")

# Display order. The primary stat's title is filled in per hero.
const ROWS := [
	[&"primary", ""],
	[&"hp", "HEALTH"],
	[&"damage", "DAMAGE"],
	[&"attack", "ATTACK"],
	[&"defense", "DEFENSE"],
	[&"speed", "ATK SPEED"],
	[&"crit_chance", "CRIT CHANCE"],
	[&"crit_damage", "CRIT DMG"],
	[&"effect", "EFFECT CHANCE"],
	[&"move", "MOVE SPEED"],
	[&"cooldown", "COOLDOWN"],
]

var _list: VBoxContainer
var _rows: Dictionary = {}   # key -> { "name": Label, "value": Label }
var _tips: Dictionary = {}   # key -> String
var _hero_id: StringName


func _init() -> void:
	custom_minimum_size = Vector2(0.0, MIN_HEIGHT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Not DISABLED: that would let the rows stretch the hero column.
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 0)
	add_child(_list)
	
	for i in ROWS.size():
		_add_row(ROWS[i][0], ROWS[i][1], i)


func set_hero(hero: Hero) -> void:
	_list.visible = hero != null
	if hero == null:
		return
	
	if hero.data.id != _hero_id:
		_hero_id = hero.data.id
		scroll_vertical = 0
	
	var primary: String = StatBlock.Stat.keys()[hero.primary_stat]
	var primary_value: float = hero.stats.get_stat(hero.primary_stat)
	var attack: float = hero.stats.get_stat(StatBlock.Stat.ATTACK)
	var defense: float = maxf(0.0, hero.stats.get_stat(StatBlock.Stat.DEFENSE))
	var reduction: float = defense / (Combatant.DEFENSE_K + defense)
	
	(_rows[&"primary"]["name"] as Label).text = primary
	
	_set_row(&"primary", _num(primary_value),
		"Primary stat.\nAdds to damage.")
	_set_row(&"hp", _num(hero.max_health), "Maximum health.")
	_set_row(&"damage", _num(hero.attack_damage),
		"Attack %s + %s %s" % [_num(attack), primary.capitalize(), _num(primary_value)])
	_set_row(&"attack", _num(attack), "Base attack.\nAdds to damage.")
	_set_row(&"defense", _num(defense),
		"Takes %d%% less damage." % roundi(reduction * 100.0))
	_set_row(&"speed", "%.2f" % hero.attack_speed,
		"One attack every %.2fs." % hero.attack_cooldown)
	_set_row(&"crit_chance", "%d%%" % roundi(hero.crit_chance * 100.0),
		"Chance to land a\ncritical hit.")
	_set_row(&"crit_damage", "x%.2f" % hero.crit_damage,
		"Damage multiplier\non a critical hit.")
	_set_row(&"effect", "%d%%" % roundi(hero.effect_chance * 100.0),
		"Chance to trigger\non-hit effects.")
	_set_row(&"move", str(roundi(hero.move_speed * hero.move_mult)),
		"Pixels per second.")
	_set_row(&"cooldown", "%+d%%" % roundi((hero.cooldown_rate - 1.0) * 100.0),
		"How much faster timed\nabilities recharge.")


func apply_palette(t: HudThemeData) -> void:
	for i in _list.get_child_count():
		var row := _list.get_child(i) as PanelContainer
		var box := row.get_theme_stylebox("panel") as StyleBoxFlat
		var is_primary: bool = i == 0
		box.bg_color = t.button if is_primary \
			else (t.panel if i % 2 == 0 else t.panel.lightened(0.07))
		box.border_color = t.border
		var cells: Dictionary = _rows[ROWS[i][0]]
		cells["name"].add_theme_color_override("font_color",
			t.accent if is_primary else t.dim_text)
		cells["value"].add_theme_color_override("font_color",
			t.accent if is_primary else t.text)


func _add_row(key: StringName, title: String, index: int) -> void:
	var is_primary: bool = key == &"primary"
	
	var box := StyleBoxFlat.new()
	box.bg_color = PRIMARY_BG if is_primary else ROW_BG[index % 2]
	box.border_color = ACCENT
	box.border_width_left = 2 if is_primary else 0
	box.anti_aliasing = false
	box.content_margin_left = 4
	box.content_margin_right = 5   # keeps values clear of the scrollbar
	box.content_margin_top = 0
	box.content_margin_bottom = 0
	
	var row := PanelContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_PASS   # hover works, wheel still scrolls
	row.add_theme_stylebox_override("panel", box)
	row.mouse_entered.connect(func(): detail_requested.emit(row, _tips.get(key, "")))
	row.mouse_exited.connect(func(): detail_closed.emit())
	_list.add_child(row)
	
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(line)
	
	var name_label := Label.new()
	name_label.text = title
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.add_theme_color_override("font_color",
		PRIMARY_COLOR if is_primary else NAME_COLOR)
	line.add_child(name_label)
	
	var value_label := Label.new()
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.add_theme_color_override("font_color",
		PRIMARY_COLOR if is_primary else VALUE_COLOR)
	line.add_child(value_label)
	
	_rows[key] = { "name": name_label, "value": value_label }


func _set_row(key: StringName, value: String, tip: String) -> void:
	(_rows[key]["value"] as Label).text = value
	_tips[key] = tip


# Whole numbers print clean, fractions keep one decimal (DEF 1.1).
func _num(v: float) -> String:
	if is_equal_approx(v, roundf(v)):
		return str(roundi(v))
	return "%.1f" % v
