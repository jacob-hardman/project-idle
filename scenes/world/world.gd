extends Node2D

signal stage_cleared
signal stage_progress(killed: int, total: int)

@export var scroll_speed: float = 135.0
@export var chunk_width: float = 320.0
@export var enemy_scene: PackedScene
@export var hero_scene: PackedScene
@export var slot_spacing: float = 40.0
@export var enemy_pool: Array[EnemyData] = []

@onready var backdrop_root: Node2D = $Backdrop
@onready var heroes: Node2D = $Heroes
@onready var enemies: Node2D = $Enemies
@onready var hero_anchor: Marker2D = $HeroAnchor
@onready var enemy_anchor: Marker2D = $EnemyAnchor

const REVIVE_HEALTH_FRACTION: float = 0.25

var chunks: Array[Node2D] = []
var _scroll_offset: float = 0.0
var stage_data: StageData
var _spawned: int = 0
var _alive: int = 0
var _spawn_timer: float = 0.0
var _stage_active: bool = false
var _wiping: bool = false
var _killed: int = 0
var _current_backdrop: BackdropData

var _current_group_index: int = 0
var _group_spawned: int = 0
var _stage_enemy_total: int = 0

var _last_stage_index: int = 0
var _stage_banner: StageStartEffect
var _transitioning: bool = false   # NEW: chapter change in progress


func _ready() -> void:
	GameState.party_changed.connect(_sync_party)
	_spawn_party()
	stage_cleared.connect(_on_stage_cleared)
	start_stage(GameState.get_stage_data())
	
	GameState.stage_travel.connect(func():
		if not _wiping and not _transitioning:
			start_stage(GameState.get_stage_data()))


func _process(delta: float) -> void:
	if _wiping:
		return
	
	_update_combat_state()
	_update_spawner(delta)     # runs even during fights, so enemies can pile up
	if not GameState.is_scrolling:
		return
	
	var dx: float = scroll_speed * delta
	_scroll_offset = fposmod(_scroll_offset + dx, chunk_width)
	
	_place_chunks() 
	
	for layer in backdrop_root.get_children():
		(layer as BackdropLayer).advance(dx)
	
	for enemy in enemies.get_children():
		enemy.position.x -= dx


func _set_backdrop(bd: BackdropData) -> void:
	if bd == null or bd == _current_backdrop:
		return 
	_current_backdrop = bd
	for c in backdrop_root.get_children():
		backdrop_root.remove_child(c)
		c.queue_free()
	for ld in bd.layers:
		if ld.texture == null:
			continue
		var layer := BackdropLayer.new()
		backdrop_root.add_child(layer)
		layer.setup(ld, chunk_width)
	
	_set_ground(bd.ground_chunk)


func _set_ground(scene: PackedScene) -> void:
	if scene == null:
		return
	for c in chunks:
		remove_child(c)
		c.queue_free()
	chunks.clear()
	
	var base: int = backdrop_root.get_index() + 1   # directly above the backdrop
	for i in 2:
		var chunk := scene.instantiate() as Node2D
		add_child(chunk)
		move_child(chunk, base + i)   # draw order: backdrop < ground < heroes/enemies
		chunks.append(chunk)
	_place_chunks()


func _place_chunks() -> void:
	if chunks.size() < 2:
		return
	var x: float = -floorf(_scroll_offset)
	chunks[0].position.x = x
	chunks[1].position.x = x + chunk_width


func _update_combat_state() -> void:
	var fighting := false
	for node in get_tree().get_nodes_in_group("heroes"):
		var hero := node as Hero
		if hero != null and not hero.is_dead and hero.target_in_range:
			fighting = true
			break
	if not fighting:
		for node in get_tree().get_nodes_in_group("enemies"):
			var enemy := node as Enemy
			if enemy != null and not enemy.is_dead and enemy.target_in_range:
				fighting = true
				break
	GameState.in_combat = fighting
	GameState.is_scrolling = not fighting


func _make_hero(hd: HeroData, pos: Vector2) -> Hero:
	var hero: Hero = hero_scene.instantiate()
	hero.data = hd
	hero.slot_x = pos.x
	hero.position = pos
	hero.died.connect(_on_hero_died)
	heroes.add_child(hero)
	return hero


func _spawn_party() -> void:
	for child in heroes.get_children():
		heroes.remove_child(child)
		child.queue_free()
	
	var count := GameState.party.size()
	
	for i in count:
		var hero: Hero = hero_scene.instantiate()
		hero.data = GameState.party[i]
		var slot_pos: Vector2 = hero_anchor.position + Vector2(-i * slot_spacing, 0.0)
		hero.slot_x = slot_pos.x
		hero.position = slot_pos
		hero.z_index = count - i
		hero.died.connect(_on_hero_died)
		heroes.add_child(hero)
		SpawnEffect.play(hero)


