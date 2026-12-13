class_name ElementalConvergence
extends AbilityData

const INT_SCALE := 0.015


func base_params() -> Dictionary:
	var p := super.base_params()
	p["targets"] = float(Targets.ALL_ENEMIES)
	p["damage_mult"] = 2.5
	p["int_scale"] = INT_SCALE
	p["effect_duration"] = 6.0
	
	# Same keys/defaults Prismatic Bolt's apply_element() reads
	p["crit_vuln"] = 0.03
	p["defense_reduction"] = 0.04
	p["burn_percent"] = 0.03
	p["slow"] = 0.03
	p["move_slow"] = 0.04
	p["max_stacks"] = 10.0
	p["stacks_applied"] = 3.0      # each cast adds 3 stacks of every element
	p["refresh_duration"] = 1.0 
	
	return p


func apply_level(p: Dictionary, rank: int) -> void:
	var r: float = float(rank - 1)
	p["damage_mult"] += 0.25 * r
	p["effect_duration"] += 0.5 * r


func cast(caster: Combatant, p: Dictionary) -> void:
	var targets: Array = caster.resolve_targets(int(p["targets"]))
	var i: float = caster.stats.get_stat(StatBlock.Stat.INTELLIGENCE)
	var base_dmg: float = caster.attack_damage * p["damage_mult"] * (1.0 + i * p["int_scale"])
	
	for t in targets:
		var e := t as Combatant
		if e == null or e.is_dead:
			continue   # may have died earlier in this loop
		
		# Debuffs first so Earth's defense cut applies to this hit (same order as Shield Breaker)
		for el in [PrismaticBoltAbility.Element.LIGHTNING, PrismaticBoltAbility.Element.EARTH,
				PrismaticBoltAbility.Element.FIRE, PrismaticBoltAbility.Element.ICE]:
			PrismaticBoltAbility.apply_element(caster, e, el, p)
		
		var crit: bool = caster.roll_crit(e)
		var dmg: float = base_dmg * (caster.crit_damage if crit else 1.0)
		e.take_damage(dmg, caster, crit)


func describe(p: Dictionary) -> String:
	return "DMG x%.2f (+INT)\nHits ALL enemies on screen\nApplies Lightning, Earth, Fire, Ice\nDebuffs last %.1fs" % [
		p["damage_mult"], p["effect_duration"]]
