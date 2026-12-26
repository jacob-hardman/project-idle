@tool
extends EditorScript
## Open in the script editor, then File > Run.
## Overwrites the `nodes` array of every ability listed in _table().

const ROOT := "res://data/abilities/"
const P := AbilityNode.Format.PERCENT
const F := AbilityNode.Format.FLAT
const S := AbilityNode.Format.SECONDS
const RECHARGE := "recharge"   # cooldown for TIME abilities, attack speed for the rest


func _run() -> void:
	var table := _table()
	var saved := 0
	for path: String in table:
		var ability := load(ROOT + path) as AbilityData
		if ability == null:
			push_warning("Could not load %s" % (ROOT + path))
			continue
		ability.nodes = _build(ability, table[path][0], table[path][1])
		var err := ResourceSaver.save(ability)
		print("%s: %s" % [path, "saved" if err == OK else error_string(err)])
		if err == OK:
			saved += 1
	print("Nodes generated for %d/%d abilities" % [saved, table.size()])


func _build(ability: AbilityData, slug: String, ranks: Array) -> Array[AbilityNode]:
	var out: Array[AbilityNode] = []
	for r in ranks.size():
		for i in ranks[r].size():
			var row: Array = ranks[r][i]   # [label, stat or param, value per level, format]
			var label: String = row[0]
			var key: Variant = row[1]
			var value: float = row[2]
			var format: AbilityNode.Format = row[3]

			if key is String and key == RECHARGE:
				if ability.charge_mode == AbilityData.ChargeMode.TIME:
					key = "cooldown"
				else:   # cooldown does nothing on attack-charged abilities
					label = "ATK SPD"
					key = StatBlock.Stat.ATTACK_SPEED
					value = 0.01
					format = F

			var n := AbilityNode.new()
			n.id = StringName("%s_r%d_%s" % [slug, r + 1, "ab"[i]])
			n.display_name = label
			n.rank = r + 1
			if key is String:
				n.kind = AbilityNode.Kind.PARAM
				n.param = key
			else:
				n.kind = AbilityNode.Kind.STAT
				n.stat = key
			n.value_per_level = value
			n.format = format
			out.append(n)
	return out


