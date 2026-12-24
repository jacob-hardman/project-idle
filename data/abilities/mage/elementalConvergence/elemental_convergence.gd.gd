class_name ElementalConvergence
extends AbilityData

const INT_SCALE := 0.015

@export var beam_offset: Vector2 = Vector2(20.0, -32.0)   # staff tip, relative to the mage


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
	
	# Capstone flags (only augments turn them on)
	p["earth_sky"] = 0.0
	p["fire_ice"] = 0.0
	p["focus_mult"] = 2.0          # stacks multiplier for the boosted pair
	p["off_stacks"] = 1.0          # stacks for the reduced pair
	
	return p


func apply_level(p: Dictionary, rank: int) -> void:
	var r: float = float(rank - 1)
	p["damage_mult"] += 0.25 * r
	p["effect_duration"] += 0.5 * r


func cast(caster: Combatant, p: Dictionary) -> void:
	# Snapshot damage now, so a buff expiring mid-effect doesn't change it
	var i: float = caster.stats.get_stat(StatBlock.Stat.INTELLIGENCE)
	var base_dmg: float = caster.attack_damage * p["damage_mult"] * (1.0 + i * p["int_scale"])
	
	# One params copy per element, each with its own stack count
	var per_element: Array = []
	for el in [PrismaticBoltAbility.Element.LIGHTNING, PrismaticBoltAbility.Element.EARTH,
			PrismaticBoltAbility.Element.FIRE, PrismaticBoltAbility.Element.ICE]:
		var ep: Dictionary = p.duplicate()
		ep["stacks_applied"] = _stacks_for(el, p)
		per_element.append([el, ep])
	
	ConvergenceEffect.play(caster, beam_offset, _hit_enemy.bind(caster, per_element, base_dmg))


# Called by the effect as each strike lands
func _hit_enemy(e: Combatant, caster: Combatant, per_element: Array, base_dmg: float) -> void:
	# Debuffs first so Earth's defense cut applies to this hit
	for entry in per_element:
		PrismaticBoltAbility.apply_element(caster, e, entry[0], entry[1])
	
	var crit: bool = caster.roll_crit(e)
	var dmg: float = base_dmg * (caster.crit_damage if crit else 1.0)
	e.take_damage(dmg, caster, crit)


func _stacks_for(el: int, p: Dictionary) -> float:
	var base: float = p["stacks_applied"]
	var boosted: float = base * p["focus_mult"]
	var reduced: float = p["off_stacks"]
	var earth_lightning: bool = el == PrismaticBoltAbility.Element.EARTH \
		or el == PrismaticBoltAbility.Element.LIGHTNING
	
	if p["earth_sky"] > 0.0:
		return boosted if earth_lightning else reduced
	if p["fire_ice"] > 0.0:
		return reduced if earth_lightning else boosted
	return base


func describe(p: Dictionary) -> String:
	var extra := ""
	if p["earth_sky"] > 0.0:
		extra = "\nEarth & Lightning x%d stacks, Fire & Ice x%d" % [
			roundi(p["stacks_applied"] * p["focus_mult"]), roundi(p["off_stacks"])]
	elif p["fire_ice"] > 0.0:
		extra = "\nFire & Ice x%d stacks, Earth & Lightning x%d" % [
			roundi(p["stacks_applied"] * p["focus_mult"]), roundi(p["off_stacks"])]
	return "DMG x%.2f (+INT)\nHits ALL enemies on screen\nApplies Lightning, Earth, Fire, Ice\nDebuffs last %.1fs%s" % [
		p["damage_mult"], p["effect_duration"], extra]
