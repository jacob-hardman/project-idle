class_name ShieldBreakerAbility
extends AbilityData

@export var damage_mult: float = 1.5
@export var str_damage_scale: float = 0.01     # +1% damage per Strength
@export var defense_reduction: float = 0.20    # base: -20% defense
@export var str_reduction_scale: float = 0.004 # +0.4% reduction per Strength
@export var max_reduction: float = 0.80        # hard cap so defense never goes negative
@export var duration: float = 5.0


func base_params() -> Dictionary:
	var p := super.base_params()
	p["targets"] = float(Targets.TARGET)
	p["damage_mult"] = damage_mult
	p["str_scale"] = str_damage_scale
	p["reduction"] = defense_reduction
	p["reduction_str_scale"] = str_reduction_scale
	p["max_reduction"] = max_reduction
	p["duration"] = duration
	return p


func apply_level(p: Dictionary, rank: int) -> void:
	var r: float = float(rank - 1)
	p["damage_mult"] += 0.15 * r
	p["reduction"] += 0.03 * r


func cast(caster: Combatant, p: Dictionary) -> void:
	var s: float = caster.stats.get_stat(StatBlock.Stat.STRENGTH)
	var reduction: float = minf(p["reduction"] + s * p["reduction_str_scale"], p["max_reduction"])
	var dmg: float = caster.attack_damage * p["damage_mult"] * (1.0 + s * p["str_scale"])
	
	for t in caster.resolve_targets(int(p["targets"])):
		t.add_timed_multiplier(&"shield_breaker", StatBlock.Stat.DEFENSE, 1.0 - reduction, p["duration"])
		var crit: bool = randf() < caster.crit_chance
		t.take_damage(dmg * (caster.crit_damage if crit else 1.0), caster, crit)


func describe(p: Dictionary) -> String:
	return "DMG x%.2f (+STR)\n-%d%% enemy defense for %ds\n(%.1f%% additional reduction per STR, capped at %d%%)" % [
		p["damage_mult"],
		roundi(p["reduction"] * 100.0),
		int(p["duration"]),
		p["reduction_str_scale"] * 100.0,
		roundi(p["max_reduction"] * 100.0)
	]
