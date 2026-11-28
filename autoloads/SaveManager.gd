extends Node

const SAVE_PATH := "user://save.json"


func save_game() -> void:
	var data := {
		"currency": GameState.currency,
		"last_saved": Time.get_unix_time_from_system(),
	}
	
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var data: Variant = JSON.parse_string(file.get_as_text())
	
	if typeof(data) != TYPE_DICTIONARY:
		return
	
	GameState.currency = data.get("currency", 0.0)
	
	var now: float = Time.get_unix_time_from_system()
	var away: float = now - data.get("last_saved", now)
	
	GameState.add_currency(GameState.income_per_second * away)


func _ready() -> void:
	load_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()
