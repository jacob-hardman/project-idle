class_name RangersFocus
extends AbilityData
## Archer ult. Temporary attack speed and crit chance, scaled by the caster's AGI.
## aspd_bonus / crit_bonus = percent of AGI granted (AGI 40 * 1.0 = +40% attack speed).

func base_params() -> Dictionary:
	var p := super.base_params()
	p["duration"] = 7.0
	p["aspd_bonus"] = 1.5    # attack speed += AGI * this / 100
	p["crit_bonus"] = 0.40   # crit chance  += AGI * this / 100
	return p


# Ranks 2-4 are stat steps; rank 5 is the capstone choice (no extra stats).
func apply_level(p: Dictionary, rank: int) -> void:
	var steps := float(mini(rank, 4) - 1)
	if steps <= 0.0:
		return
	p["aspd_bonus"] += 0.10 * steps
	p["crit_bonus"] += 0.05 * steps
	p["duration"] += 0.5 * steps


func cast(caster: Combatant, p: Dictionary) -> void:
	var agi: float = _stat(caster, StatBlock.Stat.AGILITY)   # snapshot at cast
	var dur: float = float(p["duration"])
	
	# Two ids so the second doesn't wipe the first. Only one gets a pip color.
	caster.add_timed_modifier(&"rangers_focus_aspd", StatBlock.Stat.ATTACK_SPEED,
			agi * float(p["aspd_bonus"]) / 100.0, 0.0, dur, color)
	caster.add_timed_modifier(&"rangers_focus_crit", StatBlock.Stat.CRIT_CHANCE,
			agi * float(p["crit_bonus"]) / 100.0, 0.0, dur)


func describe(p: Dictionary) -> String:
	return "For %.1fsec, gain attack speed equal to AGI x%.1f%% and crit chance equal to AGI x%.2f%%." % [
		float(p["duration"]), float(p["aspd_bonus"]), float(p["crit_bonus"])]
