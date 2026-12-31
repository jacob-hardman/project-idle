class_name GearSetData
extends Resource

@export var id: StringName
@export var display_name: String
@export var bonuses: Array[GearSetBonus] = []


# For each stat, only the highest tier reached counts (5 pieces replaces 3).
func active_bonuses(count: int) -> Array[GearSetBonus]:
	var best: Dictionary = {}   # stat -> GearSetBonus
	for b in bonuses:
		if b.pieces > count:
			continue
		if not best.has(b.stat) or b.pieces > best[b.stat].pieces:
			best[b.stat] = b
	var out: Array[GearSetBonus] = []
	out.assign(best.values())
	return out
