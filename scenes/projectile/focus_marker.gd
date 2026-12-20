class_name FocusMarker
extends Node2D
## Small gold arrow over a focused enemy. It's a child of the enemy, so it frees with it.

const FILL := Color("red")
const OUTLINE := Color("1a1c2c")

func _init() -> void:
	z_index = 20

func _draw() -> void:
	draw_colored_polygon(PackedVector2Array([
		Vector2(-4, -4), Vector2(4, -4), Vector2(0, 1)]), OUTLINE)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-3, -3), Vector2(3, -3), Vector2(0, 0)]), FILL)
