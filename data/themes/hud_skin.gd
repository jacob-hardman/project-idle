class_name HudSkin
extends Node
## Applies a HudThemeData to the HUD and adds the small animations.

var _hud: CanvasLayer
var _ambience: HudAmbience


func setup(hud: CanvasLayer, panel: Control) -> void:
	_hud = hud
	_ambience = HudAmbience.new()
	panel.add_child(_ambience)
	panel.move_child(_ambience, 0)   # above the background, behind the content
	_ambience.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	
	# The HUD rebuilds buttons often, so hook them as they appear.
	get_tree().node_added.connect(_hook_button)
	for node in hud.find_children("*", "BaseButton", true, false):
		_hook_button(node)


func apply(data: HudThemeData) -> void:
	var theme: Theme = null if data.use_project_theme else _build(data)
	for child in _hud.get_children():
		if child is Control:
			(child as Control).theme = theme
	_ambience.apply(data)


func pop(c: Control, amount: float = 1.15) -> void:
	if c.has_meta(&"juice"):
		var old: Tween = c.get_meta(&"juice")
		if old.is_valid():
			old.kill()
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2.ONE
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2.ONE * amount, 0.05)
	tw.tween_property(c, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK)
	c.set_meta(&"juice", tw)


func fade_in(pages: Array) -> void:
	for page: Control in pages:
		if page.visible:
			page.modulate.a = 0.0
			page.create_tween().tween_property(page, "modulate:a", 1.0, 0.15)


func _hook_button(node: Node) -> void:
	var b := node as BaseButton
	if b == null or not _hud.is_ancestor_of(b):
		return
	var cb := pop.bind(b, 0.9)   # squash on press
	if not b.button_down.is_connected(cb):
		b.button_down.connect(cb)


func _build(d: HudThemeData) -> Theme:
	var t: Theme = ThemeDB.get_project_theme().duplicate()   # keeps the font
	
	t.set_stylebox("normal", "Button", _box(d.button, d.border, 2))
	t.set_stylebox("hover", "Button", _box(d.hover, d.accent, 2))
	t.set_stylebox("pressed", "Button", _box(d.bg_dark, d.accent, 2))
	t.set_stylebox("disabled", "Button", _box(d.bg_dark, d.border.darkened(0.55), 2))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("panel", "Panel", _box(d.panel, d.border, 3))
	t.set_stylebox("panel", "PanelContainer", _box(d.panel, d.border, 3))
	
	for type: StringName in [&"ProgressBar", &"XpBar", &"StageBar"]:
		t.set_stylebox("background", type, _box(d.bg_dark, d.border, 1))
		t.set_stylebox("fill", type, _box(d.accent, d.border, 1))
	
	t.set_stylebox("scroll", "VScrollBar", _box(d.bg_dark, d.bg_dark, 1))
	for item: StringName in [&"grabber", &"grabber_highlight", &"grabber_pressed"]:
		t.set_stylebox(item, "VScrollBar", _box(d.border, d.border, 1))
	
	t.set_color("font_color", "Label", d.text)
	for item: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color"]:
		t.set_color(item, "Button", d.text)
	t.set_color("font_disabled_color", "Button", d.dim_text)
	# Outline matches the panel, so dark text on light themes stays crisp.
	for type: StringName in [&"Label", &"Button"]:
		t.set_color("font_outline_color", type, d.bg_dark)
	return t


func _box(bg: Color, border: Color, margin: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.anti_aliasing = false
	sb.set_content_margin_all(margin)
	return sb
