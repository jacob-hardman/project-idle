class_name Enemy
extends Combatant

signal died(enemy: Enemy)

@export var data: EnemyData

const REACH_MARGIN := 4.0

var reward: float
var engaged: bool = false
var stat_mult_health: float = 1.0
var stat_mult_attack: float = 1.0
var stat_mult_defense: float = 1.0
var gold_mult: float = 1.0
var xp_mult: float = 1.0


func _ready() -> void:
	if data == null:
		push_error("Enemy '%s' has no EnemyData" % get_path())
		queue_free()
		return
	
	facing = -1
	ally_group = &"enemies"
	enemy_group = &"heroes"
	
	sprite.sprite_frames = data.sprite_frames
	if sprite.sprite_frames.has_animation(&"attack"):
		sprite.sprite_frames.set_animation_loop(&"attack", false)
	
	_setup_combat_signals()
	_setup_health_bar(Color("e5413a"))
	_setup_flash()
	
	body_radius = data.body_radius
	hit_frame = data.hit_frame
	sprite.flip_h = data.faces_right
	
	stats = data.build_stats()
	stats.add_modifier(&"stage", StatBlock.Stat.HEALTH, 0.0, stat_mult_health - 1.0)
	stats.add_modifier(&"stage", StatBlock.Stat.ATTACK, 0.0, stat_mult_attack - 1.0)
	stats.add_modifier(&"stage", StatBlock.Stat.DEFENSE, 0.0, stat_mult_defense - 1.0)
	base_attack_cooldown = data.attack_cooldown
	refresh_stats()
	health = max_health
	
	queue_gap = data.queue_gap
	attack_range = data.attack_range
	move_speed = data.move_speed
	stop_distance = data.stop_distance
	is_ranged = data.is_ranged
	projectile_scene = data.projectile_scene
	projectile_speed = data.projectile_speed
	random_target = data.random_target
	muzzle_offset = data.muzzle_offset
	reward = data.reward
	add_to_group("enemies")
	sprite.play(&"idle")


func _process(delta: float) -> void:
	if is_dead or not engaged:
		return
	_cooldown = maxf(0.0, _cooldown - delta)
	
	target = _find_target()
	target_in_range = target != null and _distance_to(target) <= attack_range and _can_attack_from_here()
	
	if target != null:
		_fight(delta)
	else:
		_play(&"idle")


func _can_attack_from_here() -> bool:
	if not is_ranged:
		return true
	if not is_on_screen():
		return false
	var reach: float = _melee_reach_x()
	return reach == INF or global_position.x <= reach - REACH_MARGIN


# Closest reach limit among the melee heroes that can attack. INF if none.
func _melee_reach_x() -> float:
	var reach: float = INF
	for n in get_tree().get_nodes_in_group(enemy_group):
		var hero := n as Hero
		if hero == null or hero.is_dead or hero.is_ranged:
			continue
		if hero.melee_rank() < Hero.MAX_MELEE_ATTACKERS:
			reach = minf(reach, hero.max_reach_x())
	return reach


func _on_damaged(_source: Combatant) -> void:
	engaged = true


func _die() -> void:
	is_dead = true
	remove_from_group("enemies")
	
	GameState.award_gold(data.reward * gold_mult, global_position)
	GameState.award_xp(data.xp_value * xp_mult)
	
	died.emit(self)
	
	var duration: float = 0.6  # fallback if there's no death animation
	var frames: SpriteFrames = sprite.sprite_frames
	
	if frames.has_animation("death"):
		frames.set_animation_loop("death", false)  # hold the last frame
		sprite.play("death")
		var speed: float = frames.get_animation_speed("death")
		if speed > 0.0:
			duration = maxf(duration, float(frames.get_frame_count("death")) / speed)
	else:
		push_warning("Enemy '%s' has no 'death' animation" % data.id)
	
	var tween: Tween = create_tween()
	tween.tween_interval(duration * 0.5)  # let the death animation play first
	tween.tween_property(sprite, "modulate:a", 0.0, duration * 0.5)
	tween.tween_callback(queue_free)
