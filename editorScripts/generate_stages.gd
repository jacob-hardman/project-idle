@tool
extends EditorScript

# Creates/updates every stage from 1-6 to 5-10.
# Stages 1-1 to 1-5 are the templates and are never written to.
# Run with File > Run (Ctrl+Shift+X) in the script editor.

const CHAPTER_COUNT := 5
const STAGE_COUNT := 10
const TEMPLATE_COUNT := 5
const STAGE_PATH := "res://data/stages/stage_%d_%d.tres"
const BOSS_ENCOUNTER_PATH := "res://data/enemies/1_boss.tres"
const PLAINS_BACKDROP_PATH := "res://data/backdrop/chapter-1/plains-backdrop.tres"

# Boss stage (x-10) settings
const BOSS_ENEMY_COUNT := 1
const BOSS_CLEAR_BONUS := 50.0
const BOSS_CHEST_ID := &"chest_wooden" # &"chest_golden" for golden boss chests

# Linear scaling: value = 1.0 + step * stages_since_1_1
const HEALTH_STEP := 0.3
const ATTACK_STEP := 0.1
const DEFENSE_STEP := 0.1
const XP_STEP := 0.1
const GOLD_STEP := 0.2


func _run() -> void:
	# Load everything we depend on first, so nothing is half-written.
	var templates: Array[Resource] = []
	for n in range(1, TEMPLATE_COUNT + 1):
		var template := _load_fresh(STAGE_PATH % [1, n])
		if template == null:
			return
		templates.append(template)

	var boss := _load_fresh(BOSS_ENCOUNTER_PATH)
	var plains := _load_fresh(PLAINS_BACKDROP_PATH)
	if boss == null or plains == null:
		return

	# Chapter 2 keeps its own backdrop. New chapter 2 files borrow it from 2-1.
	var chapter_2_backdrop: Resource = plains
	if ResourceLoader.exists(STAGE_PATH % [2, 1]):
		var first := _load_fresh(STAGE_PATH % [2, 1])
		if first != null and first.backdrop != null:
			chapter_2_backdrop = first.backdrop

	var saved := 0
	for chapter in range(1, CHAPTER_COUNT + 1):
		for stage_number in range(1, STAGE_COUNT + 1):
			if chapter == 1 and stage_number <= TEMPLATE_COUNT:
				continue

			var path := STAGE_PATH % [chapter, stage_number]
			var is_boss := stage_number == STAGE_COUNT
			# 1/6 use 1-1, 2/7 use 1-2 ... 5 uses 1-5.
			# Stage 10 takes 1-5's settings, then swaps in the boss.
			var template: Resource = templates[(stage_number - 1) % TEMPLATE_COUNT]

			var exists := ResourceLoader.exists(path)
			var stage: Resource = _load_fresh(path) if exists else template.duplicate()
			if stage == null:
				continue

			stage.chapter = chapter
			stage.stage = stage_number

			# Encounter setup
			var encounters: Array = template.encounters.duplicate()
			if is_boss:
				encounters.clear() # keeps the array's type
				encounters.append(boss)
			stage.encounters = encounters
			stage.enemy_count = BOSS_ENEMY_COUNT if is_boss else template.enemy_count
			stage.spawn_interval = template.spawn_interval
			stage.max_alive = template.max_alive
			stage.first_spawn_delay = template.first_spawn_delay

			# Backdrop
			if chapter == 2:
				if not exists or stage.backdrop == null:
					stage.backdrop = chapter_2_backdrop
			else:
				stage.backdrop = plains

			_apply_scaling(stage, chapter, stage_number)

			if is_boss:
				stage.clear_bonus_gold = BOSS_CLEAR_BONUS
				stage.chest_id = BOSS_CHEST_ID

			var error := ResourceSaver.save(stage, path)
			if error != OK:
				push_error("Failed to save %s. Error: %s" % [path, error_string(error)])
				continue

			saved += 1
			print("%s %d-%d | HP x%.2f | ATK x%.2f | DEF x%.2f | XP x%.2f | Gold x%.2f" % [
				"Updated" if exists else "Created", chapter, stage_number,
				stage.stat_mult_health, stage.stat_mult_attack, stage.stat_mult_defense,
				stage.xp_mult, stage.gold_mult
			])

	EditorInterface.get_resource_filesystem().scan()
	print("Done: %d stages saved." % saved)


func _apply_scaling(stage: Resource, chapter: int, stage_number: int) -> void:
	var index := (chapter - 1) * STAGE_COUNT + stage_number - 1

	stage.stat_mult_health = _linear(HEALTH_STEP, index)
	stage.stat_mult_attack = _linear(ATTACK_STEP, index)
	stage.stat_mult_defense = _linear(DEFENSE_STEP, index)
	stage.gold_mult = _linear(GOLD_STEP, index)
	stage.xp_mult = _linear(XP_STEP, index)

	# Your chapter 2 boss gets an XP bump (3.0 instead of 2.9).
	if stage_number == STAGE_COUNT:
		stage.xp_mult = 1.0 + chapter


func _linear(step: float, index: int) -> float:
	return snappedf(1.0 + step * index, 0.01)


func _load_fresh(path: String) -> Resource:
	if not ResourceLoader.exists(path):
		push_error("Missing resource: " + path)
		return null
	var resource := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE)
	if resource == null:
		push_error("Could not load: " + path)
	return resource
