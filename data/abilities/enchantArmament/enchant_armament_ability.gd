class_name EnchantArmamentAbility
extends AbilityData

@export var int_percent: float = 0.50     # buff = 50% of the mage's Intelligence
@export var duration: float = 5.0
@export var buff_color: Color = Color("b48cff")


func base_params() -> Dictionary:
	var p := super.base_params()
	p["targets"] = float(Targets.PARTY)
	p["int_percent"] = int_percent
	p["duration"] = duration
	return p


func apply_level(p: Dictionary, rank: int) -> void:
	var r: float = float(rank - 1)
	p["int_percent"] += 0.08 * r
	p["duration"] += 0.5 * r


func cast(caster: Combatant, p: Dictionary) -> void:
	# Compute once, before applying anything. The mage buffs its own Intelligence too,
	# and reading it per target would make later heroes get a bigger buff.
	var amount: float = caster.stats.get_stat(StatBlock.Stat.INTELLIGENCE) * p["int_percent"]
	
	for t in caster.resolve_targets(int(p["targets"])):
		t.add_timed_modifier(&"enchant_armament", t.primary_stat, amount, 0.0, p["duration"], buff_color)
		t._flash(0.2, buff_color)


func describe(p: Dictionary) -> String:
	return "Party gains their primary stat\nequal to %d%% of Mage's INT\nfor %ds" % [
		roundi(p["int_percent"] * 100.0), int(p["duration"])]
