extends Node

const SLOT_COUNT := 3
const LEGACY_PATH := "user://save.json"
const SAVE_VERSION := 1
const AUTOSAVE_SECONDS := 30.0

var active_slot := 0 # 0 = in the menu, nothing gets saved


func _ready() -> void:
	var timer := Timer.new()
	timer.wait_time = AUTOSAVE_SECONDS
	timer.autostart = true
	timer.timeout.connect(save_game)
	add_child(timer)
	
	if FileAccess.file_exists(LEGACY_PATH) and not FileAccess.file_exists(slot_path(1)):
		DirAccess.rename_absolute(LEGACY_PATH, slot_path(1))


func save_game() -> void:
	if active_slot == 0: 
		return
	
	var progress_data: Dictionary = {}
	for id in GameState.progress:
		progress_data[str(id)] = (GameState.progress[id] as HeroProgress).to_dict()
	
	var inv: Array = []
	for item in GameState.inventory:
		inv.append(item.to_dict())
	
	var data := {
		"version": SAVE_VERSION,
		"last_saved": Time.get_unix_time_from_system(),
		"currency": GameState.currency,
		"roster": GameState.roster.map(func(h: HeroData): return str(h.id)),
		"party": GameState.party.map(func(h: HeroData): return str(h.id)),
		"progress": progress_data,
		"inventory": inv,
		"chapter": GameState.chapter,
		"stage": GameState.stage,
		"best_chapter": GameState.best_chapter,
		"best_stage": GameState.best_stage,
		"auto_advance": GameState.auto_advance,
		"wallet": GameState.wallet,
		"starter_hero_id": str(GameState.starter_hero_id),
		"starter_weapon_chest_claimed": GameState.starter_weapon_chest_claimed,
		"hud_theme": GameState.hud_theme_id,
		"hud_themes": GameState.owned_hud_themes,
	}
	
	var file := FileAccess.open(slot_path(active_slot), FileAccess.WRITE)
	if file == null:
		push_error("Could not write save file")
		return
	file.store_string(JSON.stringify(data))


func load_game() -> void:
	if not FileAccess.file_exists(slot_path(active_slot)):
		return
	var file := FileAccess.open(slot_path(active_slot), FileAccess.READ)
	var data: Variant = JSON.parse_string(file.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return
	
	GameState.currency = float(data.get("currency", 0.0))
	
	# Progress and inventory first, so heroes spawn with the right data
	GameState.progress.clear()
	var prog: Dictionary = data.get("progress", {})
	for key in prog:
		var id := StringName(key)
		GameState.progress[id] = HeroProgress.from_dict(id, prog[key])
	
	GameState.inventory.clear()
	for d in data.get("inventory", []):
		GameState.inventory.append(GearItem.from_dict(d))
	
	GameState.chapter = maxi(1, int(data.get("chapter", 1)))
	GameState.stage = clampi(int(data.get("stage", 1)), 1, GameState.STAGES_PER_CHAPTER)
	GameState.best_chapter = maxi(1, int(data.get("best_chapter", GameState.chapter)))
	GameState.best_stage = clampi(int(data.get("best_stage", GameState.stage)), 1, GameState.STAGES_PER_CHAPTER)
	GameState.auto_advance = bool(data.get("auto_advance", true))
	
	# Restore starter weapon reward tracking
	GameState.starter_hero_id = StringName(data.get("starter_hero_id", ""))
	GameState.starter_weapon_chest_claimed = bool(data.get("starter_weapon_chest_claimed", false))
	
	GameState.hud_theme_id = StringName(data.get("hud_theme", "classic"))
	GameState.owned_hud_themes.assign(data.get("hud_themes", ["classic"]).map(func(s): return StringName(s)))
	GameState.hud_theme_changed.emit()
	
	# Roster and party are saved as ids, then looked up
	var roster: Array[HeroData] = _ids_to_heroes(data.get("roster", []))
	if not roster.is_empty():
		GameState.roster = roster
	var party: Array[HeroData] = _ids_to_heroes(data.get("party", []))
	if not party.is_empty():
		GameState.party = party
	
	GameState.party = GameState.party.filter(func(h: HeroData): return GameState.roster.has(h))
	if GameState.party.is_empty() and not GameState.roster.is_empty():
		GameState.party = [GameState.roster[0]]
	
	var w: Dictionary = data.get("wallet", {})
	GameState.wallet.clear()
	for k in w:
		GameState.wallet[StringName(k)] = int(w[k])
	
	var now: float = Time.get_unix_time_from_system()
	var away: float = maxf(0.0, now - float(data.get("last_saved", now)))
	GameState.add_currency(GameState.income_per_second * away)


func _ids_to_heroes(ids: Array) -> Array[HeroData]:
	var out: Array[HeroData] = []
	for id in ids:
		var hd: HeroData = GameState.hero_db.get(StringName(id))
		if hd != null:
			out.append(hd)
	return out


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()


func slot_path(slot: int) -> String:
	return "user://save_%d.json" % slot


func slot_info(slot: int) -> Dictionary:
	if not FileAccess.file_exists(slot_path(slot)):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(slot_path(slot)))
	if data is Dictionary:
		return data
	return {"damaged": true}


func has_any_save() -> bool:
	for slot in range(1, SLOT_COUNT + 1):
		if FileAccess.file_exists(slot_path(slot)):
			return true
	return false


func latest_slot() -> int:
	var best := 0
	var best_time := -1.0
	for slot in range(1, SLOT_COUNT + 1):
		var info := slot_info(slot)
		if info.is_empty() or info.has("damaged"):
			continue
		if float(info.get("last_saved", 0)) > best_time:
			best_time = float(info.get("last_saved", 0))
			best = slot
	return best


func new_game(slot: int) -> void:
	GameState.reset_game()
	active_slot = slot
	save_game()


func load_slot(slot: int) -> bool:
	var info := slot_info(slot)
	if info.is_empty() or info.has("damaged"):
		return false
	GameState.reset_game()
	active_slot = slot
	load_game()
	return true


func delete_save(slot: int) -> void:
	DirAccess.remove_absolute(slot_path(slot))


func close_slot() -> void:
	save_game()
	active_slot = 0
