extends Node2D

@export var scroll_speed: float = 100.0
@export var chunk_width: float = 480.0
@export var enemy_scene: PackedScene
@export var spawn_gap: Vector2 = Vector2(160.0, 320.0)  # min/max px between enemies
@export var path_y: float = 200.0
@export var hero_scene: PackedScene
@export var front_x: float = 140.0       # x of the lead hero
@export var slot_spacing: float = 28.0   # gap between heroes
@export var slot_y_stagger: float = 3.0  # tiny y offset so they don't look stacked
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
	GameState.is_scrolling = _should_scroll()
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


func _should_scroll() -> bool:
	for node in get_tree().get_nodes_in_group("heroes"):
		var hero := node as Hero
		if hero != null and hero.state == Hero.State.ATTACK:
			return false
	return true


func _spawn_party() -> void:
	for child in heroes.get_children():
		heroes.remove_child(child)
		child.queue_free()
	
	var count := GameState.party.size()
	
	for i in count:
		var hero: Hero = hero_scene.instantiate()
		hero.data = GameState.party[i]
		hero.position = hero_anchor.position + Vector2(-i * slot_spacing, (i % 2) * slot_y_stagger)
		hero.z_index = count - i   # front hero draws on top
		heroes.add_child(hero)


func _spawn_enemy() -> void:
	if enemy_pool.is_empty():
		return
	var enemy: Enemy = enemy_scene.instantiate()
	enemy.data = enemy_pool.pick_random()
	enemies.add_child(enemy)
	enemy.position = enemy_anchor.position
