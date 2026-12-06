class_name EnemyData
extends CombatantData

@export var id: StringName
@export var display_name: String
@export var sprite_frames: SpriteFrames   # idle / run / attack / death
@export var faces_right: bool = false     # true if the art faces right (gets flipped)

@export var attack_range: float = 60.0
@export var attack_cooldown: float = 1.5
@export var move_speed: float = 20.0
@export var is_ranged: bool = false
@export var stop_distance: float = 18.0
@export var body_radius: float = 10.0
@export var hit_frame: int = 2
@export var queue_gap: float = 10.0

@export_group("Rewards")
@export var reward: float = 5.0
@export var xp_value: float = 10.0
@export_range(0.0, 1.0) var gear_drop_chance: float = 0.05   # used when you build gear drops
