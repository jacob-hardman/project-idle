class_name HudFrame
extends Control
## Animated, theme-specific border drawn over whatever control it is added to.

const STEP := 1.0 / 15.0
const BIG := 32.0   # decorations only appear on frames at least this large
const F := HudThemeData.Frame

# [edge, line, light, spark, glint speed in px/s (0 = none)]
const LOOKS := {
	F.SUN: ["8a5a10", "f2bc3a", "ffe680", "fffaea", 40.0],
	F.VOID: ["1b0f3a", "6b4fb8", "b79cff", "f0eaff", 22.0],
	F.FIRE: ["5a1c0c", "e2571c", "ffc23d", "fff1a8", 60.0],
	F.LOVE: ["7d2a52", "ff7aa8", "ffd1e0", "fff4f8", 25.0],
	F.BLOSSOM: ["5e3a4c", "e58fae", "ffd7e4", "fff6f8", 0.0],
	F.BAMBOO: ["35502a", "8fb35a", "c4dc7a", "f3f7e6", 0.0],
	F.WESTERN: ["3a2412", "b8864b", "f2c66d", "fff0c8", 0.0],
	F.MECH: ["2a3946", "7f97a8", "3ef0d0", "e6fffb", 80.0],
	F.RAIN: ["26394a", "5f87a5", "9fd0f0", "e8f4fc", 0.0],
	F.SNOW: ["47607a", "a9c4dd", "e2f4ff", "ffffff", 18.0],
	F.STORM: ["27274a", "6c6cae", "ffe45c", "fffbe0", 110.0],
	F.FOX: ["6a3416", "e8823a", "ffd9a8", "fff6ea", 30.0],
	F.CAT: ["62434a", "e0a080", "ffd0a6", "fff5ee", 0.0],
	F.WOLF: ["232f4a", "7486ad", "c4d6ff", "eef2ff", 16.0],
	F.AQUARIUM: ["0e4a5c", "2fa4b8", "8ee8e0", "f0ffff", 0.0],
	F.DIAMOND: ["2b4a66", "7fc8ee", "cdf2ff", "ffffff", 55.0],
	F.NIGHTMARE: ["0b0308", "5a1020", "c21f3a", "ff5a6e", 0.0],
}

var style: HudThemeData.Frame = HudThemeData.Frame.NONE
var _time: float = 0.0
var _accum: float = 0.0
var _edge: Color
var _line: Color
var _light: Color
var _spark: Color


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func set_style(value: HudThemeData.Frame) -> void:
	style = value
	visible = LOOKS.has(style)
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
	if not LOOKS.has(style):
		return
	var look: Array = LOOKS[style]
	_edge = Color(look[0])
	_line = Color(look[1])
	_light = Color(look[2])
	_spark = Color(look[3])
	var pulse: float = 0.5 + 0.5 * sin(_time * 2.0)
	var w: float = floorf(size.x)
	var h: float = floorf(size.y)
	var inner := Rect2(1, 1, w - 2, h - 2)
	
	_outline(Rect2(0, 0, w, h), _edge)
	_outline(inner, _line.lerp(_light, pulse * 0.4))
	_glints(inner, look[4])
	
	if minf(w, h) < BIG:
		return
	match style:
		F.SUN: _sun(w, h, pulse)
		F.VOID: _void(w, h, inner)
		F.FIRE: _fire(w, h)
		F.LOVE: _love(w, h, pulse)
		F.BLOSSOM: _blossom(w, h)
		F.BAMBOO: _bamboo(w, h)
		F.WESTERN: _western(w, h, inner)
		F.MECH: _mech(w, h)
		F.RAIN: _rain(w, h)
		F.SNOW: _snow(w, h)
		F.STORM: _storm(w, h)
		F.FOX: _fox(w, h)
		F.CAT: _cat(w, h)
		F.WOLF: _wolf(w, h)
		F.AQUARIUM: _aquarium(w, h)
		F.DIAMOND: _diamond(w, h)
		F.NIGHTMARE: _nightmare(w, h)


#region Theme decorations
func _sun(w: float, h: float, pulse: float) -> void:
	var top := Vector2(floorf(w * 0.5), 2)
	_art(top + Vector2(-5, 0), ["lllllllllll", ".lllllllll.", "..sssssss..", "....sss...."])
	for i in 2 + roundi(pulse * 2.0):
		for off: Vector2 in [Vector2(0, 5 + i), Vector2(-6 - i, 2 + i), Vector2(6 + i, 2 + i)]:
			_px(top + off, _light)
	for c: Vector2 in [Vector2(3, 3), Vector2(w - 4, 3), Vector2(3, h - 4), Vector2(w - 4, h - 4)]:
		_sparkle(c, 1 + roundi(pulse))


