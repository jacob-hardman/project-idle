class_name ChestData
extends Resource

@export var id: StringName
@export var display_name: String = "Wooden Chest"
@export var icon: Texture2D
@export var sort_order: int = 0

@export_group("Rewards")
@export var gear_count: int = 1
@export var gold_base: float = 20.0
@export_range(0.0, 1.0) var key_chance: float = 0.05

@export_group("Visuals")
@export var glow_color: Color = Color("ffe9a8")

# [first stage index, [common, uncommon]]
const RARITY_TABLE := [
	[1, [100, 0]], [4, [90, 10]], [8, [80, 20]],
	[11, [70, 30]], [14, [55, 45]], [18, [40, 60]],
]


func roll_rarity(stage_index: int) -> GearItem.Rarity:
	var weights: Array = RARITY_TABLE[0][1]
	for row in RARITY_TABLE:
		if stage_index >= row[0]:
			weights = row[1]
	return GearItem.Rarity.UNCOMMON if randf() * 100.0 < weights[1] else GearItem.Rarity.COMMON
