class_name AbilityBar
extends Node2D

const BAR_HEIGHT := 2.0
const GAP := 2.0 # space between segments
const BACK_COLOR := Color(0.1, 0.1, 0.1, 0.85)

var total_width: float = 20.0 # set to match the health bar
var states: Array[AbilityState] = []


func setup(p_states: Array[AbilityState]) -> void:
	states = p_states
	queue_redraw()


func refresh() -> void:
	queue_redraw()


func _draw() -> void:
	var n: int = states.size()
	if n == 0:
		return
	
	# Whole-pixel segment widths keep the bars crisp
	var seg_w: float = floorf((total_width - GAP * (n - 1)) / n)
	var total: float = seg_w * n + GAP * (n - 1)
	var x0: float = -total / 2.0
	
	for i in n:
		var s: AbilityState = states[i]
		var x: float = x0 + i * (seg_w + GAP)
		var r: float = s.ratio()
		
		# 1px border + background, same style as the health bar
		draw_rect(Rect2(x - 1.0, -1.0, seg_w + 2.0, BAR_HEIGHT + 2.0), BACK_COLOR)
		
		var fill_w: float = floorf(seg_w * r)
		if r > 0.0:
			fill_w = maxf(fill_w, 1.0)
		draw_rect(Rect2(x, 0.0, fill_w, BAR_HEIGHT), s.data.color)
