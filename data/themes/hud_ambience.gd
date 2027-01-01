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

# o = orange, w = white, k = dark
const FOX_FACE := [
	"o.......o",
	"oo.....oo",
	"ooooooooo",
	"ooooooooo",
	"okoooooko",
	"wwoooooww",
	".wwwkwww.",
	"...www...",
]
const FOX_COLORS := {"o": Color("f08a32"), "w": Color("fff1dc"), "k": Color("2a1608")}
# g = grey, p = pink, y = yellow eyes, k = dark, w = white
const CAT_FACE := [
	"g.......g",
	"gpg...gpg",
	"ggggggggg",
	"gygggggyg",
	"gggwpwggg",
	".ggwwwgg.",
	"..ggggg..",
]
const WOLF_FACE := [
	"g.......g",
	"gg.....gg",
	"gggg.gggg",
	"ggggggggg",
	"gyygggyyg",
	"wwwgggwww",
	".wwwkwww.",
	"...www...",
]
const PET_COLORS := {"g": Color("9a9fb0"), "p": Color("ff9db5"), "y": Color("ffd84a"),
		"k": Color("15151c"), "w": Color("e8e8f0")}
const YARN := [Rect2(1, 0, 3, 1), Rect2(0, 1, 5, 3), Rect2(1, 4, 3, 1), Rect2(5, 4, 3, 1)]
# t = tail and fins, o = body, w = stripe, k = eye
const FISH := [
	"t...ooo..",
	"tt.oowoo.",
	"tttoowoko",
	"tt.oowoo.",
	"t...ooo..",
]
const FISH_PALETTES := [
	{"t": Color("e8662a"), "o": Color("ff9a3c"), "w": Color("fff1dc"), "k": Color("15151c")},
	{"t": Color("d9a520"), "o": Color("ffd84a"), "w": Color("fff6c0"), "k": Color("15151c")},
	{"t": Color("3a6fd0"), "o": Color("5aa0ff"), "w": Color("e2f4ff"), "k": Color("15151c")},
]
const GEM := [Rect2(1, 0, 3, 1), Rect2(0, 1, 5, 1), Rect2(1, 2, 3, 1), Rect2(2, 3, 1, 1)]
const PAW := [Rect2(0, 1, 1, 1), Rect2(2, 0, 1, 1), Rect2(4, 1, 1, 1), Rect2(1, 2, 3, 2)]
const FLASH_TIME := 0.25

var _next_flash: float = 8.0
var _flash_left: float = 0.0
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
	_flash_left = maxf(0.0, _flash_left - _accum)
	if _data.particle_shape == HudThemeData.Shape.STORM:
		_next_flash -= _accum
		if _next_flash <= 0.0:
			_next_flash = randf_range(7.0, 14.0)   # rare on purpose
			_flash_left = FLASH_TIME
	_accum = 0.0
	queue_redraw()


