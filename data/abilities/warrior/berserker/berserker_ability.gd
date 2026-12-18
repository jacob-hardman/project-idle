class_name BerserkerAbility
extends AbilityData

@export var str_bonus: float = 0.30        # +30% Strength
@export var aspd_bonus: float = 0.30       # +30% attack speed
@export var duration: float = 7.0
@export var buff_color: Color = Color("e5413a")


func base_params() -> Dictionary:
	var p := super.base_params()
	p["targets"] = float(Targets.SELF)
	p["str_bonus"] = str_bonus
	p["aspd_bonus"] = aspd_bonus
	p["duration"] = duration
	return p


func apply_level(p: Dictionary, rank: int) -> void:
	var r: float = float(rank - 1)
	p["str_bonus"] += 0.05 * r
	p["aspd_bonus"] += 0.04 * r
	p["duration"] += 0.5 * r


func cast(caster: Combatant, p: Dictionary) -> void:
	for t in caster.resolve_targets(int(p["targets"])):
		# Percent modifiers, so the buff scales with level and gear Strength
		t.add_timed_modifier(&"berserker_str", StatBlock.Stat.STRENGTH, 0.0,
			p["str_bonus"], p["duration"], buff_color)
		t.add_timed_modifier(&"berserker_aspd", StatBlock.Stat.ATTACK_SPEED, 0.0,
			p["aspd_bonus"], p["duration"])
		t._flash(0.25, buff_color)


func describe(p: Dictionary) -> String:
	return "+%d%% STR, +%d%% ATK SPD\nfor %ds" % [
		roundi(p["str_bonus"] * 100.0), roundi(p["aspd_bonus"] * 100.0), int(p["duration"])]
