class_name PrismaticBoltAbility
extends AbilityData

enum Element { LIGHTNING, EARTH, FIRE, ICE }

const STACK_META := &"prism_stacks"

@export var damage_mult: float = 1.2
@export var int_damage_scale: float = 0.01     # +1% damage per Intelligence
@export var splash_radius: float = 28.0
@export var splash_mult: float = 0.4
@export var effect_count: int = 2              # how many different debuffs a proc applies
@export var effect_duration: float = 6.0

@export var crit_vuln: float = 0.03            # lightning: crit chance vs target, per stack
@export var defense_reduction: float = 0.04    # earth: DEF multiplier reduction, per stack
@export var burn_percent: float = 0.03         # fire: attack_damage fraction per tick, per stack
@export var slow: float = 0.03                 # ice: ASPD reduction, per stack
@export var move_slow: float = 0.04            # ice: move reduction, per stack
@export var max_stacks: int = 10
@export var stacks_applied: int = 1            # stacks added per application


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
	p["move_slow"] = move_slow
	p["max_stacks"] = float(max_stacks)
	p["stacks_applied"] = float(stacks_applied)
	
	p["frostfire_stacks"] = 0.0     # capstone: stacks per Fire/Ice proc (0 = off)
	p["ordinary_stacks"] = 0.0      # capstone: stacks per Lightning/Earth proc (0 = off)
	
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
	
	print("\n--- PRISMATIC BOLT HIT ---")
	print("Caster: ", c.name)
	print("Victim: ", victim.name)
	print("Damage: ", dmg)
	print("Enemy group: ", c.enemy_group)
	print("Splash radius: ", p["splash_radius"])
	print("Splash multiplier: ", p["splash_mult"])
	
	# Primary target
	_try_apply_effects(c, victim, p)
	
	var candidates := c.get_tree().get_nodes_in_group(c.enemy_group)
	print("Enemies found in group: ", candidates.size())
	
	if p["splash_radius"] <= 0.0:
		print("Splash disabled: radius is zero.")
		return
	
	for n in candidates:
		var e := n as Combatant
		
		if e == null:
			print("Skipped: node is not a Combatant: ", n.name)
			continue
		
		if e == victim:
			print("Skipped primary target: ", e.name)
			continue
		
		if e.is_dead:
			print("Skipped dead enemy: ", e.name)
			continue
		
		var distance_x := absf(e.global_position.x - victim.global_position.x)
		
		print(
			"Candidate: ", e.name,
			" | Distance: ", distance_x,
			" | On screen: ", e.is_on_screen()
		)
		
		if not e.is_on_screen():
			print("Skipped: not on screen.")
			continue
		
		if distance_x > p["splash_radius"]:
			print("Skipped: outside splash radius.")
			continue
		
		var splash_damage : float = dmg * p["splash_mult"]
		print("SPLASH HIT: ", e.name, " for ", splash_damage)
		
		e.take_damage(splash_damage, c, false)
		_try_apply_effects(c, e, p)
	
	print("--- END PRISMATIC BOLT ---\n")


func _try_apply_effects(c: Combatant, target: Combatant, p: Dictionary) -> void:
	if target.is_dead:
		return
	var roll: float = randf()
	
	if roll >= c.effect_chance:
		return
	var pool: Array = [Element.LIGHTNING, Element.EARTH, Element.FIRE, Element.ICE]
	pool.shuffle()
	for i in mini(int(p["effect_count"]), pool.size()):
		apply_element(c, target, pool[i], p)


# Adds stacks for one element. The duration is only set when a new window opens;
static func _add_stacks(v: Combatant, el: int, amount: int, cap: int, duration: float, refresh: bool = false) -> Dictionary:
	var now: float = Time.get_ticks_msec() / 1000.0
	var all: Dictionary = v.get_meta(STACK_META, {})
	var entry: Dictionary = all.get(el, {})
	var remaining: float = float(entry.get("expires", 0.0)) - now
	if remaining <= 0.0:
		# No active window: start fresh
		entry = {"stacks": 0, "expires": now + duration}
		remaining = duration
	elif refresh:
		# Active window: keep the stacks, restart the timer (never shorten it)
		remaining = maxf(remaining, duration)
		entry["expires"] = now + remaining
	entry["stacks"] = mini(int(entry["stacks"]) + amount, cap)
	all[el] = entry
	v.set_meta(STACK_META, all)
	return {"stacks": entry["stacks"], "remaining": remaining}


static func apply_element(c: Combatant, v: Combatant, el: int, p: Dictionary) -> void:
	var refresh: bool = float(p.get("refresh_duration", 0.0)) > 0.5
	var amount: int = int(p["stacks_applied"])
	match el:
		Element.FIRE, Element.ICE:
			amount = maxi(amount, int(p.get("frostfire_stacks", 0.0)))
		Element.LIGHTNING, Element.EARTH:
			amount = maxi(amount, int(p.get("ordinary_stacks", 0.0)))
	var st: Dictionary = _add_stacks(v, el, amount, int(p["max_stacks"]), p["effect_duration"], refresh)
	
	var n: int = st["stacks"]
	var d: float = st["remaining"]   # NOT p["effect_duration"], so the timer isn't refreshed
	
	match el:
		Element.LIGHTNING:
			v.add_timed_modifier(&"prism_lightning", StatBlock.Stat.CRIT_VULN, p["crit_vuln"] * n, 0.0, d, Color("ffe14d"))
		Element.EARTH:
			v.add_timed_multiplier(&"prism_earth", StatBlock.Stat.DEFENSE, maxf(1.0 - p["defense_reduction"] * n, 0.2), d, Color("b08a5a"))
		Element.FIRE:
			v.apply_burn(&"prism_fire", c.attack_damage * p["burn_percent"] * n, d, c)
		Element.ICE:
			v.add_timed_multiplier(&"prism_ice_aspd", StatBlock.Stat.ATTACK_SPEED, maxf(1.0 - p["slow"] * n, 0.2), d, Color("8fd8ff"))
			v.add_timed_multiplier(&"prism_ice_move", StatBlock.Stat.MOVE_SPEED, maxf(1.0 - p["move_slow"] * n, 0.2), d)


func describe(p: Dictionary) -> String:
	var extra := ""
	if p["frostfire_stacks"] > 0.0:
		extra += "\nFire & Ice procs: %d stacks" % int(p["frostfire_stacks"])
	if p["ordinary_stacks"] > 0.0:
		extra += "\nLightning & Earth procs: %d stacks" % int(p["ordinary_stacks"])
	return "DMG x%.2f (+INT)\nSplash %d%% nearby\nProcs stack up to %d\nLightning, Earth, Fire, Ice%s" % [
		p["damage_mult"], roundi(p["splash_mult"] * 100.0), int(p["max_stacks"]), extra]
