class_name HeroData
extends CombatantData

enum Unlock { STARTER, GOLD, DLC, REWARD }

@export var id: StringName
@export var display_name: String
@export var sprite_frames: SpriteFrames
@export var portrait: Texture2D
@export var primary_stat: StatBlock.Stat = StatBlock.Stat.STRENGTH
@export var abilities: Array[AbilityData] = []
@export var attack_range: float = 40.0
@export var attack_cooldown: float = 1.0
@export var is_ranged: bool = false
@export var stop_distance: float = 18.0
@export var move_speed: float = 60.0
@export var body_radius: float = 10.0
@export var hit_frame: int = 2
@export var skill_hit_frame: int = 3
@export var ult_hit_frame: int = 3
@export var leash: float = 80.0   # max px a hero will advance from their formation slot
@export var basic_attack: AbilityData
@export var can_focus: bool = false

@export_group("Unlock")
@export var unlock: Unlock = Unlock.GOLD
@export var cost: float = 100.0          # used when unlock is GOLD
@export var dlc_id: StringName           # used when unlock is DLC (Steam DLC id later)
@export var sort_order: int = 0          # position in the roster grid
@export_multiline var bio: String

@export_group("Growth Per Level")
@export var health_per_level: float = 1.0
@export var defense_per_level: float = 0.1
@export var primary_per_level: float = 1.0   # applied to this hero's primary stat

@export_group("Starter Profile")
@export var role_name: String = ""
@export_range(1, 4) var suggested_party_position: int = 1
