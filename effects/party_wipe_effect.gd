class_name WipeEffect
extends Node2D
## One-shot party wipe banner over the action strip. Add as a child of World;
## it frees itself when done.

const VIEW := Vector2(320.0, 144.0)   # the action strip
const STRIP_TOP := 144.0              # strip's top edge in World space
const BANNER_Y := 60.0                # banner center, from the top of the strip

const TITLE := "GET STRONGER"
const SUBTITLE := "PARTY DEFEATED"

const COLOR_TEXT := Color("ff5a7a")
const COLOR_SUB := Color("f4f4f4")
const COLOR_EDGE := Color("a8283c")
const COLOR_TINT := Color("2a0a14")   # very dark red
const COLOR_DARK := Color("1a1c2c")

const DIM_ALPHA := 0.7
const START_DELAY := 0.35             # lets the last death animation read
const IN_TIME := 0.4
const HOLD_TIME := 0.95
const OUT_TIME := 0.3
const DURATION := START_DELAY + IN_TIME + HOLD_TIME + OUT_TIME   # 2.0 s

static var _pixel_tex: ImageTexture


static func play(parent: Node) -> WipeEffect:
	var fx := WipeEffect.new()
	parent.add_child(fx)
	return fx


func _ready() -> void:
	position = Vector2(0.0, STRIP_TOP)
	z_index = 100
	
	var dim := _rect(self, Vector2.ZERO, VIEW, Color(COLOR_TINT, 0.0))
	
	# Two dark shutters that slam in from the sides and meet in the middle.
	var half := Vector2(VIEW.x * 0.5, 40.0)
	var top := BANNER_Y - half.y * 0.5
	var left := _rect(self, Vector2(-half.x, top), half, Color(COLOR_DARK, 0.85))
	var right := _rect(self, Vector2(VIEW.x, top), half, Color(COLOR_DARK, 0.85))
	for shutter: ColorRect in [left, right]:
		_rect(shutter, Vector2.ZERO, Vector2(half.x, 1.0), COLOR_EDGE)
		_rect(shutter, Vector2(0.0, half.y - 1.0), Vector2(half.x, 1.0), COLOR_EDGE)
	
	var embers := _build_embers()
	
	# Title drops from above the strip, subtitle fades in after it lands.
	var title := _label(TITLE, 16, COLOR_TEXT, BANNER_Y - 5.0)
	var sub := _label(SUBTITLE, 8, COLOR_SUB, BANNER_Y + 11.0)
	var title_y := title.position.y
	title.position.y = -30.0
	title.modulate.a = 0.0
	sub.modulate.a = 0.0
	
	var tw := create_tween()
	tw.tween_interval(START_DELAY)
	tw.tween_callback(func(): embers.emitting = true)
	
	# Intro
	tw.tween_property(dim, "color:a", DIM_ALPHA, IN_TIME)
	tw.parallel().tween_property(left, "position:x", 0.0, IN_TIME * 0.6) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(right, "position:x", half.x, IN_TIME * 0.6) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(title, "modulate:a", 1.0, 0.1)
	tw.parallel().tween_property(title, "position:y", title_y, IN_TIME) \
			.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	
	# Hold
	tw.tween_property(sub, "modulate:a", 1.0, 0.2)
	tw.tween_interval(HOLD_TIME - 0.2)
	
	# Outro: everything fades while the shutters pull apart.
	tw.tween_property(dim, "color:a", 0.0, OUT_TIME)
	tw.parallel().tween_property(left, "position:x", -half.x, OUT_TIME)
	tw.parallel().tween_property(right, "position:x", VIEW.x, OUT_TIME)
	tw.parallel().tween_property(title, "modulate:a", 0.0, OUT_TIME)
	tw.parallel().tween_property(sub, "modulate:a", 0.0, OUT_TIME)
	tw.parallel().tween_property(embers, "modulate:a", 0.0, OUT_TIME)
	tw.tween_callback(queue_free)
	
	# Impact shake when the title first hits.
	var shake := create_tween()
	shake.tween_interval(START_DELAY + IN_TIME * 0.36)
	for offset: float in [3.0, -3.0, 2.0, -1.0, 0.0]:
		shake.tween_property(self, "position:x", offset, 0.03)


func _build_embers() -> CPUParticles2D:
	if _pixel_tex == null:
		var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_pixel_tex = ImageTexture.create_from_image(img)
	
	var ramp := Gradient.new()
	ramp.set_color(0, COLOR_TEXT)
	ramp.set_color(1, Color(COLOR_EDGE, 0.0))
	
	var p := CPUParticles2D.new()
	p.texture = _pixel_tex
	p.emitting = false
	p.amount = 24
	p.lifetime = 1.4
	p.position = Vector2(VIEW.x * 0.5, 0.0)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(VIEW.x * 0.5, 1.0)
	p.direction = Vector2.DOWN
	p.spread = 5.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 30.0
	p.initial_velocity_max = 70.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0
	p.color_ramp = ramp
	add_child(p)
	return p


func _rect(parent: Node, pos: Vector2, sz: Vector2, color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.position = pos
	r.size = sz
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


func _label(text: String, font_size: int, color: Color, center_y: float) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", COLOR_DARK)
	l.add_theme_constant_override("outline_size", 2)
	add_child(l)
	
	var h := l.get_minimum_size().y
	l.size = Vector2(VIEW.x, h)
	l.position = Vector2(0.0, roundf(center_y - h * 0.5))
	return l
