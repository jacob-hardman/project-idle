extends Node

signal currency_changed(new_amount: float)
signal party_changed
signal progress_changed(hero_id: StringName)
signal inventory_changed
signal stage_changed

const MAX_PARTY_SIZE := 4
const STAGES_PER_CHAPTER := 10
const REMOVE_COOLDOWN := 5.0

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
var best_chapter: int = 1    # furthest stage reached
var best_stage: int = 1
var auto_advance: bool = true
var _removed_at: Dictionary = {}


func _ready() -> void:
	_load_hero_db()
	print("hero_db keys: ", hero_db.keys())
	var ids: Array[StringName] = [&"cleric", &"mage"]
	roster.clear()
	for id in ids:
		if hero_db.has(id):
			roster.append(hero_db[id])
		else:
			push_error("Missing hero '%s'. Keys: %s" % [id, hero_db.keys()])
	party = roster.duplicate()


func _process(delta: float) -> void:
	add_currency(income_per_second * delta)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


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


func ability_rank_cost(hero_id: StringName, ability_id: StringName) -> float:
	return floorf(25.0 * pow(1.35, get_progress(hero_id).get_ability_level(ability_id) - 1))


func upgrade_ability(hero_id: StringName, data: AbilityData) -> bool:
	var p: HeroProgress = get_progress(hero_id)
	var rank: int = p.get_ability_level(data.id)
	var cost: float = ability_rank_cost(hero_id, data.id)
	if rank >= data.max_level or currency < cost:
		return false
	currency -= cost
	currency_changed.emit(currency)
	p.ability_levels[data.id] = rank + 1
	progress_changed.emit(hero_id)
	return true


func choose_augment(hero_id: StringName, data: AbilityData, aug: AbilityAugment) -> bool:
	var p: HeroProgress = get_progress(hero_id)
	if p.get_ability_level(data.id) < aug.required_level:
		return false
	var chosen: Array = p.augments.get(data.id, [])
	if chosen.has(aug.id):
		return false
	for other in data.augments:
		if aug.group != &"" and other.group == aug.group and chosen.has(other.id):
			return false   # a sibling is already chosen
	chosen.append(aug.id)
	p.augments[data.id] = chosen
	progress_changed.emit(hero_id)
	return true


func set_party(new_party: Array[HeroData]) -> void:
	party = new_party.slice(0, MAX_PARTY_SIZE)
	party_changed.emit()


func add_to_party(hd: HeroData, index: int = -1) -> bool:
	if party.size() >= MAX_PARTY_SIZE or party.has(hd) or not roster.has(hd):
		return false
	if readd_cooldown_left(hd) > 0.0:
		return false
	if party.size() >= MAX_PARTY_SIZE or party.has(hd) or not roster.has(hd):
		return false
	var np: Array[HeroData] = party.duplicate()
	if index < 0 or index >= np.size():
		np.append(hd)
	else:
		np.insert(index, hd)
	set_party(np)
	return true


func remove_from_party(hd: HeroData) -> bool:
	if party.size() <= 1 or not party.has(hd):
		return false
	_removed_at[hd.id] = _now()
	
	if party.size() <= 1 or not party.has(hd):   # always keep at least one hero
		return false
	var np: Array[HeroData] = party.duplicate()
	np.erase(hd)
	set_party(np)
	return true


# dir -1 = toward the front (index 0), +1 = toward the back
func move_in_party(hd: HeroData, dir: int) -> bool:
	var i: int = party.find(hd)
	var j: int = i + dir
	if i < 0 or j < 0 or j >= party.size():
		return false
	var np: Array[HeroData] = party.duplicate()
	np[i] = party[j]
	np[j] = party[i]
	set_party(np)
	return true


func unlock_hero(id: StringName) -> void:
	var hd: HeroData = hero_db.get(id)
	if hd != null and not roster.has(hd):
		roster.append(hd)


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


func stage_index(c: int, s: int) -> int:
	return (c - 1) * STAGES_PER_CHAPTER + s


func is_boss_stage() -> bool:
	return stage == STAGES_PER_CHAPTER


func complete_stage() -> void:
	if auto_advance:
		advance_stage()
	if stage_index(chapter, stage) > stage_index(best_chapter, best_stage):
		best_chapter = chapter
		best_stage = stage
	stage_changed.emit()


# Called on a party wipe. Never leaves the current chapter.
func fall_back() -> void:
	if auto_advance and stage > 1:
		stage -= 1
		auto_advance = false
	stage_changed.emit()


# Resume pushing: the next clear advances again.
func resume_push() -> void:
	auto_advance = true
	stage_changed.emit()


func readd_cooldown_left(hd: HeroData) -> float:
	if not _removed_at.has(hd.id):
		return 0.0
	return maxf(0.0, REMOVE_COOLDOWN - (_now() - float(_removed_at[hd.id])))
