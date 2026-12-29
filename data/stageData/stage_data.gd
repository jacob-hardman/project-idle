class_name StageData
extends Resource

@export var chapter: int = 1
@export var stage: int = 1

# Legacy random spawning. Used when spawn_groups is empty.
@export var enemy_pool: Array[EnemyData] = []

# Ordered enemy groups.
@export var spawn_groups: Array[EnemySpawnGroup] = []
@export var encounters: Array[EncounterData] = []

@export var enemy_count: int = 10
@export var spawn_interval: Vector2 = Vector2(1.0, 3.0)
@export var max_alive: int = 6
@export var first_spawn_delay: float = 1.0

@export var stat_mult_health: float = 1.0
@export var stat_mult_attack: float = 1.0
@export var stat_mult_defense: float = 1.0
@export var backdrop: BackdropData

@export_group("Rewards")
@export var gold_mult: float = 1.0
@export var clear_bonus_gold: float = 0.0
@export var gear_drop_mult: float = 1.0
@export var gear_tier: int = 1
@export var xp_mult: float = 1.0

@export_group("Chests")
@export var chest_id: StringName = &"chest_wooden"
@export_range(0.0, 1.0) var chest_chance: float = 1.0
