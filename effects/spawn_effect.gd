class_name SpawnEffect
extends Node2D

# Light beam + ground ring + rising pixels; the hero appears out of the beam.
# Usage: SpawnEffect.play(hero)   (call after the hero is in the tree)

const DURATION := 0.7
const REVEAL_AT := 0.25      # fraction of DURATION when the hero appears
const FEET_Y := 15.0
const BEAM_HEIGHT := 56.0
const BEAM_WIDTH := 16.0
const RING_RADIUS := 18.0
const SPARK_COUNT := 10
const COLOR_CORE := Color("f4f4f4")
const COLOR_GLOW := Color("73eff7")

var _hero: Hero
var _time: float = 0.0
var _sparks: Array[Vector3] = []   # x offset, start delay, rise height


static func play(hero: Hero) -> SpawnEffect:
	var fx := SpawnEffect.new()
	fx._hero = hero
	fx.position = hero.position
	fx.z_index = hero.z_index
	hero.modulate = Color(1, 1, 1, 0)   # hidden at once, so there is no one-frame pop
	hero.get_parent().add_child(fx)     # sibling, so hero.modulate doesn't affect it
	return fx


func _ready() -> void:
	for i in SPARK_COUNT:
		_sparks.append(Vector3(
			randf_range(-10.0, 10.0),
			randf_range(0.0, 0.4),
			randf_range(16.0, 34.0)))


func _process(delta: float) -> void:
	if not is_instance_valid(_hero):
		queue_free()
		return
	if _hero.is_dead:
		queue_free()   # leave modulate to the death fade
		return
	
	_time += delta
	var p: float = minf(_time / DURATION, 1.0)
	position = _hero.position   # follows heroes walking to a new slot
	z_index = _hero.z_index
	
	if p >= REVEAL_AT:
		# Starts overbright, settles to normal
		var k: float = clampf((p - REVEAL_AT) / 0.5, 0.0, 1.0)
		var b: float = lerpf(4.0, 1.0, k)
		_hero.modulate = Color(b, b, b, 1.0)
	
	queue_redraw()
	
	if p >= 1.0:
		_hero.modulate = Color.WHITE
		queue_free()


func _draw() -> void:
	var p: float = minf(_time / DURATION, 1.0)
	_draw_beam(p)
	_draw_ring(p)
	_draw_sparks(p)


func _draw_beam(p: float) -> void:
	if p >= 0.65:
		return
	# Snaps open quickly, then narrows away
	var open: float = clampf(p / 0.12, 0.0, 1.0)
	var close: float = 1.0 - clampf((p - REVEAL_AT) / 0.4, 0.0, 1.0)
	var w: float = roundf(BEAM_WIDTH * open * close)
	if w < 1.0:
		return
	var half: float = floorf(w / 2.0)
	var top: float = FEET_Y - BEAM_HEIGHT
	draw_rect(Rect2(-half, top, w, BEAM_HEIGHT), Color(COLOR_GLOW, 0.5))
	var core: float = maxf(1.0, roundf(w * 0.4))
	draw_rect(Rect2(-floorf(core / 2.0), top, core, BEAM_HEIGHT), Color(COLOR_CORE, 0.9))


func _draw_ring(p: float) -> void:
	var r: float = lerpf(4.0, RING_RADIUS, ease(p, 0.4))
	var col := Color(COLOR_GLOW, 1.0 - p)
	for i in 28:
		var a: float = TAU * i / 28.0
		var pt := Vector2(cos(a) * r, sin(a) * r * 0.35 + FEET_Y).round()
		draw_rect(Rect2(pt, Vector2.ONE), col)


func _draw_sparks(p: float) -> void:
	for s in _sparks:
		var k: float = (p - s.y) / (1.0 - s.y)
		if k <= 0.0:
			continue
		var pt := Vector2(s.x, FEET_Y - s.z * k).round()
		draw_rect(Rect2(pt, Vector2(1, 2)), Color(COLOR_CORE.lerp(COLOR_GLOW, k), 1.0 - k))
