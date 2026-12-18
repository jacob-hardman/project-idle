@tool
extends EditorScript
## Builds stages 1-1 to 2-10. Open in the script editor, then File > Run (Ctrl+Shift+X).
## Overwrites scaling, XP and spawn groups on existing stage files. Keeps backdrop, pool and chest.

const GOBLIN_PATH := "res://data/enemies/chapter-1/goblin.tres"
const MINIBOSS_PATH := "res://data/enemies/chapter-1/chapter-1-miniboss.tres"
const BOSS_PATH := "res://data/enemies/chapter-1/chapter-1-miniboss.tres"   # optional for now
const BACKDROP_PATH := "res://data/backdrop/backdrop-ch1.tres"

const CHAPTERS := 2
const HEALTH_STEP := 0.12
const ATTACK_STEP := 0.08
const DEFENSE_STEP := 0.10
const XP_STEP := 0.15


func _run() -> void:
	var goblin := load(GOBLIN_PATH) as EnemyData
	var miniboss := load(MINIBOSS_PATH) as EnemyData
	if goblin == null or miniboss == null:
		push_error("Check GOBLIN_PATH and MINIBOSS_PATH")
		return
	var boss: EnemyData = miniboss
	if ResourceLoader.exists(BOSS_PATH):
		boss = load(BOSS_PATH) as EnemyData

	for c in range(1, CHAPTERS + 1):
		for s in range(1, 11):
			_build(c, s, goblin, miniboss, boss)
	EditorInterface.get_resource_filesystem().scan()


func _build(c: int, s: int, goblin: EnemyData, miniboss: EnemyData, boss: EnemyData) -> void:
	var path := "res://data/stages/stage_%d_%d.tres" % [c, s]
	var data: StageData
	if ResourceLoader.exists(path):
		data = load(path) as StageData
	else:
		data = StageData.new()
		data.backdrop = load(BACKDROP_PATH)
		data.enemy_pool.append(goblin)

	var i: int = (c - 1) * 10 + s - 1   # 0 at stage 1-1
	data.chapter = c
	data.stage = s
	data.stat_mult_health = 1.0 + HEALTH_STEP * i
	data.stat_mult_attack = 1.0 + ATTACK_STEP * i
	data.stat_mult_defense = 1.0 + DEFENSE_STEP * i
	data.xp_mult = 1.0 + XP_STEP * i
	data.max_alive = 6

	var groups: Array[EnemySpawnGroup] = []
	if s == 5:
		groups.append(_group(goblin, 5))
		groups.append(_group(goblin, 4))
		groups.append(_group(miniboss, 1))
	elif s == 10:
		groups.append(_group(goblin, 5))
		groups.append(_group(goblin, 4))
		groups.append(_group(boss, 1))
	elif s <= 3:
		groups.append(_group(goblin, 3))
		groups.append(_group(goblin, 3))
		groups.append(_group(goblin, 4))
	else:
		groups.append(_group(goblin, 5))
		groups.append(_group(goblin, 5))
	data.spawn_groups = groups
	data.enemy_count = 10

	var err := ResourceSaver.save(data, path)
	if err != OK:
		push_error("Could not save %s (error %d)" % [path, err])


func _group(enemy: EnemyData, count: int) -> EnemySpawnGroup:
	var g := EnemySpawnGroup.new()
	g.enemy_data = enemy
	g.count = count
	return g
