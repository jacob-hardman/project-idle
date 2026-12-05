extends Node

const SAVE_PATH := "user://save.json"
const SAVE_VERSION := 1
const AUTOSAVE_SECONDS := 30.0


func _ready() -> void:
	load_game()
	var timer := Timer.new()
	timer.wait_time = AUTOSAVE_SECONDS
	timer.autostart = true
	timer.timeout.connect(save_game)
	add_child(timer)


func save_game() -> void:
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
	}
	
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Could not write save file")
		return
	file.store_string(JSON.stringify(data))


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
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
