extends Node2D

@export var scroll_speed: float = 135.0
@export var chunk_width: float = 320.0
@export var enemy_scene: PackedScene
@export var spawn_gap: Vector2 = Vector2(160.0, 320.0)  # min/max px between enemies
@export var hero_scene: PackedScene
@export var slot_spacing: float = 40.0   # gap between heroes
@export var enemy_pool: Array[EnemyData] = []

@onready var heroes: Node2D = $Heroes
@onready var chunks: Array[Node2D] = [$Tile1, $Tile2]
@onready var enemies: Node2D = $Enemies
@onready var hero_anchor: Marker2D = $HeroAnchor
@onready var enemy_anchor: Marker2D = $EnemyAnchor

var _distance: float = 0.0
var _next_spawn: float = 0.0
var _scroll_offset: float = 0.0


func _ready() -> void:
	_next_spawn = randf_range(spawn_gap.x, spawn_gap.y)
	GameState.party_changed.connect(_spawn_party)
	_spawn_party()


func _process(delta: float) -> void:
	_update_combat_state()
	if not GameState.is_scrolling:
		return
	
	var dx: float = scroll_speed * delta
	_scroll_offset = fposmod(_scroll_offset + dx, chunk_width)
	
	var x: float = -floorf(_scroll_offset)
	chunks[0].position.x = x
	chunks[1].position.x = x + chunk_width
	
	for enemy in enemies.get_children():
		enemy.position.x -= dx
	
	_distance += dx
	if _distance >= _next_spawn:
		_distance = 0.0
		_next_spawn = randf_range(spawn_gap.x, spawn_gap.y)
		_spawn_enemy()


func _update_combat_state() -> void:
	var fighting := false
	for node in get_tree().get_nodes_in_group("heroes"):
		var hero := node as Hero
		if hero != null and hero.target_in_range:
			fighting = true
			break
	if not fighting:
		for node in get_tree().get_nodes_in_group("enemies"):
			var enemy := node as Enemy
			if enemy != null and enemy.engaged and not enemy.is_dead:
				fighting = true
				break
	GameState.in_combat = fighting
	GameState.is_scrolling = not fighting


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
		heroes.add_child(hero)


func _spawn_enemy() -> void:
	if enemy_pool.is_empty():
		return
	var enemy: Enemy = enemy_scene.instantiate()
	enemy.data = enemy_pool.pick_random()
	enemies.add_child(enemy)
	enemy.position = enemy_anchor.position
