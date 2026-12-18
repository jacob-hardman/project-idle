class_name EnchantArmamentAbility
extends AbilityData

@export var int_percent: float = 0.50     # buff = 50% of the mage's Intelligence
@export var duration: float = 5.0
@export var buff_color: Color = Color("b48cff")

@export_group("Imbuements")
@export var imbue_crit: float = 0.15            # lightning: flat crit chance
@export var imbue_def_int_scale: float = 0.15   # ice: flat DEF = 0.3 x caster INT
@export var imbue_cdr: float = 0.15             # ice: cooldowns fill 25% faster


func base_params() -> Dictionary:
	var p := super.base_params()
	p["targets"] = float(Targets.PARTY)
	p["int_percent"] = int_percent
	p["duration"] = duration
	
	p["lightning_imbue"] = 0.0      # capstone flags, only augments turn them on
	p["ice_imbue"] = 0.0
	p["imbue_crit"] = imbue_crit
	p["imbue_def_int_scale"] = imbue_def_int_scale
	p["imbue_cdr"] = imbue_cdr
	
	return p


func apply_level(p: Dictionary, rank: int) -> void:
	var r: float = float(rank - 1)
	p["int_percent"] += 0.08 * r
	p["duration"] += 0.5 * r


func cast(caster: Combatant, p: Dictionary) -> void:
	# Compute once, before applying anything (the mage buffs its own INT too).
	var int_stat: float = caster.stats.get_stat(StatBlock.Stat.INTELLIGENCE)
	var amount: float = int_stat * p["int_percent"]
	var def_amount: float = int_stat * p["imbue_def_int_scale"]
	var dur: float = p["duration"]
	
	for t in caster.resolve_targets(int(p["targets"])):
		t.add_timed_modifier(&"enchant_armament", t.primary_stat, amount, 0.0, dur, buff_color)
		
		# Each effect needs its own id, or the second wipes the first (timed_<id> rule)
		if p["lightning_imbue"] > 0.0:
			t.add_timed_modifier(&"enchant_crit", StatBlock.Stat.CRIT_CHANCE,
				p["imbue_crit"], 0.0, dur, Color("ffe14d"))
		if p["ice_imbue"] > 0.0:
			t.add_timed_modifier(&"enchant_def", StatBlock.Stat.DEFENSE,
				def_amount, 0.0, dur, Color("8fd8ff"))
			t.add_timed_modifier(&"enchant_cdr", StatBlock.Stat.COOLDOWN_RATE,
				p["imbue_cdr"], 0.0, dur)   # no color, so Ice draws one pip
		
		t._flash(0.2, buff_color)


func describe(p: Dictionary) -> String:
	var extra := ""
	if p["lightning_imbue"] > 0.0:
		extra = "\nImbued: crit +%d%%" % roundi(p["imbue_crit"] * 100.0)
	if p["ice_imbue"] > 0.0:
		extra = "\nImbued: +DEF, cooldowns %d%% faster" % roundi(p["imbue_cdr"] * 100.0)
	return "Party gains their primary stat\nequal to %d%% of Mage's INT\nfor %ds%s" % [
		roundi(p["int_percent"] * 100.0), int(p["duration"]), extra]
