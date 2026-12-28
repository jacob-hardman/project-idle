extends Node2D

var _source: Combatant
var _victim: Combatant
var _damage := 0.0
var _crit := false
var _start: Vector2
var _end: Vector2
var _time := 0.0
var _duration := 0.5


func launch(source: Combatant, victim: Combatant, damage: float, crit: bool, speed: float) -> void:
	_source = source
	_victim = victim
	_damage = damage
	_crit = crit
	_start = global_position
	_end = victim.global_position + Vector2(0, -12)
	_duration = maxf(0.2, _start.distance_to(_end) / speed)


func _process(delta: float) -> void:
	_time += delta
	var t := minf(_time / _duration, 1.0)
	global_position = _start.lerp(_end, t) + Vector2(0, -sin(t * PI) * 28.0)
	rotation -= delta * 10.0
	if t < 1.0:
		return
	if is_instance_valid(_victim) and not _victim.is_dead:
		var src: Combatant = _source if is_instance_valid(_source) else null
		_victim.take_damage(_damage, src, _crit)
	queue_free()
