extends Node

signal currency_changed(new_amount: float)
signal party_changed
signal progress_changed(hero_id: StringName)
signal inventory_changed
signal stage_changed
signal stage_travel
signal roster_changed
signal gold_earned(amount: float, world_pos: Vector2)
signal wallet_changed
signal xp_changed(hero_id: StringName)
signal chest_opened(chest_id: StringName, result: Dictionary)
signal hud_theme_changed

enum BuyState { OWNED, BUYABLE, TOO_POOR, DLC_LOCKED, REWARD_LOCKED }

const DEV_UNLOCK_ALL := false   # testing only: set false for real play
const DEV_UNLOCK_THEMES := true 

const MAX_CHAPTER := 5
const MAX_LEVEL := 100
const XP_BASE := 50.0
const XP_GROWTH := 1.35
const MAX_PARTY_SIZE := 4
const STAGES_PER_CHAPTER := 10
const REMOVE_COOLDOWN := 5.0
const INVENTORY_CAPACITY := 60

var roster: Array[HeroData] = [] # every hero the player owns
var party: Array[HeroData] = [] # selected heroes, index 0 = front
var currency: float = 0.0
var income_per_second: float = 0.0
var is_scrolling: bool = true
var in_combat: bool = false
var hero_db: Dictionary = {}                 # StringName -> HeroData
var progress: Dictionary = {}                # StringName -> HeroProgress
var chest_db: Dictionary = {}
var gear_db: Dictionary = {}
var gear_set_db: Dictionary = {}

var inventory: Array[GearItem] = []
var chapter: int = 1
var stage: int = 1
var best_chapter: int = 1    # furthest stage reached
var best_stage: int = 1
var auto_advance: bool = true
var _removed_at: Dictionary = {}
var gold_find: float = 0.0   # fractional bonus, e.g. 0.1 = +10%, fed by upgrades/gear later
var wallet: Dictionary = {}

var starter_hero_id: StringName = &""
var starter_weapon_chest_claimed: bool = false

var hud_theme_id: StringName = &"classic"
var owned_hud_themes: Array[StringName] = [&"classic"]


func _ready() -> void:
	_load_hero_db()
	_load_chest_db()
	_load_gear_db()
	_load_gear_set_db()
	_apply_dev_unlock()


# Puts all per-save state back to a brand new game.
# hero_db and chest_db are game data, so they stay loaded.
func reset_game() -> void:
	roster.clear()
	party.clear()
	progress.clear()
	inventory.clear()
	wallet.clear()
	_removed_at.clear()
	
	currency = 0.0
	income_per_second = 0.0
	gold_find = 0.0
	is_scrolling = true
	in_combat = false
	
	chapter = 1
	stage = 1
	best_chapter = 1
	best_stage = 1
	auto_advance = true
	
	starter_hero_id = &""
	starter_weapon_chest_claimed = false
	
	_apply_dev_unlock()


func _apply_dev_unlock() -> void:
	if not DEV_UNLOCK_ALL:
		return
	for hd in all_heroes_sorted():
		roster.append(hd)
	party = roster.slice(0, MAX_PARTY_SIZE)


func _process(delta: float) -> void:
	if income_per_second > 0.0:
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


func all_heroes_sorted() -> Array[HeroData]:
	var out: Array[HeroData] = []
	for hd in hero_db.values():
		out.append(hd)
	out.sort_custom(func(a: HeroData, b: HeroData): return a.sort_order < b.sort_order)
	return out


func _load_chest_db() -> void:
	for file in DirAccess.get_files_at("res://data/chests"):
		var clean: String = file.trim_suffix(".remap")   # exported builds, same as heroes
		if not clean.ends_with(".tres"):
			continue
		var cd := load("res://data/chests/" + clean) as ChestData
		if cd != null:
			chest_db[cd.id] = cd


func _load_gear_db() -> void:
	for file in DirAccess.get_files_at("res://data/gear"):
		var clean: String = file.trim_suffix(".remap")
		if not clean.ends_with(".tres"):
			continue
		var gd := load("res://data/gear/" + clean) as GearBaseData
		if gd != null:
			gear_db[gd.id] = gd


func _load_gear_set_db() -> void:
	for file in DirAccess.get_files_at("res://data/gearSets"):
		var clean: String = file.trim_suffix(".remap")
		if not clean.ends_with(".tres"):
			continue
		var data := load("res://data/gearSets/" + clean) as GearSetData
		if data != null:
			gear_set_db[data.id] = data


