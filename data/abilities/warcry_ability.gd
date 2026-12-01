class_name WarcryAbility
extends AbilityData

@export var heal_percent: float = 0.2
@export var crit_bonus: float = 0.25
@export var buff_attacks: int = 5


func base_params() -> Dictionary:
	var p := super.base_params()
	p["heal_percent"] = heal_percent
	p["crit_bonus"] = crit_bonus
	p["buff_attacks"] = float(buff_attacks)
	return p


func apply_level(p: Dictionary, level: int) -> void:
	p["heal_percent"] += 0.01 * (level - 1)
	p["crit_bonus"] += 0.01 * (level - 1)


func cast(caster: Combatant, p: Dictionary) -> void:
	for t in caster.resolve_targets(int(p["targets"])):
		t.heal(t.max_health * p["heal_percent"])
		t.add_attack_buff(&"warcry", StatBlock.Stat.CRIT_CHANCE,
			p["crit_bonus"], 0.0, int(p["buff_attacks"]))
