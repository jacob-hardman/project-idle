# hero_data.gd
class_name HeroData
extends Resource

@export var id: StringName
@export var display_name: String
@export var sprite_frames: SpriteFrames
@export var max_health: float = 30.0
@export var attack_damage: float = 5.0
@export var attack_range: float = 30.0
@export var attack_cooldown: float = 1.0