func _draw() -> void:
	if _data == null or _data.particle_shape == HudThemeData.Shape.NONE:
		return
	var shape := _data.particle_shape
	if shape == HudThemeData.Shape.SUNRAYS:
		_draw_rays()
	if shape == HudThemeData.Shape.WOLF:
		_draw_moon()
	if _flash_left > 0.0:   # soft, single fade: no strobing
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.8, 0.85, 1.0, 0.18 * _flash_left / FLASH_TIME))
	
	var falling_rain: bool = shape == HudThemeData.Shape.RAIN or shape == HudThemeData.Shape.STORM
	for i in _points.size():
		var sway: float = 0.0 if falling_rain else sin(_time + i) * 3.0
		var pos := (_points[i] * size + Vector2(sway, 0.0)).floor()
		var c := _data.particle_color
		c.a *= 0.55 + 0.45 * sin(_time * 2.0 + i * 1.7)   # twinkle
		if falling_rain:
			draw_rect(Rect2(pos, Vector2(1, 4)), c)
		elif shape == HudThemeData.Shape.FOX:
			if i % 4 == 0:
				_draw_fox(pos)
			else:
				for r: Rect2 in PAW:
					draw_rect(Rect2(pos + r.position, r.size), c)
		elif shape == HudThemeData.Shape.CAT:
			if i % 4 == 0:
				_draw_face(pos, CAT_FACE)
			else:
				for r: Rect2 in YARN:
					draw_rect(Rect2(pos + r.position, r.size), c)
		elif shape == HudThemeData.Shape.WOLF:
			if i % 8 == 0:
				_draw_face(pos, WOLF_FACE)
			else:
				draw_rect(Rect2(pos, Vector2.ONE), c)   # stars
		elif shape == HudThemeData.Shape.FISH:
			if i % 4 == 0:
				_draw_fish(pos, FISH_PALETTES[int(i / 4.0) % FISH_PALETTES.size()])
			else:   # bubbles rise instead of swimming sideways
				var rise := fposmod(_points[i].y * size.y - _time * (9.0 + i % 4 * 3.0), size.y)
				var x := floorf(fposmod(i * 37.0, size.x) + sin(_time * 2.0 + i) * 2.0)
				_draw_bubble(Vector2(x, floorf(rise)), c)
		elif shape == HudThemeData.Shape.DIAMOND:
			if i % 3 == 0:
				for r: Rect2 in GEM:
					draw_rect(Rect2(pos + r.position, r.size), c)
				draw_rect(Rect2(pos + Vector2(1, 1), Vector2.ONE), Color.WHITE)
			elif sin(_time * 3.0 + i * 2.1) > 0.5:   # glitter that winks in and out
				draw_rect(Rect2(pos + Vector2(-1, 0), Vector2(3, 1)), c)
				draw_rect(Rect2(pos + Vector2(0, -1), Vector2(1, 3)), c)
		elif shape == HudThemeData.Shape.NIGHTMARE:
			if i % 4 != 0:
				draw_rect(Rect2(pos, Vector2(2, 2)), Color(0, 0, 0, 0.6))   # soot
			elif fposmod(_time + i * 0.9, 5.0) > 0.3:   # eyes, with a blink
				draw_rect(Rect2(pos, Vector2(2, 1)), c)
				draw_rect(Rect2(pos + Vector2(5, 0), Vector2(2, 1)), c)
		elif PATTERNS.has(shape):
			for r: Rect2 in PATTERNS[shape]:
				draw_rect(Rect2(pos + r.position, r.size), c)
		else:
			var s := 1.0 + (i % 2)
			draw_rect(Rect2(pos, Vector2(s, s)), c)


func _draw_fox(pos: Vector2) -> void:
	for y in FOX_FACE.size():
		for x in FOX_FACE[y].length():
			var key: String = FOX_FACE[y][x]
			if FOX_COLORS.has(key):
				draw_rect(Rect2(pos + Vector2(x, y), Vector2.ONE), FOX_COLORS[key])


func _draw_face(pos: Vector2, rows: Array) -> void:
	for y in rows.size():
		for x in rows[y].length():
			var key: String = rows[y][x]
			if PET_COLORS.has(key):
				draw_rect(Rect2(pos + Vector2(x, y), Vector2.ONE), PET_COLORS[key])


func _draw_fish(pos: Vector2, colors: Dictionary) -> void:
	for y in FISH.size():
		for x in FISH[y].length():
			var key: String = FISH[y][x]
			if colors.has(key):
				draw_rect(Rect2(pos + Vector2(x, y), Vector2.ONE), colors[key])


func _draw_bubble(pos: Vector2, c: Color) -> void:
	for r: Rect2 in [Rect2(1, 0, 1, 1), Rect2(0, 1, 1, 1), Rect2(2, 1, 1, 1), Rect2(1, 2, 1, 1)]:
		draw_rect(Rect2(pos + r.position, r.size), c)


# Faint full moon near the top right, drawn as pixel rows.
func _draw_moon() -> void:
	var center := Vector2(size.x - 24.0, 40.0).floor()
	for y in range(-9, 10):
		var half := floorf(sqrt(90.0 - y * y))
		draw_rect(Rect2(center + Vector2(-half, y), Vector2(half * 2.0, 1.0)),
				Color(0.85, 0.9, 1.0, 0.16))


# Three faint beams fanning down from the top right corner.
func _draw_rays() -> void:
	var origin := Vector2(size.x, 0.0)
	for i in 3:
		var x := size.x * (0.1 + 0.25 * i) + sin(_time * 0.5 + i) * 6.0
		var c := _data.particle_color
		c.a = 0.10
		draw_colored_polygon(PackedVector2Array([
			origin, Vector2(x + 24.0, size.y), Vector2(x, size.y)]), c)
