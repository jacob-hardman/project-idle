class_name AbilityState
extends RefCounted

var data: AbilityData
var charge: float = 0.0
var params: Dictionary = {}
var rank: int = 0
var unlocked: bool = false


func rebuild(p_rank: int, p_unlocked: bool, unlocked_augments: Array) -> void:
	rank = p_rank
	unlocked = p_unlocked
	
	params = data.base_params()
	
	# Rank 0 is the functional base ability.
	if rank > 0:
		data.apply_level(params, rank)
	
	# Augments are still governed by their required rank.
	if unlocked:
		for aug in data.augments:
			if aug.id in unlocked_augments and rank >= aug.required_level:
				aug.apply(params)
	
	# Don't retain charge while the ability is locked.
	if not unlocked:
		charge = 0.0
	else:
		charge = minf(charge, needed())


func needed() -> float:
	if data.charge_mode == AbilityData.ChargeMode.TIME:
		return maxf(0.1, params.get("cooldown", data.cooldown))
	return maxf(1.0, params.get("attacks_to_charge", 8.0))


func ratio() -> float:
	return clampf(charge / needed(), 0.0, 1.0)
