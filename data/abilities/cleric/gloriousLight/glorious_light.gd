class_name GloriousLight
extends AbilityData


func base_params() -> Dictionary:
	var p := super.base_params()
	p.merge({
		"targets": float(Targets.PARTY),
		"heal_percent": 4.0,   # heal per ally = caster INT * heal_percent
	}, true)
	return p


func apply_level(params: Dictionary, rank: int) -> void:
	params["heal_percent"] += 0.5 * (rank - 1)


# Support ult: has to work from behind the tank.
func requires_enemy_in_range() -> bool:
	return false


# Hold the charge until the party is actually hurt, so the ult isn't wasted at full HP.
func can_cast(caster: Combatant, _params: Dictionary) -> bool:
	for a in caster.resolve_targets(AbilityData.Targets.PARTY):
		if a.health / a.max_health < 0.8:
			return true
	return false


func cast(caster: Combatant, params: Dictionary) -> void:
	var amount: float = _stat(caster, StatBlock.Stat.INTELLIGENCE) * params["heal_percent"]
	for a in caster.resolve_targets(AbilityData.Targets.PARTY):
		a.heal(amount)


func describe(params: Dictionary) -> String:
	return "Bathes the party in light, healing every living ally for %d%% of the Cleric's INT. Waits until an ally is below 60%% HP." \
			% roundi(params["heal_percent"] * 100.0)
