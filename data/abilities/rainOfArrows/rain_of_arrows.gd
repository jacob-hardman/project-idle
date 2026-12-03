class_name RainOfArrowsAbility
extends AbilityData

@export var damage_mult: float = 0.5       # per wave, per enemy, as a fraction of attack damage
@export var waves: int = 3                 # how many volleys fall
@export var wave_interval: float = 0.25    # seconds between volleys
@export var max_targets: int = 0           # 0 = every on-screen enemy


func base_params() -> Dictionary:
	var p := super.base_params()
	p["targets"] = float(Targets.ALL_ENEMIES)
	p["damage_mult"] = damage_mult
	p["waves"] = float(waves)
	p["wave_interval"] = wave_interval
	p["max_targets"] = float(max_targets)
	return p


func apply_level(p: Dictionary, level: int) -> void:
	p["damage_mult"] += 0.03 * (level - 1)


func cast(caster: Combatant, p: Dictionary) -> void:
	# Read everything up front, because params can be rebuilt while we wait between waves
	var mode: int = int(p["targets"])
	var wave_count: int = int(p["waves"])
	var interval: float = p["wave_interval"]
	var mult: float = p["damage_mult"]
	var cap: int = int(p["max_targets"])
	
	for w in wave_count:
		if not is_instance_valid(caster) or caster.is_dead:
			return
		var targets: Array[Combatant] = caster.resolve_targets(mode)
		# Nearest enemies first, so a target cap hits the front of the pack
		targets.sort_custom(func(a: Combatant, b: Combatant):
			return caster._distance_to(a) < caster._distance_to(b))
		if cap > 0 and targets.size() > cap:
			targets.resize(cap)
		
		for t in targets:
			if t.is_dead:
				continue
			var dmg: float = caster.attack_damage * mult
			var crit: bool = randf() < caster.crit_chance
			if crit:
				dmg *= caster.crit_damage
			t.take_damage(dmg, caster, crit)
		
		if w < wave_count - 1:
			await caster.get_tree().create_timer(interval).timeout


func describe(_p: Dictionary) -> String:
	return "Arrows rain down on every enemy on screen."