func _void(w: float, h: float, inner: Rect2) -> void:
	for corner: Vector2 in [Vector2(2, 2), Vector2(w - 3, 2), Vector2(2, h - 3), Vector2(w - 3, h - 3)]:
		var dir := Vector2(1 if corner.x < w / 2 else -1, 1 if corner.y < h / 2 else -1)
		for i in 8:   # wriggling tendrils
			var wig := roundf(sin(_time * 3.0 + i * 0.8))
			_px(corner + Vector2(i * dir.x, wig), _line)
			_px(corner + Vector2(wig, i * dir.y), _line)
	var length := 2.0 * (inner.size.x + inner.size.y) - 4.0
	for i in 6:   # motes drifting the other way
		var p := _along(inner.grow(-2), fposmod(i * length / 6.0 - _time * 9.0, length - 16.0))
		draw_rect(Rect2(p, Vector2(2, 2)), _light)


func _fire(w: float, h: float) -> void:
	for x in range(2, int(w) - 2, 2):
		var tall := 3 + int(3.0 * absf(sin(_time * 7.0 + x * 1.3) * sin(_time * 3.0 + x * 0.4)))
		draw_rect(Rect2(x, h - 1 - tall, 2, tall), _line)
		var core := floorf(tall / 2.0)
		draw_rect(Rect2(x, h - 1 - core, 1, core), _light)
	for i in 4:   # embers rising up the sides
		var y := h - fposmod(_time * 14.0 + i * h / 4.0, h)
		_px(Vector2(3.0 if i % 2 == 0 else w - 4.0, y), _light)


func _love(w: float, h: float, pulse: float) -> void:
	var heart := [".ss.ss.", "slsssss", "sssssss", ".sssss.", "..sss..", "...s..."]
	var beat := Vector2(0, -roundf(pulse))
	_art(Vector2(2, 2) + beat, heart)
	_art(Vector2(w - 9, 2) + beat, heart)
	_art(Vector2(2, h - 9), heart)
	_art(Vector2(w - 9, h - 9), heart)


func _blossom(w: float, h: float) -> void:
	for i in 18:   # branches along the top left and bottom right
		var bend := floorf(i / 5.0)
		_px(Vector2(2 + i, 2 + bend), _edge.lightened(0.3))
		_px(Vector2(w - 3 - i, h - 3 - bend), _edge.lightened(0.3))
	var flower := [".l.l.", "llsll", ".sws.", "llsll", ".l.l."]
	for p: Vector2 in [Vector2(1, 1), Vector2(12, 3), Vector2(w - 6, h - 6), Vector2(w - 17, h - 8)]:
		_art(p, flower)
	var y := fposmod(_time * 8.0, h)
	_art(Vector2(w - 6 + roundf(sin(_time * 2.0) * 2.0), y), [".ll", "ll."])


func _bamboo(w: float, h: float) -> void:
	for x: float in [2.0, w - 5.0]:
		draw_rect(Rect2(x, 2, 3, h - 4), _line)
		draw_rect(Rect2(x, 2, 1, h - 4), _light)
		for y in range(9, int(h) - 4, 11):
			draw_rect(Rect2(x - 1, y, 5, 1), _edge)
	var sway := Vector2(roundf(sin(_time * 1.5)), 0)
	_art(Vector2(5, 6) + sway, ["ll....", ".llll.", "...sss"])
	_art(Vector2(w - 11, 17) - sway, ["....ll", ".llll.", "sss..."])


func _western(w: float, h: float, inner: Rect2) -> void:
	var length := int(2.0 * (inner.size.x + inner.size.y) - 4.0)
	for d in range(0, length, 4):   # rope stitching
		_px(_along(inner.grow(-2), mini(d, length - 17)), _light)
	for c: Vector2 in [Vector2(1, 1), Vector2(w - 5, 1), Vector2(1, h - 5), Vector2(w - 5, h - 5)]:
		_art(c, [".ll.", "lwse", "lsse", ".ee."])
	_art(Vector2(floorf(w / 2) - 4, 1), ["....l....", "...lll...", "lllwwwlll",
			"..lsssl..", "..ls.sl..", ".l.....l."])


