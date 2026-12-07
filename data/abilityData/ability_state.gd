class_name AbilityState
extends RefCounted

var data: AbilityData
var charge: float = 0.0
var params: Dictionary = {}
var rank: int = 1


func rebuild(p_rank: int, unlocked: Array) -> void:
	rank = p_rank
	params = data.base_params()
	if rank > 0:
		data.apply_level(params, rank)
		for aug in data.augments:
			if aug.id in unlocked and rank >= aug.required_level:
				aug.apply(params)
	charge = minf(charge, needed())


func needed() -> float:
	if data.charge_mode == AbilityData.ChargeMode.TIME:
		return maxf(0.1, params.get("cooldown", data.cooldown))
	return maxf(1.0, params.get("attacks_to_charge", 8.0))


func ratio() -> float:
	return clampf(charge / needed(), 0.0, 1.0)