# preview: count as if this item were equipped
func count_set_pieces(equipment: Dictionary, set_id: StringName, preview: GearItem = null) -> int:
	var worn := equipment.duplicate()
	if preview != null:
		worn[preview.slot] = preview
	var count := 0
	for item: GearItem in worn.values():
		if item.set_id() == set_id:
			count += 1
	return count


func apply_set_bonuses(stats: StatBlock, equipment: Dictionary) -> void:
	for id: StringName in gear_set_db:
		var data: GearSetData = gear_set_db[id]
		for bonus in data.active_bonuses(count_set_pieces(equipment, id)):
			stats.add_modifier(&"set_bonus", bonus.stat, bonus.flat, bonus.percent)


func all_chests_sorted() -> Array[ChestData]:
	var out: Array[ChestData] = []
	for cd in chest_db.values():
		out.append(cd)
	out.sort_custom(func(a: ChestData, b: ChestData): return a.sort_order < b.sort_order)
	return out


func is_dlc_entitled(_dlc_id: StringName) -> bool:
	return false   # later: ask Steam (GodotSteam) whether the DLC is owned


func buy_state(hd: HeroData) -> BuyState:
	if roster.has(hd):
		return BuyState.OWNED
	match hd.unlock:
		HeroData.Unlock.DLC:
			return BuyState.BUYABLE if is_dlc_entitled(hd.dlc_id) else BuyState.DLC_LOCKED
		HeroData.Unlock.REWARD:
			return BuyState.REWARD_LOCKED
		_:
			return BuyState.BUYABLE if currency >= hd.cost else BuyState.TOO_POOR


func buy_hero(hd: HeroData) -> bool:
	if buy_state(hd) != BuyState.BUYABLE:
		return false
	if hd.unlock == HeroData.Unlock.GOLD or hd.unlock == HeroData.Unlock.STARTER:
		currency -= hd.cost
		currency_changed.emit(currency)
	unlock_hero(hd.id)
	return true


func choose_starter(hd: HeroData) -> void:
	starter_hero_id = hd.id
	starter_weapon_chest_claimed = false
	
	roster = [hd]
	roster_changed.emit()
	set_party([hd])


func get_progress(id: StringName) -> HeroProgress:
	if not progress.has(id):
		var p := HeroProgress.new()
		p.hero_id = id
		progress[id] = p
	return progress[id]


# --- Gear ---
# Rolls stats, then picks which piece of gear it is.
func roll_gear(slot: GearItem.Slot, rarity: GearItem.Rarity, item_level: int,
		weapon_stat: StatBlock.Stat = StatBlock.Stat.STRENGTH,
		for_hero: StringName = &"") -> GearItem:
	var item := GearItem.roll(slot, rarity, item_level, weapon_stat)
	var base := _pick_gear_base(slot, rarity, weapon_stat, for_hero)
	if base != null:
		item.base_id = base.id
	return item


func _pick_gear_base(slot: GearItem.Slot, rarity: GearItem.Rarity,
		weapon_stat: StatBlock.Stat, for_hero: StringName) -> GearBaseData:
	var options: Array[GearBaseData] = []
	var total := 0.0
	for b: GearBaseData in gear_db.values():
		if b.slot != slot or b.rarity != rarity or b.drop_weight <= 0.0:
			continue
		if slot == GearItem.Slot.WEAPON:
			if b.weapon_stat != weapon_stat:
				continue
			if for_hero != &"":
				if b.hero_id != for_hero:
					continue
			elif b.hero_id != &"" and not roster.any(func(h: HeroData): return h.id == b.hero_id):
				continue
		options.append(b)
		total += b.drop_weight
	if options.is_empty():
		return null
	var pick := randf() * total
	for b in options:
		pick -= b.drop_weight
		if pick <= 0.0:
			return b
	return options.back()


func add_to_inventory(item: GearItem) -> bool:
	if inventory_full():
		return false   # caller decides what to do (auto-sell, drop, etc.)
	inventory.append(item)
	inventory_changed.emit()
	return true


func inventory_full() -> bool:
	return inventory.size() >= INVENTORY_CAPACITY


