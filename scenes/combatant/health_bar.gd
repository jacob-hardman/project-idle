class_name HealthBar
extends Node2D

@export var bar_size: Vector2 = Vector2(20, 4)
@export var hide_when_full: bool = false

var fill_color: Color = Color("4cd964")
var back_color: Color = Color(0.1, 0.1, 0.1, 0.85)
var ratio: float = 1.0


func set_ratio(value: float) -> void:
	ratio = clampf(value, 0.0, 1.0)
	visible = not (hide_when_full and ratio >= 1.0)
	queue_redraw()


func _draw() -> void:
	var w: float = bar_size.x
	var h: float = bar_size.y
	# 1px dark border + background
	draw_rect(Rect2(-w / 2.0 - 1.0, -1.0, w + 2.0, h + 2.0), back_color)
	# fill, snapped to whole pixels so it stays crisp
	var fill_w: float = floorf(w * ratio)
	if ratio > 0.0:
		fill_w = maxf(fill_w, 1.0)
	draw_rect(Rect2(-w / 2.0, 0.0, fill_w, h), fill_color)