func _sync_party() -> void:
	if _wiping:
		return   # the wipe respawn rebuilds from GameState.party anyway
	
	var wanted: Array[HeroData] = GameState.party
	var existing: Dictionary = {}
	for child in heroes.get_children():
		var h := child as Hero
		if h == null:
			continue
		if wanted.has(h.data):
			existing[h.data.id] = h
		else:
			heroes.remove_child(h)   # leaves the groups immediately
			h.queue_free()
	
	var count: int = wanted.size()
	for i in count:
		var hd: HeroData = wanted[i]
		var slot_pos: Vector2 = hero_anchor.position + Vector2(-i * slot_spacing, 0.0)
		var hero: Hero = existing.get(hd.id)
		var is_new: bool = hero == null                 # NEW
		if is_new:
			hero = _make_hero(hd, slot_pos)   # new heroes appear in their slot
		hero.slot_x = slot_pos.x              # existing heroes walk to the new slot
		hero.z_index = count - i
		if is_new:                                      # NEW
			SpawnEffect.play(hero)                      # NEW, after z_index is set
	
	_announce_stage()
	
	if heroes.get_child_count() == 0:
		return
	_on_hero_died(null)   # if only dead heroes remain, this triggers the wipe


func start_stage(data: StageData) -> void:
	for e in enemies.get_children():
		enemies.remove_child(e)
		e.queue_free()
	
	stage_data = data
	_set_backdrop(data.backdrop)
	
	_spawned = 0
	_alive = 0
	_killed = 0
	
	_current_group_index = 0
	_group_spawned = 0
	
	_spawn_timer = data.first_spawn_delay
	_stage_active = true
	
	# Calculate total enemies for the stage progress bar.
	_stage_enemy_total = 0
	for group in data.spawn_groups:
		if group != null and group.enemy_data != null:
			_stage_enemy_total += maxi(0, group.count)
	if data.spawn_groups.is_empty():
		_stage_enemy_total = data.enemy_count
		
	stage_progress.emit(0, _stage_enemy_total)
	
	_announce_stage()


func _announce_stage() -> void:
	if GameState.party.is_empty():
		return   # new game: wait until a starter is picked
	
	var index: int = GameState.stage_index(GameState.chapter, GameState.stage)
	if _transitioning:   # NEW: the chapter effect is the announcement
		_last_stage_index = index
		return
	if index == _last_stage_index:
		return
	
	var advanced: bool = index > _last_stage_index
	var farming_on_launch: bool = _last_stage_index == 0 and not GameState.auto_advance
	_last_stage_index = index
	
	if is_instance_valid(_stage_banner):
		_stage_banner.queue_free()   # don't leave an old stage number up
	
	if advanced and not farming_on_launch:
		_stage_banner = StageStartEffect.play(self, GameState.chapter, GameState.stage)


func _on_stage_cleared() -> void:
	if stage_data.clear_bonus_gold > 0.0:
		GameState.award_gold(stage_data.clear_bonus_gold)
	
	var old_chapter: int = GameState.chapter
	# Set before complete_stage(), so nothing announces the new stage early
	_transitioning = true
	GameState.complete_stage()
	_revive_fallen_heroes(REVIVE_HEALTH_FRACTION)
	
	if GameState.chapter > old_chapter:
		await _play_chapter_transition()
	else:
		_transitioning = false
		await get_tree().create_timer(1.5, false).timeout
		start_stage(GameState.get_stage_data())


func _play_chapter_transition() -> void:
	await get_tree().create_timer(0.8, false).timeout
	
	var fx := ChapterTransitionEffect.play(self, GameState.chapter)
	await fx.covered
	start_stage(GameState.get_stage_data())
	var started: int = GameState.stage_index(GameState.chapter, GameState.stage)
	await fx.finished
	_transitioning = false
	
	# NEW: the player picked another stage during the transition
	if GameState.stage_index(GameState.chapter, GameState.stage) != started:
		start_stage(GameState.get_stage_data())


