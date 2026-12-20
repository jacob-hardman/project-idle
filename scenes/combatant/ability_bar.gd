class_name AbilityBar
extends Node2D

const BAR_W := 3.0              # width of each vertical gauge
const BAR_H := 5.0              # height of each gauge
const GAP := 3.0                # space between gauges (frames are 1 px each side)
const BOTTOM_OFFSET := -3.0     # gauge bottom edge, relative to the health bar's top (y = 0 here)
const BACK_COLOR := Color(0.1, 0.1, 0.1, 0.85)

var total_width: float = 20.0   # kept for API compatibility, set to match the health bar
var states: Array[AbilityState] = []


func setup(p_states: Array[AbilityState]) -> void:
	states = p_states
	queue_redraw()


func refresh() -> void:
	queue_redraw()


func _unlocked_states() -> Array[AbilityState]:
	var out: Array[AbilityState] = []
	for s in states:
		if s.unlocked:
			out.append(s)
	return out


func _draw() -> void:
	var list: Array[AbilityState] = _unlocked_states()
	var n: int = list.size()
	if n == 0:
		return
	
	# Gauges are centered as a group over the health bar
	var group_w: float = n * BAR_W + (n - 1) * GAP
	var x0: float = floorf(-group_w / 2.0)
	var bottom: float = BOTTOM_OFFSET
	var top: float = bottom - BAR_H
	
	for i in n:
		var s: AbilityState = list[i]  
		var x: float = x0 + i * (BAR_W + GAP)
		var r: float = clampf(s.ratio(), 0.0, 1.0)
		
		# 1 px border + background, same style as the health bar
		draw_rect(Rect2(x - 1.0, top - 1.0, BAR_W + 2.0, BAR_H + 2.0), BACK_COLOR)
		
		# Fill grows bottom to top in whole pixels
		var fill_h: float = floorf(BAR_H * r)
		if r > 0.0:
			fill_h = maxf(fill_h, 1.0)
		if fill_h > 0.0:
			var col: Color = s.data.color
			if r >= 1.0:
				col = col.lightened(0.3)   # full = ready
			draw_rect(Rect2(x, bottom - fill_h, BAR_W, fill_h), col)
