@tool
extends EditorScript

# ============================================================
# CHAPTER 1 SCALING CONFIGURATION
# Edit these arrays, then run this script from the Godot editor.
# Index 0 = Stage 1, Index 9 = Stage 10.
# ============================================================

const CHAPTER := 1
const STAGE_COUNT := 10
const STAGE_PATH := "res://data/stages/stage_%d_%d.tres"

# Enemy stat multipliers
const HEALTH_MULTIPLIERS: Array[float] = [
	1.00, 1.30, 1.60, 1.90, 2.20,
	2.50, 2.80, 3.10, 3.40, 3.70
]

const ATTACK_MULTIPLIERS: Array[float] = [
	1.00, 1.10, 1.20, 1.30, 1.40,
	1.50, 1.60, 1.70, 1.80, 1.90
]

const DEFENSE_MULTIPLIERS: Array[float] = [
	1.00, 1.10, 1.20, 1.30, 1.40,
	1.50, 1.60, 1.70, 1.80, 1.90
]

# Reward multipliers
const XP_MULTIPLIERS: Array[float] = [
	1.00, 1.10, 1.20, 1.30, 1.40,
	1.50, 1.60, 1.70, 1.80, 2.00
]

const GOLD_MULTIPLIERS: Array[float] = [
	1.00, 1.20, 1.40, 1.60, 1.80,
	2.00, 2.20, 2.40, 2.60, 2.80
]


func _run() -> void:
	print("")
	print("========== CHAPTER 1 SCALING ==========")

	for i in range(STAGE_COUNT):
		var stage_number := i + 1
		var path := STAGE_PATH % [CHAPTER, stage_number]

		if not ResourceLoader.exists(path):
			push_warning("Missing stage resource: " + path)
			continue

		var stage = ResourceLoader.load(
			path,
			"",
			ResourceLoader.CACHE_MODE_REPLACE
		)

		if stage == null:
			push_error("Could not load: " + path)
			continue

		# Enemy stat scaling
		stage.stat_mult_health = HEALTH_MULTIPLIERS[i]
		stage.stat_mult_attack = ATTACK_MULTIPLIERS[i]
		stage.stat_mult_defense = DEFENSE_MULTIPLIERS[i]

		# Reward scaling
		stage.xp_mult = XP_MULTIPLIERS[i]
		stage.gold_mult = GOLD_MULTIPLIERS[i]

		var error := ResourceSaver.save(stage, path)

		if error == OK:
			print(
				"Stage 1-%d saved | HP x%.2f | ATK x%.2f | DEF x%.2f | XP x%.2f | Gold x%.2f"
				% [
					stage_number,
					stage.stat_mult_health,
					stage.stat_mult_attack,
					stage.stat_mult_defense,
					stage.xp_mult,
					stage.gold_mult
				]
			)
		else:
			push_error(
				"Failed to save %s. Error: %s"
				% [path, error]
			)

	print("========== SCALING COMPLETE ==========")
