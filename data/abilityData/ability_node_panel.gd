class_name AbilityNodePanel
extends PanelContainer
## Upgrade tree: one row per rank, two nodes per row. Built entirely in code.
## Click a node to pick it, click the picked node to upgrade it.

signal detail_requested(anchor: Control, text: String)
signal detail_closed

const GOLD := Color("f5c66b")

var _list: VBoxContainer
var _buy_buttons: Dictionary = {}   # Button -> cost


func _init() -> void:
	add_theme_stylebox_override("panel", _box(Color("1a1c2c"), Color("41496b")))
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 2)
	add_child(_list)
	hide()


func _ready() -> void:
	GameState.currency_changed.connect(_on_currency_changed)


func show_for(hero_id: StringName, data: AbilityData, ability_rank: int) -> void:
	_buy_buttons.clear()
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	show()

	var title := _add_label(_list, "%s  R%d" % [data.display_name.to_upper(), ability_rank])
	title.add_theme_color_override("font_color", GOLD)

	if data.nodes.is_empty():
		_add_label(_list, "NO NODES YET")
		return

	for r in range(1, AbilityNode.NODE_RANKS + 1):
		var options: Array[AbilityNode] = data.nodes_for_rank(r)
		if options.is_empty():
			continue

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 2)
		_list.add_child(row)
		_add_label(row, str(r))

		var pick: Dictionary = GameState.node_pick(hero_id, data.id, r)
		var chosen: AbilityNode = null
		if not pick.is_empty():
			chosen = data.find_node(pick["id"])

		for node in options:
			var b := _add_node_button(row)
			var tip: String = "%s\n%s PER LV" % [node.display_name, node.bonus_text(1)]

			if ability_rank < r:
				var lv: int = data.rank_levels[r - 1] if r <= data.rank_levels.size() else 0
				b.text = "%s\nLV %d" % [node.display_name, lv]
				b.disabled = true
			elif chosen == null:
				b.text = "%s\nPICK" % node.display_name
				b.pressed.connect(GameState.choose_node.bind(hero_id, data, node))
				tip += "\nCLICK TO PICK"
			elif node == chosen:
				var level: int = pick["level"]
				var cost: int = node.upgrade_cost(level)
				for state in ["normal", "hover", "pressed", "disabled"]:
					b.add_theme_stylebox_override(state, _box(Color("333c57"), GOLD))
				tip = "%s %d/%d\nNOW %s" % [
					node.display_name, level, node.max_level, node.bonus_text(level)]
				if cost < 0:
					b.text = "%s\nMAX" % node.display_name
				else:
					b.text = "%s\n%d/%d  %d" % [node.display_name, level, node.max_level, cost]
					tip += "\nNEXT %s\nCOST %d" % [node.bonus_text(level + 1), cost]
					b.pressed.connect(GameState.upgrade_node.bind(hero_id, data, r))
					_buy_buttons[b] = cost
			else:
				b.modulate.a = 0.5
				if int(pick["level"]) == 1:
					b.text = "%s\nSWAP" % node.display_name
					b.pressed.connect(GameState.choose_node.bind(hero_id, data, node))
					tip += "\nFREE SWAP"
				else:
					b.text = "%s\n-" % node.display_name
					b.disabled = true

			b.mouse_entered.connect(func(): detail_requested.emit(b, tip))
			b.mouse_exited.connect(func(): detail_closed.emit())

	_on_currency_changed(GameState.currency)


func _add_label(parent: Node, text: String) -> Label:
	var l := Label.new()
	l.text = text
	parent.add_child(l)
	return l


func _add_node_button(row: HBoxContainer) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 24)
	row.add_child(b)
	return b


func _box(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.anti_aliasing = false
	sb.set_content_margin_all(2)
	return sb


# Only toggles buttons, since currency changes often.
func _on_currency_changed(amount: float) -> void:
	for b: Button in _buy_buttons:
		b.disabled = amount < _buy_buttons[b]
