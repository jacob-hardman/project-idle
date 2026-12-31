@tool
extends EditorScript
## Run with File > Run (Ctrl+Shift+X, Cmd+Shift+X on macOS).
## Rewrites every piece and set listed here, but keeps icons you've already assigned.

const GEAR_DIR := "res://data/gear"
const SET_DIR := "res://data/gearSets"
const S := StatBlock.Stat
const R := GearItem.Rarity

# Order matches GearItem.Slot: HEAD, CHEST, HANDS, LEGS, BOOTS
const ARMOR_SLOTS := ["head", "chest", "hands", "legs", "boots"]
const PIECES := {
	"ranger": ["Mask", "Cloak", "Gloves", "Pants", "Boots"],
	"warrior": ["Helm", "Plate", "Gloves", "Greaves", "Boots"],
	"mage": ["Hat", "Robe", "Gloves", "Trousers", "Boots"],
	"cleric": ["Hood", "Vestment", "Gloves", "Leggings", "Boots"],
}

# [set id, prefix, class, rarity, bonuses: [pieces, stat, flat]]
const SETS := [
	["tattered_ranger", "Tattered", "ranger", R.COMMON, [
		[3, S.CRIT_DAMAGE, 0.02], [5, S.CRIT_DAMAGE, 0.035]]],
	["rusted_warrior", "Rusted", "warrior", R.COMMON, [
		[3, S.HEALTH, 2.0], [5, S.HEALTH, 4.0]]],
	["frayed_mage", "Frayed", "mage", R.COMMON, [
		[3, S.EFFECT_CHANCE, 0.01], [5, S.EFFECT_CHANCE, 0.02]]],
	["worn_cleric", "Worn", "cleric", R.COMMON, [
		[3, S.DEFENSE, 0.5], [5, S.DEFENSE, 1.0]]],
	["mended_ranger", "Mended", "ranger", R.UNCOMMON, [
		[3, S.CRIT_DAMAGE, 0.04], [5, S.CRIT_DAMAGE, 0.07], [5, S.ATTACK_SPEED, 0.02]]],
	["tempered_warrior", "Tempered", "warrior", R.UNCOMMON, [
		[3, S.HEALTH, 4.0], [5, S.HEALTH, 8.0], [5, S.DEFENSE, 1.0]]],
	["woven_mage", "Woven", "mage", R.UNCOMMON, [
		[3, S.EFFECT_CHANCE, 0.02], [5, S.EFFECT_CHANCE, 0.035], [5, S.INTELLIGENCE, 1.0]]],
	["blessed_cleric", "Blessed", "cleric", R.UNCOMMON, [
		[3, S.DEFENSE, 1.0], [5, S.DEFENSE, 2.0], [5, S.HEALTH, 3.0]]],
]

# [id, name, rarity, stat, hero id]
const WEAPONS := [
	["frayed_shortbow", "Frayed Shortbow", R.COMMON, S.AGILITY, "archer"],
	["rusted_sword", "Rusted Sword", R.COMMON, S.STRENGTH, "warrior"],
	["cracked_staff", "Cracked Staff", R.COMMON, S.INTELLIGENCE, "mage"],
	["worn_mace", "Worn Mace", R.COMMON, S.INTELLIGENCE, "cleric"],
	["mended_longbow", "Mended Longbow", R.UNCOMMON, S.AGILITY, "archer"],
	["tempered_sword", "Tempered Sword", R.UNCOMMON, S.STRENGTH, "warrior"],
	["carved_staff", "Carved Staff", R.UNCOMMON, S.INTELLIGENCE, "mage"],
	["blessed_hammer", "Blessed Hammer", R.UNCOMMON, S.INTELLIGENCE, "cleric"],
]


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(GEAR_DIR)
	DirAccess.make_dir_recursive_absolute(SET_DIR)
	
	for row in SETS:
		_save_set(row)
		for i in ARMOR_SLOTS.size():
			var id: String = "%s_%s" % [row[0], ARMOR_SLOTS[i]]
			if id == "tattered_ranger_chest":
				id = "ranger_cloak"   # keeps your existing art and dropped items
			var piece := _open_piece(id)
			piece.display_name = "%s %s %s" % [row[1], row[2].capitalize(), PIECES[row[2]][i]]
			piece.slot = (i + 1) as GearItem.Slot   # HEAD is 1
			piece.rarity = row[3]
			piece.set_id = StringName(row[0])
			_save(piece, "%s/%s.tres" % [GEAR_DIR, id])
	
	for row in WEAPONS:
		var weapon := _open_piece(row[0])
		weapon.display_name = row[1]
		weapon.slot = GearItem.Slot.WEAPON
		weapon.rarity = row[2]
		weapon.weapon_stat = row[3]
		weapon.hero_id = StringName(row[4])
		_save(weapon, "%s/%s.tres" % [GEAR_DIR, row[0]])
	
	EditorInterface.get_resource_filesystem().scan()
	print("Gear generated: %d sets, %d weapons" % [SETS.size(), WEAPONS.size()])


func _open_piece(id: String) -> GearBaseData:
	var path := "%s/%s.tres" % [GEAR_DIR, id]
	var piece: GearBaseData = null
	if ResourceLoader.exists(path):
		piece = load(path) as GearBaseData
	if piece == null:
		piece = GearBaseData.new()
	piece.id = StringName(id)
	return piece


func _save_set(row: Array) -> void:
	var data := GearSetData.new()
	data.id = StringName(row[0])
	data.display_name = "%s %s" % [row[1], row[2].capitalize()]
	var list: Array[GearSetBonus] = []
	for b in row[4]:
		var bonus := GearSetBonus.new()
		bonus.pieces = b[0]
		bonus.stat = b[1]
		bonus.flat = b[2]
		list.append(bonus)
	data.bonuses = list
	_save(data, "%s/%s.tres" % [SET_DIR, row[0]])


func _save(res: Resource, path: String) -> void:
	var err := ResourceSaver.save(res, path)
	if err != OK:
		push_error("Could not save %s (error %d)" % [path, err])
