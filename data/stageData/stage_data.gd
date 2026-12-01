class_name StageData
extends Resource

@export var chapter: int = 1
@export var stage: int = 1
@export var enemy_pool: Array[EnemyData] = []
@export var enemy_count: int = 6                       # total spawned this stage
@export var spawn_interval: Vector2 = Vector2(2.0, 4.0)  # min/max seconds between spawns
@export var max_alive: int = 4                         # cap on simultaneous enemies
@export var first_spawn_delay: float = 1.0
@export var stat_mult: float = 1.0                     # scales enemy health and attack
