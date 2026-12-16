
@tool
extends EditorScript

# Which chapter should be updated?
const CHAPTER := 1

# Set to false to preview changes without saving.
const APPLY_CHANGES := true

const STAGE_PATH := "res://data/stages/stage_%d_%d.tres"

# One entry per stage, from Stage 1 through Stage 10.
# Edit these values whenever you want to rebalance the chapter.
const STAGE_SCALING: Array[Dictionary] = [
	{"health": 1.00, "attack": 1.00, "defense": 1.00}, # 1-1
	{"health": 1.25, "attack": 1.05, "defense": 1.00}, # 1-2
	{"health": 1.50, "attack": 1.10, "defense": 1.05}, # 1-3
	{"health": 1.75, "attack": 1.15, "defense": 1.10}, # 1-4
	{"health": 3.00, "attack": 1.50, "defense": 1.15}, # 1-5 Mini-boss
	{"health": 1.90, "attack": 1.20, "defense": 1.10}, # 1-6
	{"health": 2.15, "attack": 1.25, "defense": 1.15}, # 1-7
	{"health": 2.40, "attack": 1.30, "defense": 1.15}, # 1-8
	{"health": 2.65, "attack": 1.35, "defense": 1.20}, # 1-9
	{"health": 4.00, "attack": 1.75, "defense": 1.25}, # 1-10 Boss
]


func _run() -> void:
	if STAGE_SCALING.size() != 10:
		push_error("Stage scaling table must contain exactly 10 entries.")
		return
	
	print("")
	print("========== CHAPTER %d SCALING ==========" % CHAPTER)
	
	for i in range(10):
		var stage_number := i + 1
		var path := STAGE_PATH % [CHAPTER, stage_number]
		
		if not ResourceLoader.exists(path):
			print("Skipping missing stage: ", path)
			continue
		
		var sd := load(path) as StageData
		
		if sd == null:
			push_error("Could not load StageData: " + path)
			continue
		
		var values: Dictionary = STAGE_SCALING[i]
		
		# Apply scaling values.
		sd.stat_mult_health = float(values["health"])
		sd.stat_mult_attack = float(values["attack"])
		sd.stat_mult_defense = float(values["defense"])
		
		print(
			"Stage %d-%d | HP: %.2f | ATK: %.2f | DEF: %.2f"
			% [
				CHAPTER,
				stage_number,
				sd.stat_mult_health,
				sd.stat_mult_attack,
				sd.stat_mult_defense
			]
		)
		
		if APPLY_CHANGES:
			var error := ResourceSaver.save(sd, path)
			
			if error != OK:
				push_error(
					"Failed to save %s. Error: %s"
					% [path, error_string(error)]
				)
			else:
				print("  Saved successfully.")
		else:
			print("  Preview only - not saved.")
	
	print("========== SCALING UPDATE COMPLETE ==========")
	print("")
