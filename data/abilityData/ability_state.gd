class_name AbilityState
extends RefCounted

var data: AbilityData
var charge: float = 0.0
var params: Dictionary = {}


func rebuild(level: int, unlocked: Array) -> void:
	params = data.base_params()
	data.apply_level(params, level)
	for aug in data.augments:
		if aug.id in unlocked and level >= aug.required_level:
			aug.apply(params)
	charge = minf(charge, needed()) # keep progress, but never above a lowered requirement


func needed() -> float:
	return maxf(1.0, params.get("attacks_to_charge", 8.0))


func ratio() -> float:
	return clampf(charge / needed(), 0.0, 1.0)