# path -> [id slug, 4 ranks of 2 options]. Slugs are stored in saves.
func _table() -> Dictionary:
	var hp := StatBlock.Stat.HEALTH
	var def := StatBlock.Stat.DEFENSE
	var fx := StatBlock.Stat.EFFECT_CHANCE
	var cdr := StatBlock.Stat.COOLDOWN_RATE
	var crit := StatBlock.Stat.CRIT_CHANCE
	var cdmg := StatBlock.Stat.CRIT_DAMAGE
	var aspd := StatBlock.Stat.ATTACK_SPEED
	return {
		# --- Archer ---
		"archer/rapidShot/rapid_shot.tres": ["rapid_shot", [
			[["ARROW DMG", "damage_mult", 0.02, P], ["BONUS DMG", "bonus_mult", 0.03, P]],
			[["CRIT", crit, 0.005, P], ["ATK SPD", aspd, 0.01, F]],
			[["SHARP TIPS", "damage_mult", 0.03, P], ["CRIT DMG", cdmg, 0.03, P]],
			[["VOLLEY DMG", "bonus_mult", 0.05, P], ["QUICK DRAW", aspd, 0.02, F]],
		]],
		"archer/rainOfArrows/rainOfArrows.tres": ["rain_of_arrows", [
			[["RAIN DMG", "damage_mult", 0.01, P], ["RECHARGE", RECHARGE, -0.2, S]],
			[["CRIT", crit, 0.005, P], ["CRIT DMG", cdmg, 0.03, P]],
			[["BARBED", "damage_mult", 0.015, P], ["RELOAD", RECHARGE, -0.3, S]],
			[["DOWNPOUR", "damage_mult", 0.02, P], ["KEEN EYE", crit, 0.01, P]],
		]],
		"archer/rangersFocus/rangers_focus.tres": ["rangers_focus", [
			[["AGI HASTE", "aspd_bonus", 0.06, F], ["AGI CRIT", "crit_bonus", 0.02, F]],
			[["DURATION", "duration", 0.3, S], ["COOLDOWN", RECHARGE, -0.5, S]],
			[["SWIFTNESS", "aspd_bonus", 0.08, F], ["PRECISION", "crit_bonus", 0.03, F]],
			[["LINGER", "duration", 0.4, S], ["CRIT DMG", cdmg, 0.04, P]],
		]],
		# --- Cleric ---
		"cleric/healingHammer/healing_hammer.tres": ["healing_hammer", [
			[["DMG", "damage_mult", 0.03, P], ["LEECH", "heal_ratio", 0.01, P]],
			[["JUDGMENT", "judgment_mult", 0.05, P], ["TOUGHNESS", hp, 3.0, F]],
			[["HEAVY HAMMER", "damage_mult", 0.04, P], ["MERCY", "heal_ratio", 0.015, P]],
			[["VERDICT", "judgment_mult", 0.08, P], ["BLESSING", "judgment_heal_mult", 0.1, F]],
		]],
		"cleric/divineProtection/divine_protection.tres": ["divine_protection", [
			[["SHIELD", "shield_percent", 0.1, P], ["COOLDOWN", RECHARGE, -0.2, S]],
			[["DURATION", "duration", 0.2, S], ["VITALITY", hp, 3.0, F]],
			[["BULWARK", "shield_percent", 0.15, P], ["HASTE", RECHARGE, -0.3, S]],
			[["ENDURING", "duration", 0.3, S], ["ARMOR", def, 0.5, F]],
		]],
		"cleric/gloriousLight/glorious_light.tres": ["glorious_light", [
			[["HEAL", "heal_percent", 0.2, P], ["COOLDOWN", RECHARGE, -0.5, S]],
			[["VITALITY", hp, 4.0, F], ["ARMOR", def, 0.5, F]],
			[["RADIANCE", "heal_percent", 0.3, P], ["DEVOTION", RECHARGE, -0.5, S]],
			[["BRILLIANCE", "heal_percent", 0.4, P], ["CD RECOVERY", cdr, 0.02, P]],
		]],
		# --- Mage ---
		"mage/prismaticBolt/prismatic_bolt_ability.tres": ["prismatic_bolt", [
			[["EFFECT CHANCE", fx, 0.005, P], ["CD RECOVERY", cdr, 0.01, P]],
			[["BOLT DMG", "damage_mult", 0.03, P], ["SPLASH", "splash_mult", 0.02, P]],
			[["EFFECT TIME", "effect_duration", 0.3, S], ["CRIT DMG", cdmg, 0.03, P]],
			[["FOCUS DMG", "damage_mult", 0.04, P], ["ATK SPD", aspd, 0.02, F]],
		]],
		"mage/enchantArmament/enchant_armament.tres": ["enchant_armament", [
			[["BUFF", "int_percent", 0.02, P], ["COOLDOWN", RECHARGE, -0.5, S]],
			[["DURATION", "duration", 0.2, S], ["EFFECT CHANCE", fx, 0.005, P]],
			[["DEEP BUFF", "int_percent", 0.02, P], ["CRIT", crit, 0.005, P]],
			[["QUICK CAST", RECHARGE, -0.5, S], ["LINGER", "duration", 0.3, S]],
		]],
		"mage/elementalConvergence/elemental_convergence.tres": ["elemental_convergence", [
			[["BEAM DMG", "damage_mult", 0.08, P], ["COOLDOWN", RECHARGE, -0.5, S]],
			[["SHOCK", "crit_vuln", 0.002, P], ["SUNDER", "defense_reduction", 0.002, P]],
			[["SCORCH", "burn_percent", 0.002, P], ["CHILL", "slow", 0.002, P]],
			[["OVERLOAD", "damage_mult", 0.12, P], ["LINGER", "effect_duration", 0.4, S]],
		]],
		# --- Warrior ---
		"warrior/warriorRage/rage_ability.tres": ["rage_strike", [
			[["DMG", "damage_mult", 0.03, P], ["HEAL", "heal_percent", 0.005, P]],
			[["RAGE CRIT", "crit_bonus", 0.01, P], ["RAGE CRIT DMG", "crit_dmg_bonus", 0.03, P]],
			[["FURY", "rage_per_hit", 0.5, F], ["GRIT", "rage_per_taken", 0.5, F]],
			[["HEAVY HITS", "damage_mult", 0.04, P], ["SECOND WIND", "heal_percent", 0.01, P]],
		]],
		"warrior/shieldBreaker/shield_breaker_ability.tres": ["shield_breaker", [
			[["DMG", "damage_mult", 0.05, P], ["COOLDOWN", RECHARGE, -0.2, S]],
			[["ARMOR BREAK", "reduction", 0.01, P], ["CRIT", crit, 0.005, P]],
			[["HEAVY DMG", "damage_mult", 0.06, P], ["QUICK BREAK", RECHARGE, -0.2, S]],
			[["SHATTER", "reduction", 0.015, P], ["CRIT DMG", cdmg, 0.03, P]],
		]],
		"warrior/berserker/berserker.tres": ["berserker", [
			[["STR", "str_bonus", 0.02, P], ["ATK SPD", "aspd_bonus", 0.02, P]],
			[["DURATION", "duration", 0.3, S], ["COOLDOWN", RECHARGE, -0.5, S]],
			[["MIGHT", "str_bonus", 0.02, P], ["CRIT", crit, 0.005, P]],
			[["ENDURANCE", "duration", 0.3, S], ["FRENZY", "aspd_bonus", 0.02, P]],
		]],
	}
