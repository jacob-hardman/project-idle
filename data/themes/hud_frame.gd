class_name HudFrame
extends Control
## Animated, theme-specific border drawn over whatever control it is added to.

const STEP := 1.0 / 15.0
const GLINT_SPEED := 40.0   # pixels per second around the border
const BIG := 32.0           # decorations only appear on frames at least this large

const SUN_SHADE := Color("8a5a10")
const SUN_GOLD := Color("f2bc3a")
const SUN_LIGHT := Color("ffe680")
const SUN_WHITE := Color("fffaea")

var style: HudThemeData.Frame = HudThemeData.Frame.NONE
var _time: float = 0.0
var _accum: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func set_style(value: HudThemeData.Frame) -> void:
	style = value
	visible = style != HudThemeData.Frame.NONE
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_accum += delta
	if _accum >= STEP:
		_time += _accum
		_accum = 0.0
		queue_redraw()


func _draw() -> void:
	match style:
		HudThemeData.Frame.SUN:
			_draw_sun()


func _draw_sun() -> void:
	var outer := Rect2(Vector2.ZERO, size.floor())
	var inner := outer.grow(-1.0)
	var pulse: float = 0.5 + 0.5 * sin(_time * 2.0)
	
	_outline(outer, SUN_SHADE)
	_outline(inner, SUN_GOLD.lerp(SUN_LIGHT, pulse * 0.5))
	
	# Two glints chasing each other around the gold line
	var length: float = 2.0 * (inner.size.x + inner.size.y) - 4.0
	for glint in 2:
		var head: float = _time * GLINT_SPEED + glint * length * 0.5
		for i in 7:
			var c := SUN_WHITE
			c.a = 1.0 - i / 7.0
			_px(_along(inner, fposmod(head - i, length)), c)
	
	if minf(size.x, size.y) < BIG:
		return
	
	_draw_half_sun(Vector2(floorf(size.x * 0.5), 2.0), pulse)
	for corner: Vector2 in [Vector2(3, 3), Vector2(outer.size.x - 4, 3),
			Vector2(3, outer.size.y - 4), Vector2(outer.size.x - 4, outer.size.y - 4)]:
		_draw_sparkle(corner, pulse)


# A small sun rising from the top edge, with rays that breathe.
func _draw_half_sun(top: Vector2, pulse: float) -> void:
	var widths := [11, 9, 7, 3]
	for y in widths.size():
		var w: int = widths[y]
		draw_rect(Rect2(top + Vector2(-(w - 1) / 2.0, y), Vector2(w, 1)),
			SUN_GOLD if y < 2 else SUN_LIGHT)
	
	var reach: int = 2 + roundi(pulse * 2.0)
	for i in reach:
		_px(top + Vector2(0, 5 + i), SUN_LIGHT)
		_px(top + Vector2(-6 - i, 2 + i), SUN_LIGHT)
		_px(top + Vector2(6 + i, 2 + i), SUN_LIGHT)
		_px(top + Vector2(-8 - i, 0), SUN_GOLD)
		_px(top + Vector2(8 + i, 0), SUN_GOLD)


func _draw_sparkle(center: Vector2, pulse: float) -> void:
	var arm: int = 1 + roundi(pulse)
	draw_rect(Rect2(center - Vector2(arm, 0), Vector2(arm * 2 + 1, 1)), SUN_LIGHT)
	draw_rect(Rect2(center - Vector2(0, arm), Vector2(1, arm * 2 + 1)), SUN_LIGHT)
	_px(center, SUN_WHITE)


func _outline(r: Rect2, c: Color) -> void:
	draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), c)
	draw_rect(Rect2(Vector2(r.position.x, r.end.y - 1), Vector2(r.size.x, 1)), c)
	draw_rect(Rect2(r.position, Vector2(1, r.size.y)), c)
	draw_rect(Rect2(Vector2(r.end.x - 1, r.position.y), Vector2(1, r.size.y)), c)


# The pixel `d` steps clockwise from the top left corner of the outline.
func _along(r: Rect2, d: float) -> Vector2:
	var w: float = r.size.x - 1.0
	var h: float = r.size.y - 1.0
	d = floorf(d)
	if d < w:
		return r.position + Vector2(d, 0)
	if d < w + h:
		return r.position + Vector2(w, d - w)
	if d < 2.0 * w + h:
		return r.position + Vector2(w - (d - w - h), h)
	return r.position + Vector2(0, h - (d - 2.0 * w - h))


func _px(pos: Vector2, c: Color) -> void:
	draw_rect(Rect2(pos, Vector2.ONE), c)