func _mech(w: float, h: float) -> void:
	for corner: Vector2 in [Vector2(0, 0), Vector2(w, 0), Vector2(0, h), Vector2(w, h)]:
		var x: float = 0.0 if corner.x == 0 else w - 10
		var y: float = 0.0 if corner.y == 0 else h - 3
		draw_rect(Rect2(x, y, 10, 3), _line)
		draw_rect(Rect2(0.0 if corner.x == 0 else w - 3, 0.0 if corner.y == 0 else h - 10, 3, 10), _line)
	for i in 3:   # status lights blink in sequence
		var on := int(_time * 3.0) % 3 == i
		draw_rect(Rect2(floorf(w / 2) - 5 + i * 4, 2, 2, 2), _light if on else _edge)


func _rain(w: float, h: float) -> void:
	_art(Vector2(floorf(w / 2) - 7, 1), ["....llll.....", "..llllllll...",
			".llllllllllll", "sssssssssssss"])
	for i in 6:   # drops running down the sides
		var y := 4.0 + fposmod(_time * (18.0 + i * 3.0) + i * 11.0, h - 9.0)
		var x := 2.0 + (i % 3) * 2.0
		if i >= 3:
			x = w - 1.0 - x
		draw_rect(Rect2(x, y, 1, 3), _light)


func _snow(w: float, h: float) -> void:
	for x in range(1, int(w) - 1):
		var depth := 3 + int(1.5 + sin(x * 0.45) * 1.5)
		draw_rect(Rect2(x, 0, 1, depth), _spark)
		if x % 9 == 4:   # icicles
			draw_rect(Rect2(x, depth, 1, 3 + x % 4), _light)
	for x in range(1, int(w) - 1):
		draw_rect(Rect2(x, h - 2 - int(1.0 + sin(x * 0.3)), 1, 3), _light)


func _storm(w: float, _h: float) -> void:
	_art(Vector2(2, 1), ["...eeee.....", ".sssssssee..", "ssssssssssse", "eeeeeeeeeeee"])
	_art(Vector2(w - 14, 1), [".....eeee...", "..eesssssss.", "essssssssss", "eeeeeeeeeeee"])
	if fposmod(_time, 4.0) < 0.35:   # a small bolt, never a screen flash
		var bolt := ["..ll", ".ll.", "llll", "..l.", ".l..", "l..."]
		_art(Vector2(5, 5), bolt)
		_art(Vector2(w - 10, 5), bolt)


func _fox(w: float, h: float) -> void:
	var ear := ["s.....", "ss....", "swws..", "swwws.", "ssssss"]
	_art(Vector2(2, 2), ear)
	_art(Vector2(w - 8, 2), ear, true)
	var flick := Vector2(0, -roundf(maxf(0.0, sin(_time * 3.0))))
	_art(Vector2(w - 13, h - 10) + flick, [".......ww..", "......wwws.", "......ssss.",
			".....ssss..", "..sssssss..", "ssssssss...", ".eeeee....."])


func _cat(w: float, h: float) -> void:
	var ear := ["s.....", "sls...", "slls..", "sllls.", "ssssss"]
	_art(Vector2(2, 2), ear)
	_art(Vector2(w - 8, 2), ear, true)
	var paw := ["s.s.s", ".....", ".sss.", "sssss"]
	_art(Vector2(3, h - 7), paw)
	for i in 16:   # swishing tail
		var lift := roundf(sin(_time * 2.5 + i * 0.3) * (i / 5.0))
		draw_rect(Rect2(w - 4 - i, h - 6 + lift, 1, 2), _light if i > 12 else _line)


func _wolf(w: float, h: float) -> void:
	_art(Vector2(w - 10, 3), ["..www.", ".ww...", "ww....", "ww....", ".ww...", "..www."])
	for p: Vector2 in [Vector2(5, 5), Vector2(11, 10), Vector2(4, 17)]:
		_sparkle(p, 1 if sin(_time * 2.0 + p.y) > 0.4 else 0)
	var pine := ["...s...", "..sss..", "...s...", "..sss..", ".sssss.", "..sss..", "sssssss", "...e..."]
	_art(Vector2(2, h - 10), pine)
	_art(Vector2(w - 9, h - 10), pine)


