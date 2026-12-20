class_name Projectile
extends Node2D

var speed: float = 260.0
var damage: float = 0.0
var is_crit: bool = false
var facing: int = 1
var enemy_group: StringName = &"enemies"
var shooter: Combatant = null
var hit_callback: Callable

var locked_target: Combatant = null

var _done: bool = false


func _process(delta: float) -> void:
	if _done:
		return
	
	var prev_x: float = global_position.x
	var new_x: float = prev_x + facing * speed * delta
	var view_w: float = get_viewport_rect().size.x
	
	var victim: Combatant = _find_victim(prev_x, new_x, view_w)
	if victim != null:
		global_position.x = victim.global_position.x
		_hit(victim)
		return
	
	global_position.x = new_x
	if new_x < -32.0 or new_x > view_w + 32.0:
		queue_free()


# Swept check, so a fast arrow can never skip over a body between frames.
func _find_victim(prev_x: float, new_x: float, view_w: float) -> Combatant:
	if is_instance_valid(locked_target) and not locked_target.is_dead:
		var tx: float = locked_target.global_position.x
		var r: float = locked_target.body_radius
		var t_lo: float = minf(prev_x, new_x)
		var t_hi: float = maxf(prev_x, new_x)
		if tx < 0.0 or tx > view_w:
			return null
		if tx + r < t_lo or tx - r > t_hi:
			return null
		return locked_target
	
	var lo: float = minf(prev_x, new_x)
	var hi: float = maxf(prev_x, new_x)
	var best: Combatant = null
	var best_d: float = INF
	
	for node in get_tree().get_nodes_in_group(enemy_group):
		var c := node as Combatant
		if c == null or c.is_dead:
			continue
		var cx: float = c.global_position.x
		if cx < 0.0 or cx > view_w:
			continue   # same offscreen rule as targeting
		if cx + c.body_radius < lo or cx - c.body_radius > hi:
			continue
		var d: float = (cx - prev_x) * facing   # nearest along the flight direction wins
		if d < best_d:
			best_d = d
			best = c
	return best


func _hit(victim: Combatant) -> void:
	_done = true
	var src: Combatant = shooter if is_instance_valid(shooter) else null
	victim.take_damage(damage, src, is_crit)
	
	if hit_callback.is_valid():
		hit_callback.call(victim, damage)
	
	queue_free()
