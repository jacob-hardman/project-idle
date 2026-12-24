class_name ConvergenceEffect
extends Node2D
## Elemental Convergence visual: a beam shoots up from the caster, then a strike
## falls on every enemy on screen. Calls on_impact(enemy) as each strike lands.
## Frees itself when done.

const COLOR := Color("ebede9")

const PLAY_HEIGHT := 144.0   # height of the action strip
const OVERSHOOT := 8.0       # how far past the top the beams reach

const RISE_TIME := 0.12      # beam head travels to the top
const LEAVE_TIME := 0.09     # beam tail follows it off screen
const GATHER_TIME := 0.15    # pause before the strikes
const FALL_TIME := 0.09
const FADE_TIME := 0.30
const STAGGER := 0.0        # delay between neighbouring strikes

const UP_WIDTH := 6.0
const STRIKE_WIDTH := 12.0
const LAND_OFFSET := 8.0

var _caster: Combatant
var _on_impact: Callable
var _origin: Vector2
var _time: float = 0.0
var _struck: bool = false
var _strikes: Array[Dictionary] = []


static func play(caster: Combatant, offset: Vector2, on_impact: Callable) -> void:
	var fx := ConvergenceEffect.new()
	fx._caster = caster
	fx._on_impact = on_impact
	fx._origin = caster.global_position + offset
	fx.top_level = true      # draw in screen (canvas) coordinates
	fx.z_index = 20          # above units and their bars
	
	# Not a child of the caster, so it survives if the caster dies mid-effect
	var layer: Node = caster.get_tree().get_first_node_in_group(&"projectile_layer")
	if layer == null:
		layer = caster.get_parent()
	layer.add_child(fx)


func _process(delta: float) -> void:
	_time += delta
	
	if not _struck and _time >= RISE_TIME + LEAVE_TIME + GATHER_TIME:
		_begin_strikes()
	
	var finished: bool = _struck
	for s in _strikes:
		var enemy = s["enemy"]   # untyped on purpose: it may have been freed
		var alive: bool = is_instance_valid(enemy) and not enemy.is_dead
		if alive:
			s["x"] = enemy.global_position.x
			s["feet"] = enemy.global_position.y + Hero.FX_FEET_Y + LAND_OFFSET
		
		var t: float = _time - s["start"]
		if not s["hit"] and t >= FALL_TIME:
			s["hit"] = true
			if alive and is_instance_valid(_caster):
				_on_impact.call(enemy)
		
		if t < FALL_TIME + FADE_TIME:
			finished = false
	
	queue_redraw()
	if finished:
		queue_free()


# Targets are picked now, not at cast time, so late arrivals are hit too.
func _begin_strikes() -> void:
	_struck = true
	if not is_instance_valid(_caster):
		return
	
	var targets := _caster.resolve_targets(AbilityData.Targets.ALL_ENEMIES)
	targets.sort_custom(func(a: Combatant, b: Combatant):
		return a.global_position.x < b.global_position.x)
	
	for i in targets.size():
		var e: Combatant = targets[i]
		_strikes.append({
			"enemy": e,
			"start": _time + i * STAGGER,
			"x": e.global_position.x,
			"feet": e.global_position.y + Hero.FX_FEET_Y + LAND_OFFSET,
			"hit": false,
		})


func _draw() -> void:
	# Top of the action strip, whether the panel is open or collapsed
	var top: float = get_viewport_rect().size.y - PLAY_HEIGHT - OVERSHOOT
	
	# 1. Beam up from the staff
	if _time < RISE_TIME + LEAVE_TIME:
		var p: float = clampf(_time / RISE_TIME, 0.0, 1.0)
		var head: float = lerpf(_origin.y, top, 1.0 - (1.0 - p) * (1.0 - p))
		var q: float = clampf((_time - RISE_TIME) / LEAVE_TIME, 0.0, 1.0)
		var tail: float = lerpf(_origin.y, top, q)
		_draw_beam(_origin.x, head, tail, UP_WIDTH, 1.0)
		
		var flare: float = roundf(10.0 * (1.0 - q))
		draw_rect(Rect2((_origin - Vector2(flare, flare) * 0.5).round(),
				Vector2(flare, flare)), Color(COLOR, 0.6))
	
	# 2. Strikes down on each enemy
	for s in _strikes:
		var t: float = _time - s["start"]
		if t < 0.0:
			continue
		if t < FALL_TIME:
			var bottom: float = lerpf(top, s["feet"], t / FALL_TIME)
			_draw_beam(s["x"], top, bottom, STRIKE_WIDTH, 1.0)
			continue
		
		var f: float = clampf((t - FALL_TIME) / FADE_TIME, 0.0, 1.0)
		var k: float = 1.0 - f
		_draw_beam(s["x"], top, s["feet"], roundf(STRIKE_WIDTH * k), k)
		
		# Flat burst spreading along the ground
		var w: float = roundf(lerpf(8.0, 30.0, f))
		draw_rect(Rect2(roundf(s["x"] - w * 0.5), roundf(s["feet"] - 2.0), w, 2.0),
				Color(COLOR, k))


# Three stacked rects: soft glow, body, solid core. Whole pixels only.
func _draw_beam(x: float, y_top: float, y_bottom: float, width: float, alpha: float) -> void:
	if width < 1.0 or y_bottom <= y_top:
		return
	for layer: Vector2 in [Vector2(width + 4.0, 0.25), Vector2(width, 0.6),
			Vector2(maxf(1.0, roundf(width * 0.5)), 1.0)]:
		draw_rect(Rect2(roundf(x - layer.x * 0.5), roundf(y_top),
				layer.x, roundf(y_bottom - y_top)), Color(COLOR, layer.y * alpha))
