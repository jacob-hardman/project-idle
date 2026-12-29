class_name EncounterData
extends Resource

# Enemy -> count. Spawns in the order listed, so put the front line first.
@export var enemies: Dictionary[EnemyData, int] = {}
