class_name ChestData
extends Resource

@export var id: StringName
@export var display_name: String = "Wooden Chest"
@export var icon: Texture2D
@export var sort_order: int = 0

@export_group("Rewards")
@export var gear_count: int = 1
## Weights for COMMON, UNCOMMON, RARE, EPIC, LEGENDARY (same order as GearItem.Rarity)
@export var rarity_weights: PackedFloat32Array = PackedFloat32Array([60.0, 25.0, 10.0, 4.0, 1.0])
@export var gold_base: float = 20.0
@export_range(0.0, 1.0) var key_chance: float = 0.05


func roll_rarity() -> GearItem.Rarity:
	var total := 0.0
	for w in rarity_weights:
		total += w
	var r := randf() * total
	for i in rarity_weights.size():
		r -= rarity_weights[i]
		if r <= 0.0:
			return i as GearItem.Rarity
	return GearItem.Rarity.COMMON
