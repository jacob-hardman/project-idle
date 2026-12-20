class_name RapidShot
extends AbilityData
## Archer basic. Every Nth shot is followed by bonus shots.


func base_params() -> Dictionary:
	var p := super.base_params()
	p["damage_mult"] = 1.0
	p["bonus_mult"] = 0.6      # each bonus arrow's damage vs a normal shot
	p["extra_shots"] = 1.0     # bonus arrows per trigger (flag for capstone)
	p["bonus_delay"] = 0.12    # seconds between arrows
	return p


# Ranks 2-4 are stat steps; rank 5 is the capstone choice (no extra stats).
func apply_level(p: Dictionary, rank: int) -> void:
	var steps := float(mini(rank, 4) - 1)
	if steps <= 0.0:
		return
	p["damage_mult"] += 0.08 * steps
	p["bonus_mult"] += 0.10 * steps


func modify_damage(_caster: Combatant, dmg: float, p: Dictionary) -> float:
	return dmg * float(p.get("damage_mult", 1.0))


func on_attack_landed(caster: Combatant, state: AbilityState) -> void:
	state.charge += 1.0
	if state.charge < float(state.params["attacks_to_charge"]):
		return
	state.charge = 0.0
	caster.fire_bonus_shots(
		int(state.params["extra_shots"]),
		float(state.params["bonus_mult"]),
		float(state.params["bonus_delay"])
	)


func describe(p: Dictionary) -> String:
	var n := int(p["attacks_to_charge"])
	return "Every %d%s shot fires %d bonus arrow(s) at %d%% damage." % [
		n, _ordinal(n), int(p["extra_shots"]), roundi(float(p["bonus_mult"]) * 100.0)]


func _ordinal(n: int) -> String:
	match n:
		1: return "st"
		2: return "nd"
		3: return "rd"
		_: return "th"
