class_name GearItem
extends RefCounted

enum Slot { WEAPON, HEAD, CHEST, HANDS, LEGS, BOOTS }
enum Rarity { COMMON, UNCOMMON, RARE, EPIC, LEGENDARY, IRIDESCENT, UNIQUE }

# Indexed by rarity. Only Common and Uncommon are tuned; higher ones reuse Uncommon for now.
const MAIN_VALUES := [
	{ "primary": 2.0, StatBlock.Stat.ATTACK: 1.0, StatBlock.Stat.HEALTH: 4.0, StatBlock.Stat.DEFENSE: 1.0 },
	{ "primary": 3.0, StatBlock.Stat.ATTACK: 2.0, StatBlock.Stat.HEALTH: 7.0, StatBlock.Stat.DEFENSE: 2.0 },
]

# One option is picked per item. The weapon also gets its primary stat.
const MAIN_OPTIONS := {
	Slot.WEAPON: [StatBlock.Stat.ATTACK],
	Slot.HEAD: [StatBlock.Stat.HEALTH],
	Slot.CHEST: [StatBlock.Stat.HEALTH],
	Slot.HANDS: [StatBlock.Stat.HEALTH, StatBlock.Stat.ATTACK],
	Slot.LEGS: [StatBlock.Stat.DEFENSE],
	Slot.BOOTS: [StatBlock.Stat.DEFENSE],
}

# [stat, common range, uncommon range]
const SUBSTAT_POOL := [
	[StatBlock.Stat.HEALTH, Vector2(1, 2), Vector2(2, 3)],
	[StatBlock.Stat.DEFENSE, Vector2(1, 1), Vector2(1, 2)],
	[StatBlock.Stat.CRIT_CHANCE, Vector2(0.01, 0.02), Vector2(0.02, 0.03)],
	[StatBlock.Stat.CRIT_DAMAGE, Vector2(0.05, 0.08), Vector2(0.08, 0.12)],
	[StatBlock.Stat.ATTACK_SPEED, Vector2(0.02, 0.04), Vector2(0.04, 0.06)],
	[StatBlock.Stat.EFFECT_CHANCE, Vector2(0.02, 0.03), Vector2(0.03, 0.05)],
]
const SUBSTAT_COUNT := [1, 1, 1, 1, 1, 1, 1]

const RARITY_NAMES := ["Common", "Uncommon", "Rare", "Epic", "Legendary", "Iridescent", "Unique"]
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
var base_id: StringName = &""
var rarity: Rarity
var item_level: int = 1
var main_stat: StatBlock.Stat    # weapons: the primary stat, used by can_equip()
var mains: Array = []            # each: { "stat": int, "value": float }
var substats: Array = []         # each: { "stat": int, "value": float, "pct": bool }


static func roll(p_slot: Slot, p_rarity: Rarity, p_level: int,
		p_weapon_stat: StatBlock.Stat = StatBlock.Stat.STRENGTH) -> GearItem:
	var item := GearItem.new()
	item.slot = p_slot
	item.rarity = p_rarity
	item.item_level = p_level

	var values: Dictionary = MAIN_VALUES[mini(p_rarity, MAIN_VALUES.size() - 1)]
	var line: int = MAIN_OPTIONS[p_slot].pick_random()
	item.mains.append({ "stat": line, "value": values[line] })
	if p_slot == Slot.WEAPON:
		item.main_stat = p_weapon_stat
		item.mains.append({ "stat": p_weapon_stat, "value": values["primary"] })

	var pool: Array = SUBSTAT_POOL.duplicate()
	pool.shuffle()
	for i in SUBSTAT_COUNT[p_rarity]:
		var entry: Array = pool[i]
		var span: Vector2 = entry[1] if p_rarity == Rarity.COMMON else entry[2]
		var value: float = randf_range(span.x, span.y)
		if entry[0] == StatBlock.Stat.HEALTH or entry[0] == StatBlock.Stat.DEFENSE:
			value = roundf(value)
		item.substats.append({ "stat": entry[0], "value": value, "pct": false })
	return item


func apply_to(stats: StatBlock, source: StringName) -> void:
	for line in mains + substats:
		stats.add_modifier(source, line["stat"], line["value"])


func to_dict() -> Dictionary:
	return {
		"slot": slot,
		"base_id": str(base_id),
		"rarity": rarity,
		"item_level": item_level,
		"mains": mains,
		"main_stat": main_stat,
		"substats": substats,
	}


static func from_dict(d: Dictionary) -> GearItem:
	var item := GearItem.new()
	item.slot = int(d.get("slot", 0)) as Slot
	item.base_id = StringName(d.get("base_id", ""))
	item.rarity = int(d.get("rarity", 0)) as Rarity
	item.item_level = int(d.get("item_level", 1))
	item.main_stat = int(d.get("main_stat", 0)) as StatBlock.Stat
	
	for m in d.get("mains", []):
		item.mains.append({ "stat": int(m["stat"]), "value": float(m["value"]) })
	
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


func base() -> GearBaseData:
	return GameState.gear_db.get(base_id)


func icon() -> Texture2D:
	var b := base()
	return b.icon if b != null else null


func display_name() -> String:
	var b := base()
	return b.display_name if b != null else SLOT_NAMES[slot]


func custom_name() -> String:
	var b := base()
	return b.display_name if b != null else ""


func set_id() -> StringName:
	var b := base()
	return b.set_id if b != null else &""


func describe() -> String:
	var lines: PackedStringArray = ["%s %s" % [RARITY_NAMES[rarity], display_name()]]
	for m in mains:
		lines.append(format_stat(m["stat"], m["value"], false))
	lines.append("--")
	for s in substats:
		lines.append(format_stat(s["stat"], s["value"], s["pct"]))
	return "\n".join(lines)