func can_equip(id: StringName, item: GearItem) -> bool:
	var hd: HeroData = hero_db.get(id)
	if hd == null:
		return false
	
	var base := item.base()
	if base != null and base.hero_id != &"" and base.hero_id != id:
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
	if inventory_full():
		return
	
	var p: HeroProgress = get_progress(id)
	if p.equipment.has(slot):
		inventory.append(p.equipment[slot])
		p.equipment.erase(slot)
		inventory_changed.emit()
		progress_changed.emit(id)


# --- Leveling ---
func xp_to_next(level: int) -> float:
	return floorf(XP_BASE * pow(XP_GROWTH, level - 1))


# Every hero in the party gets the full amount.
func award_xp(amount: float) -> void:
	for hd in party:
		_give_xp(hd.id, amount)


func _give_xp(id: StringName, amount: float) -> void:
	var p: HeroProgress = get_progress(id)
	if p.level >= MAX_LEVEL:
		return
	p.xp += amount
	var leveled := false
	while p.level < MAX_LEVEL and p.xp >= xp_to_next(p.level):
		p.xp -= xp_to_next(p.level)
		p.level += 1
		leveled = true
	if leveled:
		progress_changed.emit(id)   # heroes re-apply stats, HUD refreshes
	else:
		xp_changed.emit(id)


func ability_unlocked(hero_id: StringName, ability: AbilityData) -> bool:
	var lvl: int = get_progress(hero_id).level
	return lvl >= ability.unlock_level


func ability_rank(hero_id: StringName, ability: AbilityData) -> int:
	var lvl: int = get_progress(hero_id).level
	var rank := 0
	for i in ability.rank_levels.size():
		if lvl >= ability.rank_levels[i]:
			rank = i + 1
	return mini(rank, ability.max_level)


func choose_augment(hero_id: StringName, data: AbilityData, aug: AbilityAugment) -> bool:
	var p: HeroProgress = get_progress(hero_id)
	if ability_rank(hero_id, data) < aug.required_level:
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
		roster_changed.emit()


func add_currency(amount: float) -> void:
	currency += amount
	currency_changed.emit(currency)


func award_gold(amount: float, world_pos: Vector2 = Vector2.ZERO) -> float:
	add_currency(amount)
	gold_earned.emit(amount, world_pos)
	return amount


func get_wallet(id: StringName) -> int:
	return int(wallet.get(id, 0))


func add_wallet(id: StringName, amount: int) -> void:
	wallet[id] = maxi(0, get_wallet(id) + amount)
	wallet_changed.emit()


func _award_stage_chest() -> void:
	var sd: StageData = get_stage_data()
	if sd.chest_id == &"" or randf() > sd.chest_chance:
		return
	award_chest(sd.chest_id)


func award_chest(id: StringName, count: int = 1) -> void:
	if not chest_db.has(id):
		push_warning("Unknown chest id: %s" % id)
		return
	add_wallet(id, count)


# Returns {} if nothing happened, {"error": text} if blocked, otherwise the rewards.
func open_chest(id: StringName) -> Dictionary:
	var cd: ChestData = chest_db.get(id)
	if cd == null or get_wallet(id) <= 0:
		return {}
	
	if INVENTORY_CAPACITY - inventory.size() < cd.gear_count:
		return {"error": "BAG FULL"}
	
	var starter_hero: HeroData = hero_db.get(starter_hero_id)
	var give_starter_weapon := (
		not starter_weapon_chest_claimed
		and starter_hero != null
	)
	
	add_wallet(id, -1)
	
	# Gear: item level follows the furthest stage reached.
	var item_level: int = maxi(
		1,
		stage_index(best_chapter, best_stage)
	)
	
	var gear: Array[GearItem] = []
	
	for i in cd.gear_count:
		var item: GearItem
		
		if i == 0 and give_starter_weapon:
			# Guaranteed Common weapon matching the starter hero.
			item = roll_gear(
				GearItem.Slot.WEAPON,
				GearItem.Rarity.COMMON,
				item_level,
				starter_hero.primary_stat,
				starter_hero.id
			)
			starter_weapon_chest_claimed = true
		else:
			# All subsequent gear remains random.
			var slot := GearItem.Slot.values().pick_random() as GearItem.Slot
			item = roll_gear(
				slot,
				cd.roll_rarity(item_level),
				item_level,
				_roll_weapon_stat()
			)
		
		inventory.append(item)
		gear.append(item)
	
	inventory_changed.emit()
	
	# Gold reward
	var gold: float = award_gold(
		cd.gold_base * (1.0 + 0.2 * (item_level - 1))
	)
	
	# Key reward
	var key_count := 0
	if randf() < cd.key_chance:
		key_count = 1
		add_wallet(&"keys", key_count)
	
	var result := {
		"gear": gear,
		"gold": gold,
		"key_count": key_count
	}
	
	chest_opened.emit(id, result)
	return result


