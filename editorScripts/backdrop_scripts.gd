@tool
extends EditorScript

const CHAPTER := 1
const BACKDROP_PATH := "res://data/backdrop/chapter-1/plains-backdrop.tres"


func _run() -> void:
	var bd: BackdropData = load(BACKDROP_PATH)
	for s in range(1, 11):
		var path := "res://data/stages/chapter-%d/stage_%d_%d.tres" % [CHAPTER, CHAPTER, s]
		if not ResourceLoader.exists(path):
			print("Skipping missing: ", path)
			continue
		var sd: StageData = load(path)
		sd.backdrop = bd
		ResourceSaver.save(sd, path)
		print("Assigned backdrop to ", path)
