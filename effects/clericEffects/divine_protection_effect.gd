class_name DivineProtectionEffect
extends Node2D
## Divine Protection visual: a bubble pops up around the shielded unit, shimmers
## while the shield holds, then bursts when it breaks or expires. Frees itself.

const BASE := Color("cdbeaf")    # main shield colour
const LIGHT := Color("ebe3da")   # upper rim
const SHINE := Color("fffaf0")   # glints
const SHADE := Color("a89584")   # lower rim

const RADIUS := Vector2(18.0, 18.0)
const LAND_OFFSET := 8.0         # same ground offset as ConvergenceEffect
const NUDGE := Vector2(0, -8)

const POP_TIME := 0.20
const BURST_TIME := 0.25
const SHARDS := 8

var _target: Combatant
var _time: float = 0.0
var _burst_time: float = -1.0    # below 0 = not bursting yet


static func play(target: Combatant) -> void:
	# A recast replaces the old bubble instead of stacking
	for child in target.get_children():
		if child is DivineProtectionEffect:
			child.queue_free()
	
	var fx := DivineProtectionEffect.new()
	fx._target = target
	fx.position = Vector2(0.0, Hero.FX_FEET_Y + LAND_OFFSET - RADIUS.y + 2.0) + NUDGE
	fx.z_index = 5               # above the sprite, below the bars (10)
	target.add_child(fx)         # child of the target, so it follows them


func _process(delta: float) -> void:
	_time += delta
	
	if _burst_time >= 0.0:
		_burst_time += delta
		if _burst_time >= BURST_TIME:
			queue_free()
			return
	elif _time >= POP_TIME and not _target.has_shield():
		_burst_time = 0.0        # always finishes the pop before bursting
	
	queue_redraw()


func _draw() -> void:
	var size_mult: float = 1.0
	var alpha: float = 1.0
	var burst: float = 0.0
	
	if _burst_time >= 0.0:
		burst = clampf(_burst_time / BURST_TIME, 0.0, 1.0)
		size_mult = 1.0 + 0.35 * burst
		alpha = 1.0 - burst
	else:
		# Ease out with a small overshoot
		var p: float = clampf(_time / POP_TIME, 0.0, 1.0) - 1.0
		size_mult = 1.0 + 2.70158 * p * p * p + 1.70158 * p * p
	
	var rx: int = roundi(RADIUS.x * size_mult)
	var ry: int = roundi(RADIUS.y * size_mult)
	if rx < 2 or ry < 2:
		return
	
	var pulse: float = 0.5 + 0.5 * sin(_time * 5.0)
	
	# Translucent body
	for y in range(-ry, ry + 1):
		var w: int = _half_width(y, rx, ry)
		draw_rect(Rect2(-w, y, w * 2 + 1, 1), Color(BASE, (0.12 + 0.08 * pulse) * alpha))
	
	# Soft halo, then the solid rim
	_draw_ring(rx + 1, ry + 1, Color(BASE, 0.3 * alpha), Color(BASE, 0.3 * alpha))
	_draw_ring(rx, ry, Color(LIGHT, 0.9 * alpha), Color(SHADE, 0.9 * alpha))
	
	# Curved reflection on the upper left
	for deg: float in [200.0, 210.0, 220.0, 230.0, 240.0]:
		_draw_dot(_rim_point(deg_to_rad(deg), rx - 3, ry - 3), 1.0, Color(SHINE, 0.85 * alpha))
	
	# Glint travelling around the rim, with a fading tail
	for i in 4:
		var angle: float = _time * 4.0 - i * 0.18
		_draw_dot(_rim_point(angle, rx, ry), 2.0 if i == 0 else 1.0,
				Color(SHINE, (1.0 - i * 0.25) * alpha))
	
	# Shards flying off when it bursts
	if burst > 0.0:
		for i in SHARDS:
			var angle: float = TAU * i / SHARDS
			var reach: int = roundi(8.0 * burst)
			_draw_dot(_rim_point(angle, rx + reach, ry + reach), 2.0,
					Color(SHINE if i % 2 == 0 else BASE, alpha))


# Width of the ellipse on one pixel row
func _half_width(y: int, rx: int, ry: int) -> int:
	var n: float = float(y) / (ry + 0.5)
	return roundi(rx * sqrt(maxf(0.0, 1.0 - n * n)))


# 1 px ellipse outline with no gaps
func _draw_ring(rx: int, ry: int, top: Color, bottom: Color) -> void:
	for y in range(-ry, ry + 1):
		var w: int = _half_width(y, rx, ry)
		var next_y: int = y + signi(y)   # neighbouring row toward the outside
		var next_w: int = -1 if absi(next_y) > ry else _half_width(next_y, rx, ry)
		var length: int = maxi(1, w - next_w)
		var color: Color = top if y <= 0 else bottom
		
		if length > w:
			draw_rect(Rect2(-w, y, w * 2 + 1, 1), color)
		else:
			draw_rect(Rect2(-w, y, length, 1), color)
			draw_rect(Rect2(w - length + 1, y, length, 1), color)


func _rim_point(angle: float, rx: int, ry: int) -> Vector2:
	return Vector2(cos(angle) * rx, sin(angle) * ry).round()


func _draw_dot(at: Vector2, size: float, color: Color) -> void:
	draw_rect(Rect2(at, Vector2(size, size)), color)