func _aquarium(w: float, h: float) -> void:
	draw_rect(Rect2(2, h - 4, w - 4, 2), Color("d9b877"))   # sand
	for x in range(4, int(w) - 4, 5):
		_px(Vector2(x, h - 5), Color("d9b877"))
	for stem: Vector2 in [Vector2(4, 18), Vector2(8, 11), Vector2(w - 6, 15), Vector2(w - 10, 9)]:
		for i in int(stem.y):   # seaweed sways more toward the tip
			var sway := roundf(sin(_time * 2.0 + i * 0.4 + stem.x) * i / 8.0)
			draw_rect(Rect2(stem.x + sway, h - 5 - i, 2, 1), Color("4fbf6a"))
	for i in 6:
		var y := h - 6.0 - fposmod(_time * 10.0 + i * h / 6.0, h - 8.0)
		var x := 3.0 if i % 2 == 0 else w - 6.0
		_outline(Rect2(x, floorf(y), 3, 3), _light)
	var span: float = w - 13.0
	var t: float = fposmod(_time * 10.0, span * 2.0)
	var going_back: bool = t > span
	var fish_x: float = 2.0 + (span * 2.0 - t if going_back else t)
	_fish(Vector2(floorf(fish_x), 3), going_back)


# A goldfish that keeps its own colors on any frame.
func _fish(pos: Vector2, flip: bool) -> void:
	var rows := ["t...ooo..", "tt.ooooo.", "tttooooko", "tt.ooooo.", "t...ooo.."]
	var colors := {"t": Color("e8662a"), "o": Color("ff9a3c"), "k": Color("15151c")}
	for y in rows.size():
		for x in rows[y].length():
			if colors.has(rows[y][x]):
				_px(pos + Vector2(8 - x if flip else x, y), colors[rows[y][x]])


func _diamond(w: float, h: float) -> void:
	var gem := ["..eeeee..", ".ewwllle.", "ewllllsse", ".elllsse.", "..elsse..", "...ese...", "....e...."]
	_art(Vector2(floorf(w / 2) - 4, 1), gem)
	var small := ["..e..", ".ewe.", "ewlse", ".ese.", "..e.."]
	for c: Vector2 in [Vector2(1, 1), Vector2(w - 6, 1), Vector2(1, h - 6), Vector2(w - 6, h - 6)]:
		_art(c, small)
	var spots := [Vector2(9, 8), Vector2(w - 10, h - 12), Vector2(6, h - 18), Vector2(w - 7, 14)]
	var lit: int = int(_time * 2.0) % spots.size()
	_sparkle(spots[lit], 2)   # one glint at a time


func _nightmare(w: float, h: float) -> void:
	for x: float in [2.0, w - 3.0]:
		var side := 1.0 if x < w / 2.0 else -1.0
		for y in range(2, int(h) - 2):   # creeping thorn vines
			var bend := roundf(sin(y * 0.35 + _time * 1.5))
			_px(Vector2(x + bend, y), _line)
			if y % 7 == 3:
				_px(Vector2(x + bend + side, y), _light)
				_px(Vector2(x + bend + side * 2.0, y - 1), _light)
	for i in 6:   # slow drips from the top
		var length := 2.0 + floorf(3.0 * (0.5 + 0.5 * sin(_time + i * 1.9)))
		draw_rect(Rect2(8.0 + i * floorf((w - 18.0) / 5.0), 2, 2, length), _line)
	if fposmod(_time, 4.5) > 0.25:   # two eyes that blink
		for eye_x: float in [6.0, w - 14.0]:
			_art(Vector2(eye_x, h - 7), ["ll....ll", "lw....wl"])
#endregion


#region Drawing helpers
func _glints(r: Rect2, speed: float) -> void:
	if speed <= 0.0:
		return
	var length: float = 2.0 * (r.size.x + r.size.y) - 4.0
	for glint in 2:
		var head: float = _time * speed + glint * length * 0.5
		for i in 7:
			var c := _spark
			c.a = 1.0 - i / 7.0
			_px(_along(r, fposmod(head - i, length)), c)


# Pixel art from strings: e = edge, s = line, l = light, w = spark, . = empty
func _art(pos: Vector2, rows: Array, flip: bool = false) -> void:
	var colors := {"e": _edge, "s": _line, "l": _light, "w": _spark}
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if colors.has(row[x]):
				var px: int = row.length() - 1 - x if flip else x
				_px(pos + Vector2(px, y), colors[row[x]])


func _sparkle(center: Vector2, arm: int) -> void:
	draw_rect(Rect2(center - Vector2(arm, 0), Vector2(arm * 2 + 1, 1)), _light)
	draw_rect(Rect2(center - Vector2(0, arm), Vector2(1, arm * 2 + 1)), _light)
	_px(center, _spark)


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
#endregion
