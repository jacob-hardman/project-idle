class_name EnemyData
extends Resource

@export var id: StringName
@export var display_name: String
@export var sprite_frames: SpriteFrames   # idle / run / attack / death
@export var faces_right: bool = false     # true if the art faces right (gets flipped)
@export var max_health: float = 20.0
@export var attack_damage: float = 2.0
@export var attack_range: float = 24.0
@export var attack_cooldown: float = 1.5
@export var move_speed: float = 20.0
@export var reward: float = 5.0
