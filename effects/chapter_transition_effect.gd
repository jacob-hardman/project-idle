class_name ChapterTransitionEffect
extends Node2D
## Full cover -> map travel -> reveal. Add as a child of World; it frees itself.
## Swap the backdrop when `covered` fires.

signal covered
signal finished

const VIEW := Vector2(320.0, 144.0)   # the action strip
const STRIP_TOP := 144.0              # strip's top edge in World space
const TITLE_Y := 60.0                 # from the top of the strip
const PATH_Y := 100.0
const PATH_START_X := 56.0
const PATH_END_X := 264.0
const DASH := 5.0
const GAP := 4.0

const COLOR_BG := Color("1a1c2c")
const COLOR_DASH := Color("f4f4f4")
const COLOR_DIM := Color("5c6590")
const COLOR_GOLD := Color("f5a623")
const COLOR_TITLE := Color("fff2a0")

const COVER_TIME := 0.6
const CONTENT_FADE := 0.25
const TRAVEL_TIME := 1.6
const HOLD_TIME := 0.8
const REVEAL_TIME := 0.6

var _chapter: int = 2
var _progress: float = 0.0
var _map: Node2D
var _points := PackedVector2Array()


static func play(parent: Node, chapter: int) -> ChapterTransitionEffect:
	var fx := ChapterTransitionEffect.new()
	fx._chapter = chapter
	parent.add_child(fx)
	return fx


func _ready() -> void:
	position = Vector2(0.0, STRIP_TOP)
	z_index = 100
	_build_path()

	var cover := ColorRect.new()
	cover.size = VIEW
	cover.color = Color(COLOR_BG, 0.0)
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cover)

	var content := Node2D.new()
	content.modulate.a = 0.0
	add_child(content)

	_map = Node2D.new()
	_map.draw.connect(_draw_map)
	content.add_child(_map)

	_label(content, "CHAPTER %d" % _chapter, 24, COLOR_TITLE, VIEW.x * 0.5, TITLE_Y)
	_label(content, str(_chapter - 1), 8, COLOR_DIM, PATH_START_X, PATH_Y + 12.0)
	_label(content, str(_chapter), 8, COLOR_GOLD, PATH_END_X, PATH_Y + 12.0)

	var tw := create_tween()
	tw.tween_property(cover, "color:a", 1.0, COVER_TIME)
	tw.tween_callback(covered.emit)
	tw.tween_property(content, "modulate:a", 1.0, CONTENT_FADE)
	tw.tween_method(_set_progress, 0.0, 1.0, TRAVEL_TIME) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_interval(HOLD_TIME)
	tw.tween_property(content, "modulate:a", 0.0, CONTENT_FADE)
	tw.tween_property(cover, "color:a", 0.0, REVEAL_TIME)
	tw.tween_callback(finished.emit)
	tw.tween_callback(queue_free)


# A straight trail, sampled once per pixel.
func _build_path() -> void:
	var steps := int(PATH_END_X - PATH_START_X)
	for i in steps + 1:
		_points.append(Vector2(PATH_START_X + i, PATH_Y))


func _set_progress(value: float) -> void:
	_progress = value
	_map.queue_redraw()


func _draw_map() -> void:
	var last := int(_progress * (_points.size() - 1))
	var travelled := 0.0

	# Dashes appear behind the traveller.
	for i in range(1, last + 1):
		travelled += _points[i - 1].distance_to(_points[i])
		if fmod(travelled, DASH + GAP) < DASH:
			_map.draw_rect(Rect2(_points[i].floor() - Vector2.ONE, Vector2(2, 2)), COLOR_DASH)

	# Where we came from.
	_map.draw_rect(Rect2(_points[0] - Vector2(3, 3), Vector2(6, 6)), COLOR_DIM)

	var goal := _points[_points.size() - 1]
	if _progress < 1.0:
		# X marks the destination.
		for i in range(-4, 5, 2):
			_map.draw_rect(Rect2(goal + Vector2(i - 1, i - 1), Vector2(2, 2)), COLOR_GOLD)
			_map.draw_rect(Rect2(goal + Vector2(i - 1, -i - 1), Vector2(2, 2)), COLOR_GOLD)
		# The traveller.
		var head := _points[last].floor()
		_map.draw_rect(Rect2(head - Vector2(3, 3), Vector2(6, 6)), COLOR_GOLD)
		_map.draw_rect(Rect2(head - Vector2(1, 1), Vector2(2, 2)), Color.WHITE)
	else:
		# Arrived: plant a flag.
		_map.draw_rect(Rect2(goal + Vector2(-1, -14), Vector2(2, 16)), COLOR_DASH)
		_map.draw_rect(Rect2(goal + Vector2(1, -14), Vector2(10, 7)), COLOR_GOLD)


func _label(parent: Node, text: String, font_size: int, color: Color,
		center_x: float, center_y: float) -> void:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)

	var sz := l.get_minimum_size()
	l.size = sz
	l.position = (Vector2(center_x, center_y) - sz * 0.5).round()
