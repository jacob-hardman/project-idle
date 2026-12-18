class_name EnemySpawnGroup
extends Resource

@export var enemy_data: EnemyData
@export var wait_for_clear: bool = true
@export_range(1, 100) var count: int = 1
