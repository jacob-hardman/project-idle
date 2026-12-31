class_name GearComparePopup
extends PanelContainer
## Diablo-style comparison: EQUIPPED card on the left, bag item on the right.
## Built entirely in code, so no scene changes are needed.

const COL_BETTER := Color("4cd964")
const COL_WORSE := Color("e5413a")
const COL_SAME := Color("7a82a8")
const COL_MIXED := Color("f5c66b")
const COL_TEXT := Color("f4f4f4")
const COL_DIM := Color("7a82a8")
const CARD_MIN_W := 104

enum Result { BETTER, WORSE, SAME, NEW, LOST }

const STAT_NAMES := {
	StatBlock.Stat.HEALTH: "HP",
	StatBlock.Stat.ATTACK: "ATK",
	StatBlock.Stat.DEFENSE: "DEF",
	StatBlock.Stat.CRIT_CHANCE: "CRIT",
	StatBlock.Stat.CRIT_DAMAGE: "CRIT DMG",
	StatBlock.Stat.ATTACK_SPEED: "ATK SPD",
	StatBlock.Stat.EFFECT_CHANCE: "EFFECT",
	StatBlock.Stat.STRENGTH: "STR",
	StatBlock.Stat.INTELLIGENCE: "INT",
	StatBlock.Stat.AGILITY: "AGI",
}


var _root: HBoxContainer
var equipment: Dictionary = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE   # never steal hover from the slot
	visible = false
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())   # the cards draw themselves
	
	_root = HBoxContainer.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_theme_constant_override("separation", 2)
	add_child(_root)


## rarity_colors is passed in so hud.gd stays the single source of rarity colors.
func show_compare(anchor: Control, new_item: GearItem, old_item: GearItem,
		rarity_colors: Array, can_equip: bool) -> void:
	_clear_cards()
	
	var old_stats := _read_stats(old_item)
	var new_stats := _read_stats(new_item)
	
	var keys: Array = new_stats.keys()
	for k in old_stats:
		if not keys.has(k):
			keys.append(k)
	keys.sort_custom(func(a: int, b: int): return _sort_rank(a) < _sort_rank(b))
	
	var rows: Array = []
	for key: int in keys:
		rows.append(_compare_stat(key, old_stats, new_stats))
	
	var has_name := new_item.custom_name() != "" or old_item.custom_name() != ""
	_build_equipped_card(old_item, rows, rarity_colors, has_name)
	_build_new_card(new_item, rows, rarity_colors, can_equip, has_name)
	
	show()
	_place(anchor)


## A single card, for when there is nothing to compare against.
func show_item(anchor: Control, item: GearItem, rarity_colors: Array,
		title: String, title_color: Color) -> void:
	_clear_cards()
	
	var stats := _read_stats(item)
	var keys: Array = stats.keys()
	keys.sort_custom(func(a: int, b: int): return _sort_rank(a) < _sort_rank(b))
	
	var card := _add_card(title, title_color, item, rarity_colors)
	for key: int in keys:
		var row := _compare_stat(key, stats, stats)
		card.add_child(_label("%s %s" % [row.new, row.name], COL_TEXT))
	
	_add_set_lines(card, item)
	show()
	_place(anchor)


func _clear_cards() -> void:
	for c in _root.get_children():
		_root.remove_child(c)
		c.queue_free()


# --- Data ----------------------------------------------------------------

## Returns { key: value }, where key = stat * 2 + (1 if percent modifier).
## A stat found in both mains and substats is added together.
func _read_stats(item: GearItem) -> Dictionary:
	var out := {}
	for line: Dictionary in item.mains:
		_add_stat(out, line["stat"], false, line["value"])
	for line: Dictionary in item.substats:
		_add_stat(out, line["stat"], line.get("pct", false), line["value"])
	return out


func _add_stat(out: Dictionary, stat: int, is_percent: bool, value: float) -> void:
	var key := stat * 2 + int(is_percent)
	out[key] = float(out.get(key, 0.0)) + value


# Primary stats first, then enum order.
func _sort_rank(key: int) -> int:
	var stat := key >> 1
	return key - 100 if stat >= StatBlock.Stat.STRENGTH \
			and stat <= StatBlock.Stat.AGILITY else key


func _compare_stat(key: int, old_stats: Dictionary, new_stats: Dictionary) -> Dictionary:
	var stat := key >> 1
	var is_percent := (key & 1) == 1
	var as_percent := is_percent or GearItem.PERCENT_STATS.has(stat)

	# Compare at display precision, so two values that look equal count as equal.
	var step := 0.001 if as_percent else 0.1
	var old_v := snappedf(float(old_stats.get(key, 0.0)), step)
	var new_v := snappedf(float(new_stats.get(key, 0.0)), step)
	var diff := new_v - old_v

	var result: int = Result.SAME
	if not old_stats.has(key):
		result = Result.NEW
	elif not new_stats.has(key):
		result = Result.LOST
	elif not is_zero_approx(diff):
		result = Result.BETTER if diff > 0.0 else Result.WORSE

	var stat_name: String = STAT_NAMES.get(stat, "STAT %d" % stat)
	return {
		"name": stat_name,
		"result": result,
		"old": "+" + _format(old_v, as_percent) if old_stats.has(key) \
			else ("--%" if as_percent else "--"),
		"new": "+" + _format(new_v, as_percent) if new_stats.has(key) \
			else ("--%" if as_percent else "--"),
		"diff": "(=)" if result == Result.SAME \
			else "(%s%s)" % ["+" if diff > 0.0 else "-", _format(absf(diff), as_percent)],
	}


