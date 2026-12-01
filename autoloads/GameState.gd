extends Node

signal currency_changed(new_amount: float)
signal party_changed
signal progress_changed(hero_id: StringName)
signal inventory_changed

const MAX_PARTY_SIZE := 4
const STAGES_PER_CHAPTER := 10

var roster: Array[HeroData] = [] # every hero the player owns
var party: Array[HeroData] = [] # selected heroes, index 0 = front
var currency: float = 0.0
var income_per_second: float = 1.0
var is_scrolling: bool = true
var in_combat: bool = false
var hero_db: Dictionary = {}                 # StringName -> HeroData
var progress: Dictionary = {}                # StringName -> HeroProgress
var inventory: Array[GearItem] = []
var chapter: int = 1
var stage: int = 1


func _ready() -> void:
	_load_hero_db()
	print("hero_db keys: ", hero_db.keys())
	var ids: Array[StringName] = [&"knight", &"archer"]
	roster.clear()
	for id in ids:
		if hero_db.has(id):
			roster.append(hero_db[id])
		else:
			push_error("Missing hero '%s'. Keys: %s" % [id, hero_db.keys()])
	party = roster.duplicate()


func _process(delta: float) -> void:
	add_currency(income_per_second * delta)


func _load_hero_db() -> void:
	for file in DirAccess.get_files_at("res://data/heroes"):
		# Exported builds list resources as "name.tres.remap"
		var clean: String = file.trim_suffix(".remap")
		if not clean.ends_with(".tres"):
			continue
		var hd := load("res://data/heroes/" + clean) as HeroData
		if hd != null:
			hero_db[hd.id] = hd


func get_progress(id: StringName) -> HeroProgress:
	if not progress.has(id):
		var p := HeroProgress.new()
		p.hero_id = id
		progress[id] = p
	return progress[id]


# --- Gear ---
func add_to_inventory(item: GearItem) -> void:
	inventory.append(item)
	inventory_changed.emit()


func can_equip(id: StringName, item: GearItem) -> bool:
	var hd: HeroData = hero_db.get(id)
	if hd == null:
		return false
	return item.slot != GearItem.Slot.WEAPON or item.main_stat == hd.primary_stat


# Equips an item from the inventory; the previously equipped piece goes back to the inventory.
func equip_item(id: StringName, item: GearItem) -> bool:
	if not can_equip(id, item) or not inventory.has(item):
		return false
	var p: HeroProgress = get_progress(id)
	inventory.erase(item)
	if p.equipment.has(item.slot):
		inventory.append(p.equipment[item.slot])
	p.equipment[item.slot] = item
	inventory_changed.emit()
	progress_changed.emit(id)
	return true


func unequip_slot(id: StringName, slot: GearItem.Slot) -> void:
	var p: HeroProgress = get_progress(id)
	if p.equipment.has(slot):
		inventory.append(p.equipment[slot])
		p.equipment.erase(slot)
		inventory_changed.emit()
		progress_changed.emit(id)


# --- Leveling ---
func level_up_cost(id: StringName) -> float:
	return floorf(10.0 * pow(1.15, get_progress(id).level - 1))


func level_up(id: StringName) -> bool:
	var cost: float = level_up_cost(id)
	if currency < cost:
		return false
	currency -= cost
	currency_changed.emit(currency)
	get_progress(id).level += 1
	progress_changed.emit(id)
	return true


func set_party(new_party: Array[HeroData]) -> void:
	party = new_party.slice(0, MAX_PARTY_SIZE)
	party_changed.emit()


func add_currency(amount: float) -> void:
	currency += amount
	currency_changed.emit(currency)


func get_stage_data() -> StageData:
	var path := "res://data/stages/stage_%d_%d.tres" % [chapter, stage]
	if ResourceLoader.exists(path):
		return load(path) as StageData
	push_warning("Missing %s, falling back to stage 1-1" % path)
	return load("res://data/stages/stage_1_1.tres") as StageData


func advance_stage() -> void:
	stage += 1
	if stage > STAGES_PER_CHAPTER:
		stage = 1
		chapter += 1
