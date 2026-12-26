class_name HeroProgress
extends RefCounted

var hero_id: StringName
var level: int = 1
var equipment: Dictionary = {}   # GearItem.Slot -> GearItem
var ability_levels: Dictionary = {}   # ability id -> level
var augments: Dictionary = {}         # ability id -> Array of augment ids
var xp: float = 0.0
var nodes: Dictionary = {}   # ability id -> { rank:int -> {"id": StringName, "level": int} }


func to_dict() -> Dictionary:
	var gear: Dictionary = {}
	for slot in equipment:
		gear[str(slot)] = (equipment[slot] as GearItem).to_dict()
	return {
		"level": level, 
		"equipment": gear,
		"ability_levels": ability_levels,
		"augments": augments,
		"xp": xp,
		"nodes": nodes,
	}


static func from_dict(id: StringName, d: Dictionary) -> HeroProgress:
	var p := HeroProgress.new()
	
	p.hero_id = id
	p.level = maxi(1, int(d.get("level", 1)))
	p.xp = float(d.get("xp", 0.0))
	
	var gear: Dictionary = d.get("equipment", {})
	for key in gear:
		var item := GearItem.from_dict(gear[key])
		p.equipment[item.slot] = item
	
	var al: Dictionary = d.get("ability_levels", {})
	for k in al:
		p.ability_levels[StringName(k)] = int(al[k])
	
	var ag: Dictionary = d.get("augments", {})
	for k in ag:
		var ids: Array = []
		for a in ag[k]:
			ids.append(StringName(a))
		p.augments[StringName(k)] = ids
	
	var nd: Dictionary = d.get("nodes", {})
	for ability_id in nd:
		var ranks: Dictionary = {}
		for r in nd[ability_id]:
			var pick: Dictionary = nd[ability_id][r]
			ranks[int(r)] = {"id": StringName(pick["id"]), "level": int(pick["level"])}
		p.nodes[StringName(ability_id)] = ranks
	
	return p


func get_ability_level(id: StringName) -> int:
	return int(ability_levels.get(id, 1))
