class_name HeroProgress
extends RefCounted

var hero_id: StringName
var level: int = 1
var equipment: Dictionary = {}   # GearItem.Slot -> GearItem


func to_dict() -> Dictionary:
	var gear: Dictionary = {}
	for slot in equipment:
		gear[str(slot)] = (equipment[slot] as GearItem).to_dict()
	return {"level": level, "equipment": gear}


static func from_dict(id: StringName, d: Dictionary) -> HeroProgress:
	var p := HeroProgress.new()
	p.hero_id = id
	p.level = maxi(1, int(d.get("level", 1)))
	var gear: Dictionary = d.get("equipment", {})
	for key in gear:
		var item := GearItem.from_dict(gear[key])
		p.equipment[item.slot] = item
	return p
