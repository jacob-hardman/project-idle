class_name GearItem
extends RefCounted

enum Slot { WEAPON, HEAD, CHEST, HANDS, LEGS, BOOTS }
enum Rarity { COMMON, UNCOMMON, RARE, EPIC, LEGENDARY }

# Substat count = rarity index + 1 (common 1 ... legendary 5)
const MAIN_MULT := [1.0, 1.15, 1.3, 1.5, 1.75]

# Weapon main stat is the weapon's primary stat (chosen when rolled).
const WEAPON_MAIN_BASE := 5.0

# Substat pool: [stat, base value at item level 1, is_percent]
# No STR / INT / AGI here: those come only from level and the weapon.
const SUBSTAT_POOL := [
	[StatBlock.Stat.HEALTH, 10.0, false],
	[StatBlock.Stat.HEALTH, 0.04, true],
	[StatBlock.Stat.DEFENSE, 2.0, false],
	[StatBlock.Stat.DEFENSE, 0.04, true],
	[StatBlock.Stat.CRIT_CHANCE, 0.01, false],
	[StatBlock.Stat.CRIT_DAMAGE, 0.05, false],
	[StatBlock.Stat.ATTACK_SPEED, 0.03, false],
	[StatBlock.Stat.EFFECT_CHANCE, 0.02, false],
]

const RARITY_NAMES := ["Common", "Uncommon", "Rare", "Epic", "Legendary"]
const SLOT_NAMES := ["Weapon", "Head", "Chest", "Hands", "Legs", "Boots"]
const STAT_NAMES := {
	StatBlock.Stat.HEALTH: "Health",
	StatBlock.Stat.ATTACK: "Attack",
	StatBlock.Stat.DEFENSE: "Defense",
	StatBlock.Stat.CRIT_CHANCE: "Crit Chance",
	StatBlock.Stat.CRIT_DAMAGE: "Crit Damage",
	StatBlock.Stat.ATTACK_SPEED: "Attack Speed",
	StatBlock.Stat.EFFECT_CHANCE: "Effect Chance",
	StatBlock.Stat.STRENGTH: "Strength",
	StatBlock.Stat.INTELLIGENCE: "Intelligence",
	StatBlock.Stat.AGILITY: "Agility",
}
const PERCENT_STATS := [
		StatBlock.Stat.CRIT_CHANCE, 
		StatBlock.Stat.CRIT_DAMAGE, 
		StatBlock.Stat.ATTACK_SPEED,
		StatBlock.Stat.EFFECT_CHANCE,
	]

var slot: Slot
var rarity: Rarity
var item_level: int = 1
var has_main: bool = false          # only weapons have a main stat now
var main_stat: StatBlock.Stat
var main_value: float
var substats: Array = []    # each: { "stat": int, "value": float, "pct": bool }


static func roll(p_slot: Slot, p_rarity: Rarity, p_level: int,
		p_weapon_stat: StatBlock.Stat = StatBlock.Stat.STRENGTH) -> GearItem:
	var item := GearItem.new()
	item.slot = p_slot
	item.rarity = p_rarity
	item.item_level = p_level
	var level_mult: float = 1.0 + 0.1 * (p_level - 1)
	var rarity_mult: float = MAIN_MULT[p_rarity]
	
	if p_slot == Slot.WEAPON:
		item.has_main = true
		item.main_stat = p_weapon_stat   # sword = STR, staff = INT, bow = AGI
		item.main_value = WEAPON_MAIN_BASE * level_mult * rarity_mult
	
	var pool: Array = SUBSTAT_POOL.duplicate()
	pool.shuffle()
	var count: int = mini(int(p_rarity) + 1, pool.size())
	for i in count:
		var entry: Array = pool[i]
		item.substats.append({
			"stat": entry[0],
			"value": entry[1] * level_mult * rarity_mult * randf_range(0.8, 1.2),
			"pct": entry[2],
		})
	return item


func apply_to(stats: StatBlock, source: StringName) -> void:
	if has_main:
		stats.add_modifier(source, main_stat, main_value)
	for s in substats:
		if s["pct"]:
			stats.add_modifier(source, s["stat"], 0.0, s["value"])
		else:
			stats.add_modifier(source, s["stat"], s["value"], 0.0)


func to_dict() -> Dictionary:
	return {
		"slot": slot,
		"rarity": rarity,
		"item_level": item_level,
		"has_main": has_main,
		"main_stat": main_stat,
		"main_value": main_value,
		"substats": substats,
	}


static func from_dict(d: Dictionary) -> GearItem:
	var item := GearItem.new()
	item.slot = int(d.get("slot", 0)) as Slot
	item.rarity = int(d.get("rarity", 0)) as Rarity
	item.item_level = int(d.get("item_level", 1))
	item.has_main = bool(d.get("has_main", false))
	item.main_stat = int(d.get("main_stat", 0)) as StatBlock.Stat
	item.main_value = float(d.get("main_value", 0.0))
	for s in d.get("substats", []):
		item.substats.append({
			"stat": int(s["stat"]),
			"value": float(s["value"]),
			"pct": bool(s["pct"]),
		})
	return item


static func format_stat(stat: int, value: float, pct: bool) -> String:
	if pct or stat in PERCENT_STATS:
		return "+%s%% %s" % [snappedf(value * 100.0, 0.1), STAT_NAMES[stat]]
	return "+%s %s" % [snappedf(value, 0.1), STAT_NAMES[stat]]


func describe() -> String:
	var lines: PackedStringArray = ["%s %s (iLv %d)" % [RARITY_NAMES[rarity], SLOT_NAMES[slot], item_level]]
	if has_main:
		lines.append(format_stat(main_stat, main_value, false))
	for s in substats:
		lines.append(format_stat(s["stat"], s["value"], s["pct"]))
	return "\n".join(lines)
