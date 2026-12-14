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
@export var backdrop: BackdropData

@export_group("Rewards")
@export var gold_mult: float = 1.0       # scales every enemy's gold in this stage
@export var clear_bonus_gold: float = 0.0   # flat bonus on stage clear (nice for bosses)
@export var gear_drop_mult: float = 1.0
@export var gear_tier: int = 1           # item level / tier for later gear drops
@export var xp_mult: float = 1.0

@export_group("Chests")
@export var chest_id: StringName = &"chest_wooden"   # &"" = no chest
@export_range(0.0, 1.0) var chest_chance: float = 1.0
