class_name HealingHammer
extends AbilityData


func base_params() -> Dictionary:
	var p := super.base_params()
	p.merge({
		"damage_mult": 1.0,
		"heal_ratio": 0.15,
		"judgment_mult": 1.5,
		"judgment_heal_mult": 2.0,
		"judgment_party": 0.0,
		"judgment_splash": 0.0,
	}, true)
	return p


func apply_level(params: Dictionary, rank: int) -> void:
	var steps := rank - 1
	params["damage_mult"] += 0.10 * steps
	params["heal_ratio"] += 0.03 * steps


func modify_damage(caster: Combatant, dmg: float, p: Dictionary) -> float:
	return dmg * p["damage_mult"] * (1.0 + _stat(caster, StatBlock.Stat.INTELLIGENCE) * 0.01)


func _is_judgment(state: AbilityState) -> bool:
	# on_basic_hit runs before on_attack_landed, so charge is still pre-increment here
	return state.charge >= state.needed() - 1.0


func on_basic_hit(caster: Combatant, victim: Combatant, dmg: float, state: AbilityState) -> void:
	var p := state.params
	var judgment := _is_judgment(state)
	var heal_amt: float = dmg * p["heal_ratio"]
	
	if judgment:
		heal_amt *= p["judgment_heal_mult"]
		var bonus: float = dmg * (p["judgment_mult"] - 1.0)
		if is_instance_valid(victim) and not victim.is_dead:
			victim.take_damage(bonus, caster, false, false)
		if p["judgment_splash"] > 0.5:
			_splash(caster, victim, dmg * p["judgment_mult"] * 0.4)
	
	if judgment and p["judgment_party"] > 0.5:
		for a in caster.get_tree().get_nodes_in_group(caster.ally_group):
			if not a.is_dead:
				a.heal(heal_amt * 0.5)   # halved so it isn't strictly better
	else:
		var target : Combatant = caster.lowest_hp_ally()
		if target:
			target.heal(heal_amt)


func _splash(caster: Combatant, victim: Combatant, amount: float) -> void:
	for e in caster.get_tree().get_nodes_in_group(caster.enemy_group):
		if e == victim or e.is_dead or not e.is_on_screen():
			continue
		if absf(e.global_position.x - victim.global_position.x) <= 28.0:
			e.take_damage(amount, caster, false, false)


func on_attack_landed(_caster: Combatant, state: AbilityState) -> void:
	state.charge += 1.0
	if state.charge >= state.needed():
		state.charge = 0.0


func describe(params: Dictionary) -> String:
	return "Strikes for %d%% damage and heals the most wounded ally for %d%% of the damage dealt. Every %d hits is a Judgment: %d%% damage and %dx healing." \
			% [
				roundi(params["damage_mult"] * 100.0),
				roundi(params["heal_ratio"] * 100.0),
				int(params["attacks_to_charge"]),
				roundi(params["damage_mult"] * params["judgment_mult"] * 100.0),
				roundi(params["judgment_heal_mult"]),
			]
