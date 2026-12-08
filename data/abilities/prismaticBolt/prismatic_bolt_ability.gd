class_name PrismaticBoltAbility
extends AbilityData

enum Element { LIGHTNING, EARTH, FIRE, ICE }

@export var damage_mult: float = 1.2
@export var int_damage_scale: float = 0.01     # +1% damage per Intelligence
@export var splash_radius: float = 28.0
@export var splash_mult: float = 0.4
@export var effect_count: int = 2              # how many different debuffs a proc applies
@export var effect_duration: float = 6.0
@export var crit_vuln: float = 0.15            # lightning: +15% crit chance against the target
@export var defense_reduction: float = 0.25    # earth: -25% defense
@export var burn_percent: float = 0.10         # fire: per tick, as a fraction of attack damage
@export var slow: float = 0.25                 # ice: -25% attack speed


func base_params() -> Dictionary:
	var p := super.base_params()
	p["damage_mult"] = damage_mult
	p["int_scale"] = int_damage_scale
	p["splash_radius"] = splash_radius
	p["splash_mult"] = splash_mult
	p["effect_count"] = float(effect_count)
	p["effect_duration"] = effect_duration
	p["crit_vuln"] = crit_vuln
	p["defense_reduction"] = defense_reduction
	p["burn_percent"] = burn_percent
	p["slow"] = slow
	return p


func apply_level(p: Dictionary, rank: int) -> void:
	var r: float = float(rank - 1)
	p["damage_mult"] += 0.12 * r
	p["splash_mult"] += 0.03 * r
	p["effect_duration"] += 0.5 * r


func modify_damage(c: Combatant, dmg: float, p: Dictionary) -> float:
	var i: float = c.stats.get_stat(StatBlock.Stat.INTELLIGENCE)
	return dmg * p["damage_mult"] * (1.0 + i * p["int_scale"])


func on_basic_hit(c: Combatant, victim: Combatant, dmg: float, st: AbilityState) -> void:
	var p: Dictionary = st.params
	
	# Primary target
	_try_apply_effects(c, victim, p)
	
	# Splash: everything near the impact point, even if the main target just died
	if p["splash_radius"] > 0.0:
		for n in c.get_tree().get_nodes_in_group(c.enemy_group):
			var e := n as Combatant
			if e == null or e == victim or e.is_dead or not e.is_on_screen():
				continue
			if absf(e.global_position.x - victim.global_position.x) <= p["splash_radius"]:
				e.take_damage(dmg * p["splash_mult"], c, false)
				_try_apply_effects(c, e, p)


func _try_apply_effects(c: Combatant, target: Combatant, p: Dictionary) -> void:
	if target.is_dead:
		return
	var roll: float = randf()
	print("PRISM roll ", snappedf(roll, 0.01), " vs ", snappedf(c.effect_chance, 0.01),
		" on ", target.name, " -> ", "PROC" if roll < c.effect_chance else "no proc")
	if roll >= c.effect_chance:
		return
	var pool: Array = [Element.LIGHTNING, Element.EARTH, Element.FIRE, Element.ICE]
	pool.shuffle()
	for i in mini(int(p["effect_count"]), pool.size()):
		_apply_element(c, target, pool[i], p)


func _apply_element(c: Combatant, v: Combatant, el: int, p: Dictionary) -> void:
	var d: float = p["effect_duration"]
	print("PRISM applying ", Element.keys()[el], " to ", v.name, " for ", d, "s")
	match el:
		Element.LIGHTNING:
			v.add_timed_modifier(&"prism_lightning", StatBlock.Stat.CRIT_VULN, p["crit_vuln"], 0.0, d)
			v._flash(0.15, Color("ffe14d"))
		Element.EARTH:
			v.add_timed_multiplier(&"prism_earth", StatBlock.Stat.DEFENSE, 1.0 - p["defense_reduction"], d)
			v._flash(0.15, Color("b08a5a"))
		Element.FIRE:
			v.apply_burn(&"prism_fire", c.attack_damage * p["burn_percent"], d, c)
		Element.ICE:
			v.add_timed_multiplier(&"prism_ice", StatBlock.Stat.ATTACK_SPEED, 1.0 - p["slow"], d)
			v._flash(0.15, Color("8fd8ff"))


func describe(p: Dictionary) -> String:
	return "DMG x%.2f (+INT)\nSplash %d%% nearby\nEffect chance: %d debuffs\nLightning, Earth, Fire, Ice" % [
		p["damage_mult"], roundi(p["splash_mult"] * 100.0), int(p["effect_count"])]
