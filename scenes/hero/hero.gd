class_name Hero
extends Node2D

enum State { RUN, ATTACK }

@export var data: HeroData

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

var attack_range: float
var attack_damage: float
var attack_cooldown: float
var max_health: float
var health: float

var state: State = State.RUN
var target: Enemy = null
var _cooldown: float = 0.0


func _ready() -> void:
	if data == null:
		push_error("Hero '%s' has no HeroData (path: %s)" % [name, get_path()])
		queue_free()
		return
	
	add_to_group("heroes")
	sprite.sprite_frames = data.sprite_frames
	attack_range = data.attack_range
	attack_damage = data.attack_damage
	attack_cooldown = data.attack_cooldown
	max_health = data.max_health
	health = max_health
	sprite.animation_finished.connect(_on_animation_finished)
	_set_state(State.RUN)


func _process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	
	match state:
		State.RUN:
			target = _find_target()
			if target != null:
				_set_state(State.ATTACK)
		State.ATTACK:
			if not is_instance_valid(target) or target.is_dead:
				target = null
				_set_state(State.RUN)
			elif _cooldown <= 0.0:
				_attack()


func _find_target() -> Enemy:
	var nearest: Enemy = null
	var nearest_dist: float = attack_range
	
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy == null or enemy.is_dead:
			continue
		
		var dist: float = enemy.global_position.x - global_position.x
		if dist >= 0.0 and dist <= nearest_dist:
			nearest = enemy
			nearest_dist = dist
	return nearest


func _attack() -> void:
	_cooldown = attack_cooldown
	sprite.play("attack")
	target.take_damage(attack_damage, self)


func _set_state(new_state: State) -> void:
	state = new_state
	match state:
		State.RUN:
			sprite.play("run")
		State.ATTACK:
			sprite.play("idle")


func _on_animation_finished() -> void:
	# After an attack swing, drop back to idle until the next cooldown.
	if state == State.ATTACK and sprite.animation == "attack":
		sprite.play("idle")


func take_damage(amount: float) -> void:
	health = maxf(0.0, health - amount)
