class_name LevelUpEffect
extends Node2D
## One-shot level-up visual. Add as a child of a Hero; it frees itself when done.

const COLOR_CORE := Color("fff2a0")
const COLOR_EDGE := Color("f5a623")   # matches the legendary rarity color in hud_theme
const BEAM_WIDTH := 28.0
const BEAM_HEIGHT := 56.0
const DURATION := 1.0

const TEXT := "LEVEL UP!"
const TEXT_WIDTH := 80.0
const TEXT_START_Y := -54.0    # relative to the feet, just above the head
const TEXT_RISE := 14.0
const TEXT_TIME := 1.3

static var _pixel_tex: ImageTexture
static var _beam_tex: GradientTexture2D


func _ready() -> void:
	var beam := _build_beam()
	_build_sparkles()
	_build_text()
	
	# Beam: shoots up, then narrows and fades.
	beam.scale = Vector2(1.0, 0.1)
	beam.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_property(beam, "scale:y", 1.0, 0.15).set_ease(Tween.EASE_OUT)
	tw.tween_property(beam, "scale:x", 0.2, DURATION - 0.15)
	tw.parallel().tween_property(beam, "modulate:a", 0.0, DURATION - 0.15)
	tw.tween_interval(0.6)            # let the last sparkles finish
	tw.tween_callback(queue_free)


func _build_beam() -> Sprite2D:
	if _beam_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(COLOR_CORE, 0.85))   # bottom: bright
		g.set_color(1, Color(COLOR_EDGE, 0.0))    # top: transparent
		_beam_tex = GradientTexture2D.new()
		_beam_tex.gradient = g
		_beam_tex.fill = GradientTexture2D.FILL_LINEAR
		_beam_tex.fill_from = Vector2(0.0, 1.0)
		_beam_tex.fill_to = Vector2(0.0, 0.0)
		_beam_tex.width = int(BEAM_WIDTH)
		_beam_tex.height = int(BEAM_HEIGHT)
	
	var beam := Sprite2D.new()
	beam.texture = _beam_tex
	beam.centered = false
	beam.offset = Vector2(-BEAM_WIDTH * 0.5, -BEAM_HEIGHT)   # base sits at the hero's feet
	add_child(beam)
	return beam


func _build_sparkles() -> void:
	if _pixel_tex == null:
		var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_pixel_tex = ImageTexture.create_from_image(img)
	
	var ramp := Gradient.new()
	ramp.set_color(0, COLOR_CORE)
	ramp.set_color(1, Color(COLOR_EDGE, 0.0))
	
	var p := CPUParticles2D.new()
	p.texture = _pixel_tex
	p.one_shot = true
	p.emitting = true
	p.amount = 16
	p.lifetime = 0.9
	p.explosiveness = 0.5
	p.position = Vector2(0.0, -22.0)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(11.0, 20.0)
	p.direction = Vector2.UP
	p.spread = 8.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 20.0
	p.initial_velocity_max = 45.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0
	p.color_ramp = ramp
	p.z_index = 1                   # sparkles draw over the sprite; the beam stays behind it
	add_child(p)


func _build_text() -> void:
	var label := Label.new()
	label.text = TEXT
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size = Vector2(TEXT_WIDTH, 10.0)
	label.position = Vector2(-TEXT_WIDTH * 0.5, TEXT_START_Y)
	label.z_index = 12            # above the health/status bars (z_index 10)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", COLOR_CORE)
	label.add_theme_color_override("font_outline_color", Color("1a1c2c"))   # darkest palette color
	label.add_theme_constant_override("outline_size", 2)
	label.modulate.a = 0.0
	add_child(label)
	
	# Fade in fast, rise the whole time, fade out over the last third.
	var tw := create_tween().set_parallel(true)
	tw.tween_property(label, "modulate:a", 1.0, 0.12)
	tw.tween_property(label, "position:y", TEXT_START_Y - TEXT_RISE, TEXT_TIME) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(label, "modulate:a", 0.0, TEXT_TIME * 0.35) \
			.set_delay(TEXT_TIME * 0.65)
