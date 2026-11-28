class_name Enemy
extends Node2D

signal died(enemy: Enemy)

@export var data: EnemyData

var max_health: float
var attack_damage: float
var attack_range: float
var attack_cooldown: float
var move_speed: float
var reward: float

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

var health: float
var is_dead: bool = false
var engaged: bool = false
var target: Hero = null
var _cooldown: float = 0.0


func _ready() -> void:
	if data == null:
		push_error("Enemy '%s' has no EnemyData" % get_path())
		queue_free()
		return
	sprite.sprite_frames = data.sprite_frames
	sprite.flip_h = data.faces_right
	max_health = data.max_health
	attack_damage = data.attack_damage
	attack_range = data.attack_range
	attack_cooldown = data.attack_cooldown
	move_speed = data.move_speed
	reward = data.reward
	health = max_health
	add_to_group("enemies")
	sprite.play("idle")


func _process(delta: float) -> void:
	if is_dead or not engaged:
		return
	
	_cooldown = maxf(0.0, _cooldown - delta)
	
	if not is_instance_valid(target):
		target = _find_hero()
		if target == null:
			return
	
	var dist: float = absf(target.global_position.x - global_position.x)
	
	if dist > attack_range:
		position.x -= move_speed * delta
		
		if sprite.animation != "run":
			sprite.play("run")
	
	elif _cooldown <= 0.0:
		_cooldown = attack_cooldown
		sprite.play("attack")
		target.take_damage(attack_damage)


func take_damage(amount: float, source: Node2D) -> void:
	if is_dead:
		return
	
	health -= amount
	
	if not engaged:
		engaged = true
		target = source as Hero
	if health <= 0.0:
		_die()


func _find_hero() -> Hero:
	var front: Hero = null
	
	for node in get_tree().get_nodes_in_group("heroes"):
		var hero := node as Hero
		if hero != null and (front == null or hero.global_position.x > front.global_position.x):
				front = hero
	return front


func _die() -> void:
	is_dead = true
	remove_from_group("enemies")
	GameState.add_currency(reward)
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
