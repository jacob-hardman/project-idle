class_name RageAbility
extends AbilityData

@export var damage_mult: float = 1.0
@export var str_damage_scale: float = 0.01     # +1% basic damage per Strength
@export var rage_per_hit: float = 10.0
@export var rage_per_taken: float = 8.0
@export var heal_percent: float = 0.08         # of max HP
@export var heal_str_scale: float = 0.01       # +1% healing per Strength
@export var crit_bonus: float = 0.10
@export var crit_dmg_bonus: float = 0.25
@export var buff_attacks: int = 5


func base_params() -> Dictionary:
	var p := super.base_params()
	p["damage_mult"] = damage_mult
	p["str_scale"] = str_damage_scale
	p["rage_per_hit"] = rage_per_hit
	p["rage_per_taken"] = rage_per_taken
	p["heal_percent"] = heal_percent
	p["heal_str_scale"] = heal_str_scale
	p["crit_bonus"] = crit_bonus
	p["crit_dmg_bonus"] = crit_dmg_bonus
	p["buff_attacks"] = float(buff_attacks)
	p["defense_pct"] = 0.0          # only augments raise this
	return p


func apply_level(p: Dictionary, rank: int) -> void:
	var r: float = float(rank - 1)
	p["damage_mult"] += 0.10 * r
	p["heal_percent"] += 0.02 * r
	p["crit_bonus"] += 0.02 * r
	p["crit_dmg_bonus"] += 0.05 * r


func modify_damage(c: Combatant, dmg: float, p: Dictionary) -> float:
	var s: float = c.stats.get_stat(StatBlock.Stat.STRENGTH)
	return dmg * p["damage_mult"] * (1.0 + s * p["str_scale"])


func on_attack_landed(c: Combatant, st: AbilityState) -> void:
	_add_rage(c, st, st.params["rage_per_hit"])


func on_hit_taken(c: Combatant, st: AbilityState) -> void:
	_add_rage(c, st, st.params["rage_per_taken"])


func _add_rage(c: Combatant, st: AbilityState, amount: float) -> void:
	if st.rank <= 0 or c.is_dead:
		return
	st.charge = minf(st.charge + amount, st.needed())
	if st.charge >= st.needed():
		st.charge = 0.0
		_unleash(c, st.params)
	if c.ability_bar != null:
		c.ability_bar.refresh()


func _unleash(c: Combatant, p: Dictionary) -> void:
	var s: float = c.stats.get_stat(StatBlock.Stat.STRENGTH)
	var n: int = int(p["buff_attacks"])
	c.heal(c.max_health * p["heal_percent"] * (1.0 + s * p["heal_str_scale"]))
	c.add_attack_buff(&"rage_crit", StatBlock.Stat.CRIT_CHANCE, p["crit_bonus"], 0.0, n)
	c.add_attack_buff(&"rage_critdmg", StatBlock.Stat.CRIT_DAMAGE, p["crit_dmg_bonus"], 0.0, n)
	if p["defense_pct"] > 0.0:
		c.add_attack_buff(&"rage_def", StatBlock.Stat.DEFENSE, 0.0, p["defense_pct"], n)


func describe(p: Dictionary) -> String:
	return "DMG x%.2f (+STR)\nRage: hit +%d, hurt +%d\nUnleash: heal %d%%, crit +%d%% / +%d%% dmg, %d attacks" % [
		p["damage_mult"], roundi(p["rage_per_hit"]), roundi(p["rage_per_taken"]),
		roundi(p["heal_percent"] * 100.0), roundi(p["crit_bonus"] * 100.0),
		roundi(p["crit_dmg_bonus"] * 100.0), int(p["buff_attacks"])]
