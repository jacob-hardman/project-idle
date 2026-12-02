class_name FlameStrikeAbility
extends AbilityData

@export var damage_mult: float = 0.8        # bonus hit, as a fraction of the caster's attack damage
@export var burn_percent: float = 0.15      # damage per burn tick, as a fraction of attack damage
@export var burn_duration: float = 4.0      # seconds


func base_params() -> Dictionary:
	var p := super.base_params()
	p["targets"] = float(Targets.TARGET)
	p["damage_mult"] = damage_mult
	p["burn_percent"] = burn_percent
	p["burn_duration"] = burn_duration
	return p


func apply_level(p: Dictionary, level: int) -> void:
	p["damage_mult"] += 0.05 * (level - 1)
	p["burn_percent"] += 0.01 * (level - 1)


func cast(caster: Combatant, p: Dictionary) -> void:
	for t in caster.resolve_targets(int(p["targets"])):
		t.take_damage(caster.attack_damage * p["damage_mult"], caster)
		if t.is_dead:
			continue   # no point burning a corpse
		t.apply_burn(&"flame_strike", caster.attack_damage * p["burn_percent"],
			p["burn_duration"], caster)