func _update_spawner(delta: float) -> void:
	if _transitioning:   # NEW
		return
	
	if GameState.party.is_empty():
		return   # no enemies until the player has a hero
	
	if not _stage_active:
		return
	
	# GROUP-BASED SPAWNING
	if not stage_data.spawn_groups.is_empty():
		
		while _current_group_index < stage_data.spawn_groups.size():
			var group: EnemySpawnGroup = stage_data.spawn_groups[_current_group_index]
			
			if group == null or group.enemy_data == null or group.count <= 0:
				push_warning("Skipping invalid enemy spawn group in stage %d-%d." % [
					stage_data.chapter,
					stage_data.stage
				])
				_current_group_index += 1
				_group_spawned = 0
				continue
				
			break
		
		# All groups have been completed.
		if _current_group_index >= stage_data.spawn_groups.size():
			if _alive == 0:
				_finish_stage()
			return
		
		var current_group: EnemySpawnGroup = stage_data.spawn_groups[_current_group_index]
		
		# Spawn remaining enemies in this group.
		if _group_spawned < current_group.count:
			_spawn_timer -= delta
			
			if _spawn_timer <= 0.0 and _alive < stage_data.max_alive:
				_spawn_enemy(current_group.enemy_data)
				_group_spawned += 1
				
				_spawn_timer = randf_range(
					stage_data.spawn_interval.x,
					stage_data.spawn_interval.y
				)
		
		elif _alive == 0 or not current_group.wait_for_clear:
			_current_group_index += 1
			_group_spawned = 0
			
			_spawn_timer = randf_range(
				stage_data.spawn_interval.x,
				stage_data.spawn_interval.y
			)
		
		return
	
	if _spawned < stage_data.enemy_count:
		_spawn_timer -= delta
		# If the cap is reached, the timer waits at 0 and fires as soon as one dies
		if _spawn_timer <= 0.0 and _alive < stage_data.max_alive:
			_spawn_enemy(stage_data.enemy_pool.pick_random())
			_spawn_timer = randf_range(stage_data.spawn_interval.x, stage_data.spawn_interval.y)
	elif _alive == 0:
		_stage_active = false
		stage_cleared.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var enemy: Combatant = _pick_enemy(get_global_mouse_position())
	if enemy == null:
		return
	for n in get_tree().get_nodes_in_group(&"heroes"):
		var hero := n as Combatant
		if hero != null and hero.can_focus and not hero.is_dead:
			hero.set_focus(enemy)   # clicking the same enemy again clears focus
	get_viewport().set_input_as_handled()


func _pick_enemy(p: Vector2) -> Combatant:
	var best: Combatant = null
	var best_d: float = INF
	for n in get_tree().get_nodes_in_group(&"enemies"):
		var e := n as Combatant
		if e == null or e.is_dead or not e.is_on_screen() or not e.contains_point(p):
			continue
		var d: float = absf(e.global_position.x - p.x)   # packed enemies overlap, closest wins
		if d < best_d:
			best_d = d
			best = e
	return best


func _spawn_enemy(enemy_data: EnemyData) -> void:
	if enemy_data == null:
		return
	
	var enemy: Enemy = enemy_scene.instantiate()
	
	# Assign enemy data.
	enemy.data = enemy_data
	
	# Apply stage scaling BEFORE add_child().
	# Enemy._ready() reads these values when it initializes its stats.
	enemy.stat_mult_health = stage_data.stat_mult_health
	enemy.stat_mult_attack = stage_data.stat_mult_attack
	enemy.stat_mult_defense = stage_data.stat_mult_defense
	
	# Apply reward multipliers.
	enemy.gold_mult = stage_data.gold_mult
	enemy.xp_mult = stage_data.xp_mult
	
	enemy.engaged = true
	enemy.died.connect(_on_enemy_died)
	
	enemies.add_child(enemy)
	
	# Position enemy after initialization.
	var spawn_x: float = enemy_anchor.global_position.x
	
	for e in enemies.get_children():
		var other := e as Enemy
		if other != null and other != enemy and not other.is_dead:
			spawn_x = maxf(spawn_x, other.global_position.x + enemy.queue_gap)
	
	enemy.global_position = Vector2(spawn_x, enemy_anchor.global_position.y)
	
	_spawned += 1
	_alive += 1


func _on_enemy_died(_enemy: Enemy) -> void:
	_alive -= 1
	_killed += 1
	stage_progress.emit(_killed, _stage_enemy_total)


func _finish_stage() -> void:
	if not _stage_active:
		return
	
	_stage_active = false
	stage_cleared.emit()


func _on_hero_died(_hero: Hero) -> void:
	if _wiping:
		return
	for n in get_tree().get_nodes_in_group("heroes"):
		var h := n as Hero
		if h != null and not h.is_dead:
			return   # someone is still standing
	_on_party_wiped()


func _on_party_wiped() -> void:
	_wiping = true
	_stage_active = false            # stop spawning
	GameState.in_combat = false
	GameState.is_scrolling = false   # freeze the ground while the party is down
	
	if is_instance_valid(_stage_banner):   # NEW: don't stack the two banners
		_stage_banner.queue_free()
	WipeEffect.play(self)                  # NEW
	
	# CHANGED: the effect sets the delay, and `false` makes the timer pause with the game
	await get_tree().create_timer(WipeEffect.DURATION, false).timeout
	
	_spawn_party()
	GameState.fall_back()
	start_stage(GameState.get_stage_data())
	_wiping = false


func _revive_fallen_heroes(fraction: float) -> void:
	for n in get_tree().get_nodes_in_group("heroes"):
		var h := n as Hero
		if h != null and h.is_dead:
			h.revive_at(fraction)
			SpawnEffect.play(h)