func _format(v: float, as_percent: bool) -> String:
	if as_percent:
		return "%.1f%%" % (v * 100.0)
	return "%.1f" % v


# --- Layout --------------------------------------------------------------

func _build_equipped_card(item: GearItem, rows: Array, rarity_colors: Array, reserve_name_line: bool) -> void:
	var card := _add_card("EQUIPPED", COL_DIM, item, rarity_colors, reserve_name_line)
	for row: Dictionary in rows:
		var color := COL_DIM if row.result == Result.NEW else COL_TEXT
		card.add_child(_label("%s %s" % [row.old, row.name], color))
	
	_add_set_lines(card, item)


func _build_new_card(item: GearItem, rows: Array, rarity_colors: Array, can_equip: bool, reserve_name_line: bool) -> void:
	var verdict := _verdict(rows, can_equip)
	var card := _add_card("NEW: " + verdict[0], verdict[1], item, rarity_colors, reserve_name_line)
	
	for row: Dictionary in rows:
		var color := COL_SAME
		if row.result == Result.BETTER or row.result == Result.NEW:
			color = COL_BETTER
		elif row.result == Result.WORSE or row.result == Result.LOST:
			color = COL_WORSE
		var line := HBoxContainer.new()
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_theme_constant_override("separation", 4)
		var value_color := COL_DIM if row.result == Result.LOST else COL_TEXT
		line.add_child(_label("%s %s" % [row.new, row.name], value_color))
		line.add_child(_label(row.diff, color))
		card.add_child(line)
	
	_add_set_lines(card, item)


## Returns [text, color] for the banner over the new item.
func _verdict(rows: Array, can_equip: bool) -> Array:
	if rows.is_empty():
		return ["NO STATS", COL_SAME]
	if not can_equip:
		return ["CAN'T EQUIP", COL_SAME]
	var gains := rows.any(func(r: Dictionary):
		return r.result == Result.BETTER or r.result == Result.NEW)
	var losses := rows.any(func(r: Dictionary):
		return r.result == Result.WORSE or r.result == Result.LOST)
	if gains and losses:
		return ["MIXED", COL_MIXED]
	if gains:
		return ["UPGRADE", COL_BETTER]
	if losses:
		return ["DOWNGRADE", COL_WORSE]
	return ["SAME STATS", COL_SAME]


## A banner plus item header. Returns the box that stat lines go into.
func _add_card(title: String, title_color: Color, item: GearItem, rarity_colors: Array, reserve_name_line: bool = false) -> VBoxContainer:
	var rarity: Color = rarity_colors[item.rarity]
	
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.custom_minimum_size.x = CARD_MIN_W
	card.add_theme_stylebox_override("panel", _style(Color("1a1c2c"), rarity, 3))
	_root.add_child(card)
	
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 1)
	card.add_child(box)
	
	var banner := PanelContainer.new()
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_theme_stylebox_override("panel", _style(title_color.darkened(0.65), title_color, 1))
	banner.add_child(_label(title, COL_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(banner)
	
	var item_name: String = item.custom_name()
	if item_name != "":
		var parts := item_name.to_upper().split(" ", true, 1)
		box.add_child(_label("\n".join(parts), rarity))
	elif reserve_name_line:
		box.add_child(_label(" \n ", rarity))
	
	var rarity_name: String = GearItem.Rarity.keys()[item.rarity]
	box.add_child(_label(String(GearItem.SLOT_NAMES[item.slot]).to_upper(), rarity))
	box.add_child(_label(rarity_name, rarity))
	box.add_child(_label("ITEM LV %d" % item.item_level, COL_DIM))
	box.add_child(HSeparator.new())
	return box


func _add_set_lines(box: VBoxContainer, item: GearItem) -> void:
	var data: GearSetData = GameState.gear_set_db.get(item.set_id())
	if data == null:
		return
	var count: int = GameState.count_set_pieces(equipment, data.id, item)
	var active := data.active_bonuses(count)
	box.add_child(HSeparator.new())
	box.add_child(_label("SET %d/5" % count, COL_MIXED))
	for b in data.bonuses:
		var as_percent: bool = GearItem.PERCENT_STATS.has(b.stat) or b.percent != 0.0
		var value: float = b.percent if b.percent != 0.0 else b.flat
		var amount := String.num(value * (100.0 if as_percent else 1.0), 1).trim_suffix(".0")
		var text := "%d: +%s%s %s" % [b.pieces, amount, "%" if as_percent else "", STAT_NAMES[b.stat]]
		box.add_child(_label(text, COL_BETTER if b in active else COL_DIM))


func _style(bg: Color, border: Color, margin: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.anti_aliasing = false
	sb.set_content_margin_all(margin)
	return sb


func _label(text: String, color: Color,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_color_override("font_color", color)
	return l


## Two cards are too wide to sit beside a slot, so go below it, else above.
func _place(anchor: Control) -> void:
	reset_size()
	var view: Vector2 = get_viewport().get_visible_rect().size
	var r: Rect2 = anchor.get_global_rect()
	var sz: Vector2 = get_combined_minimum_size()
	var pos := Vector2(r.get_center().x - sz.x * 0.5, r.end.y + 2.0)
	if pos.y + sz.y > view.y:
		pos.y = r.position.y - sz.y - 2.0
		if pos.y < 0.0:
			pos.y = view.y - sz.y   # fits neither way: pin to the bottom
	pos.x = clampf(pos.x, 0.0, maxf(0.0, view.x - sz.x))
	pos.y = maxf(pos.y, 0.0)
	position = pos.round()
