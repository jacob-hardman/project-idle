class_name StatusBar
extends Node2D

const PIP := 3.0
const GAP := 1.0
const BACK := Color(0.1, 0.1, 0.1, 0.85)

var colors: Array[Color] = []


func set_colors(c: Array[Color]) -> void:
	colors = c
	visible = not c.is_empty()
	queue_redraw()


func _draw() -> void:
	var n: int = colors.size()
	if n == 0:
		return
	var total: float = n * PIP + (n - 1) * GAP
	var x0: float = floorf(-total / 2.0)
	for i in n:
		var x: float = x0 + i * (PIP + GAP)
		draw_rect(Rect2(x - 1.0, -1.0, PIP + 2.0, PIP + 2.0), BACK)
		draw_rect(Rect2(x, 0.0, PIP, PIP), colors[i])