# Weapons only roll a stat that some owned hero can use (see can_equip)
func _roll_weapon_stat() -> StatBlock.Stat:
	var stats: Array = []
	for hd in roster:
		if not stats.has(hd.primary_stat):
			stats.append(hd.primary_stat)
	if stats.is_empty():
		stats = [StatBlock.Stat.STRENGTH, StatBlock.Stat.INTELLIGENCE, StatBlock.Stat.AGILITY]
	return stats.pick_random()


func get_stage_data() -> StageData:
	var path := "res://data/stages/stage_%d_%d.tres" % [chapter, stage]
	if ResourceLoader.exists(path):
		return load(path) as StageData
	push_warning("Missing %s, falling back to stage 1-1" % path)
	return load("res://data/stages/stage_1_1.tres") as StageData


func advance_stage() -> void:
	if stage_index(chapter, stage) >= MAX_CHAPTER * STAGES_PER_CHAPTER:
		return
	stage += 1
	if stage > STAGES_PER_CHAPTER:
		stage = 1
		chapter += 1


func stage_index(c: int, s: int) -> int:
	return (c - 1) * STAGES_PER_CHAPTER + s


func is_boss_stage() -> bool:
	return stage == STAGES_PER_CHAPTER


func complete_stage() -> void:
	_award_stage_chest() 
	if auto_advance:
		advance_stage()
	if stage_index(chapter, stage) > stage_index(best_chapter, best_stage):
		best_chapter = chapter
		best_stage = stage
	stage_changed.emit()


func travel_to(c: int, s: int) -> void:
	chapter = c
	stage = s
	# Replaying an earlier stage means farming; the frontier advances normally
	auto_advance = stage_index(c, s) >= stage_index(best_chapter, best_stage)
	stage_changed.emit()
	stage_travel.emit()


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


func stop_push() -> void:
	if not auto_advance:
		return
	auto_advance = false
	stage_changed.emit()


func readd_cooldown_left(hd: HeroData) -> float:
	if not _removed_at.has(hd.id):
		return 0.0
	return maxf(0.0, REMOVE_COOLDOWN - (_now() - float(_removed_at[hd.id])))


func node_pick(hero_id: StringName, ability_id: StringName, rank: int) -> Dictionary:
	return get_progress(hero_id).nodes.get(ability_id, {}).get(rank, {})


func choose_node(hero_id: StringName, ability: AbilityData, node: AbilityNode) -> bool:
	if not ability_unlocked(hero_id, ability) or ability_rank(hero_id, ability) < node.rank:
		return false
	var pick := node_pick(hero_id, ability.id, node.rank)
	if not pick.is_empty() and ability.find_node(pick["id"]) != null:
		if pick["id"] == node.id or pick["level"] > 1:
			return false   # already chosen, or bits already spent
	var p := get_progress(hero_id)
	if not p.nodes.has(ability.id):
		p.nodes[ability.id] = {}
	p.nodes[ability.id][node.rank] = {"id": node.id, "level": 1}
	progress_changed.emit(hero_id)
	return true


func upgrade_node(hero_id: StringName, ability: AbilityData, rank: int) -> bool:
	var pick := node_pick(hero_id, ability.id, rank)
	if pick.is_empty():
		return false
	var node := ability.find_node(pick["id"])
	if node == null:
		return false
	var cost: int = node.upgrade_cost(pick["level"])
	if cost < 0 or currency < cost:
		return false
	currency -= cost
	pick["level"] += 1   # dictionaries are references, so this updates progress
	currency_changed.emit(currency)
	progress_changed.emit(hero_id)
	return true


func select_hud_theme(t: HudThemeData) -> bool:
	if not DEV_UNLOCK_THEMES and not owned_hud_themes.has(t.id):
		if stage_index(best_chapter, best_stage) < t.required_stage or currency < t.cost:
			return false
		currency -= t.cost
		owned_hud_themes.append(t.id)
		currency_changed.emit(currency)
	hud_theme_id = t.id
	hud_theme_changed.emit()
	return true
