class_name HudAmbience
extends Control
## Drifting pixel particles behind the HUD content. Redraws at 15 fps to stay cheap.

const STEP := 1.0 / 15.0
const HEART := [Rect2(0, 0, 2, 2), Rect2(3, 0, 2, 2), Rect2(0, 1, 5, 2),
		Rect2(1, 3, 3, 1), Rect2(2, 4, 1, 1)]

const PETAL := [Rect2(1, 0, 2, 1), Rect2(0, 1, 4, 1), Rect2(1, 2, 3, 1)]
const LEAF := [Rect2(0, 0, 2, 1), Rect2(1, 1, 3, 1), Rect2(3, 2, 3, 1), Rect2(5, 3, 2, 1)]
const SPARK := [Rect2(1, 0, 1, 3), Rect2(0, 1, 3, 1)]
const DUST := [Rect2(0, 0, 4, 1), Rect2(5, 0, 1, 1)]
const PATTERNS := {
	HudThemeData.Shape.HEART: HEART,
	HudThemeData.Shape.PETAL: PETAL,
	HudThemeData.Shape.LEAF: LEAF,
	HudThemeData.Shape.SPARK: SPARK,
	HudThemeData.Shape.DUST: DUST,
}

var _data: HudThemeData
var _points: Array[Vector2] = []   # positions as 0..1 of the panel
var _time: float = 0.0
var _accum: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func apply(data: HudThemeData) -> void:
	_data = data
	_points.clear()
	for i in data.particle_count:
		_points.append(Vector2(randf(), randf()))
	set_process(data.particle_count > 0)
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or size.x <= 0.0 or size.y <= 0.0:
		return
	_accum += delta
	if _accum < STEP:
		return
	for i in _points.size():
		var p: Vector2 = _points[i] + _data.particle_velocity * _accum / size
		_points[i] = Vector2(fposmod(p.x, 1.0), fposmod(p.y, 1.0))
	_time += _accum
	_accum = 0.0
	queue_redraw()


func _draw() -> void:
	if _data == null or _data.particle_shape == HudThemeData.Shape.NONE:
		return
	for i in _points.size():
		var pos := (_points[i] * size + Vector2(sin(_time + i) * 3.0, 0.0)).floor()
		var c := _data.particle_color
		c.a *= 0.55 + 0.45 * sin(_time * 2.0 + i * 1.7)   # twinkle
		if PATTERNS.has(_data.particle_shape):
			for r: Rect2 in PATTERNS[_data.particle_shape]:
				draw_rect(Rect2(pos + r.position, r.size), c)
		else:
			var s := 1.0 + (i % 2)
			draw_rect(Rect2(pos, Vector2(s, s)), c)
