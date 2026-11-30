class_name Combatant
extends Node2D
## Shared base for Hero and Enemy: stats, targeting, movement, attacking, and visual feedback.

#region Constants
const QUEUE_GAP := 22.0          # how close a unit may stand behind the ally in front
const HEALTH_BAR_Y := -25.0

# Stat conversion tuning
const HP_PER_STRENGTH := 5.0
const CRIT_DAMAGE_PER_INT := 0.01
const ATTACK_SPEED_PER_AGI := 0.01
const CRIT_CHANCE_PER_AGI := 0.002
const ATTACK_PER_PRIMARY := 1.0
const MAX_CRIT_CHANCE := 0.75

const FLASH_SHADER_CODE := """
shader_type canvas_item;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0);
void fragment() {
	COLOR.rgb = mix(COLOR.rgb, flash_color.rgb, flash);
}
"""
#endregion

static var _flash_shader: Shader

#region Identity (set by Hero / Enemy in _ready)
var facing: int = 1              # +1 faces right (heroes), -1 faces left (enemies)
var ally_group: StringName
var enemy_group: StringName
#endregion

#region Stats
var stats: StatBlock = StatBlock.new()
var primary_stat: StatBlock.Stat = StatBlock.Stat.STRENGTH
var base_attack_cooldown: float = 1.0

# Derived by refresh_stats()
var max_health: float
var attack_damage: float
var attack_cooldown: float
var crit_chance: float = 0.0
var crit_damage: float = 1.5
var attack_speed: float = 1.0

# Copied straight from the data resource
var attack_range: float
var move_speed: float
var stop_distance: float
var body_radius: float = 10.0
var hit_frame: int = 2
var is_ranged: bool = false
#endregion

#region Runtime state
var health: float
var is_dead: bool = false
var target: Combatant = null
var target_in_range: bool = false
var _cooldown: float = 0.0
var _pending_hit: bool = false
var _swing_target: Combatant = null
#endregion

#region Visual state
var health_bar: HealthBar
var _flash_mat: ShaderMaterial
var _flash_tween: Tween
#endregion

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D


#region Stats
# Recalculate everything derived from stats. Call after any modifier changes.
func refresh_stats() -> void:
	var ratio: float = health / max_health if max_health > 0.0 else 1.0
	
	max_health = stats.get_stat(StatBlock.Stat.HEALTH) \
		+ stats.get_stat(StatBlock.Stat.STRENGTH) * HP_PER_STRENGTH
	attack_damage = stats.get_stat(StatBlock.Stat.ATTACK) \
		+ stats.get_stat(primary_stat) * ATTACK_PER_PRIMARY
	crit_chance = clampf(
		stats.get_stat(StatBlock.Stat.CRIT_CHANCE)
		+ stats.get_stat(StatBlock.Stat.AGILITY) * CRIT_CHANCE_PER_AGI,
		0.0, MAX_CRIT_CHANCE)
	crit_damage = stats.get_stat(StatBlock.Stat.CRIT_DAMAGE) \
		+ stats.get_stat(StatBlock.Stat.INTELLIGENCE) * CRIT_DAMAGE_PER_INT
	attack_speed = maxf(0.2, stats.get_stat(StatBlock.Stat.ATTACK_SPEED)
		+ stats.get_stat(StatBlock.Stat.AGILITY) * ATTACK_SPEED_PER_AGI)
	attack_cooldown = base_attack_cooldown / attack_speed
	
	health = max_health * ratio   # keep the same HP percentage when max HP changes
	if health_bar != null:
		health_bar.set_ratio(health / max_health)
#endregion


#region Damage and death
func take_damage(amount: float, source: Combatant, _is_crit: bool = false) -> void:
	if is_dead:
		return
	
	var defense: float = maxf(0.0, stats.get_stat(StatBlock.Stat.DEFENSE))
	var final_amount: float = maxf(1.0, amount * 100.0 / (100.0 + defense))
	health = maxf(0.0, health - final_amount)
	
	if health_bar != null:
		health_bar.set_ratio(health / max_health)
	
	_flash()
	_on_damaged(source)
	
	if health <= 0.0:
		_pending_hit = false
		if health_bar != null:
			health_bar.hide()
		_die()


# Hooks for Hero / Enemy to override
func _on_damaged(_source: Combatant) -> void:
	pass   # Enemy overrides this to become engaged


func _die() -> void:
	pass   # Enemy and Hero override
#endregion


#region Targeting
# Positive = target is in front of me, negative = behind me.
func _distance_to(other: Node2D) -> float:
	return (other.global_position.x - global_position.x) * facing


func _find_target() -> Combatant:
	var best: Combatant = null
	var best_dist: float = INF
	for node in get_tree().get_nodes_in_group(enemy_group):
		var c := node as Combatant
		if c == null or c.is_dead:
			continue
		var d: float = _distance_to(c)
		if d >= -4.0 and d < best_dist:
			best = c
			best_dist = d
	return best
#endregion


#region Fight loop and movement
func _fight(delta: float) -> void:
	var dist: float = _distance_to(target)
	
	var moved: bool = false
	if dist > _hold_distance():
		moved = _step_forward(delta)
	
	if dist <= attack_range and _cooldown <= 0.0 and not _pending_hit:
		_try_attack()
	elif moved:
		_play(&"run")
	else:
		_play(&"idle")


func _hold_distance() -> float:
	if not is_ranged:
		return stop_distance
	
	# Leave room in range for every living ranged ally behind me.
	var behind: int = 0
	for node in get_tree().get_nodes_in_group(ally_group):
		var ally := node as Combatant
		if ally == null or ally == self or ally.is_dead or not ally.is_ranged:
			continue
		if (ally.global_position.x - global_position.x) * facing < 0.0:
			behind += 1
	
	return maxf(stop_distance, attack_range - behind * QUEUE_GAP)


func _step_forward(delta: float) -> bool:
	var limit: float = _blocker_limit()
	var room: float = maxf(0.0, (limit - global_position.x) * facing)
	var step: float = minf(move_speed * delta, room)
	if step <= 0.01:
		return false
	global_position.x += facing * step
	return true


func _blocker_limit() -> float:
	var limit: float = INF if facing > 0 else -INF
	
	# Allies in front: stop QUEUE_GAP behind them
	for node in get_tree().get_nodes_in_group(ally_group):
		var ally := node as Combatant
		if ally == null or ally == self or ally.is_dead:
			continue
		if (ally.global_position.x - global_position.x) * facing > 0.0:
			var l: float = ally.global_position.x - facing * QUEUE_GAP
			limit = minf(limit, l) if facing > 0 else maxf(limit, l)
	
	# Opponents in front: never overlap their body
	for node in get_tree().get_nodes_in_group(enemy_group):
		var foe := node as Combatant
		if foe == null or foe.is_dead:
			continue
		if (foe.global_position.x - global_position.x) * facing > 0.0:
			var gap: float = body_radius + foe.body_radius
			var l: float = foe.global_position.x - facing * gap
			limit = minf(limit, l) if facing > 0 else maxf(limit, l)
	
	return limit
#endregion


#region Attacking
func _try_attack() -> void:
	_cooldown = attack_cooldown
	_swing_target = target
	_pending_hit = true
	sprite.play(&"attack")


func _on_sprite_frame_changed() -> void:
	if _pending_hit and sprite.animation == &"attack" and sprite.frame >= hit_frame:
		_resolve_hit()


func _on_sprite_animation_finished() -> void:
	if sprite.animation == &"attack":
		_resolve_hit()   # safety net in case the hit frame was skipped


func _resolve_hit() -> void:
	if not _pending_hit:
		return
	_pending_hit = false

	if is_dead:
		return

	if is_instance_valid(_swing_target) and not _swing_target.is_dead:
		var dmg: float = attack_damage
		var crit: bool = randf() < crit_chance
		if crit:
			dmg *= crit_damage
		_swing_target.take_damage(dmg, self, crit)
#endregion


#region Animation
# Switches animation, but never interrupts an attack swing that's still playing.
func _play(anim: StringName) -> void:
	if sprite.animation == &"attack" and sprite.is_playing():
		return
	if sprite.animation != anim:
		sprite.play(anim)
#endregion


#region Setup helpers (call from Hero / Enemy _ready)
func _setup_combat_signals() -> void:
	sprite.frame_changed.connect(_on_sprite_frame_changed)
	sprite.animation_finished.connect(_on_sprite_animation_finished)
	# Keep hit_frame inside the animation
	if sprite.sprite_frames.has_animation(&"attack"):
		var last: int = sprite.sprite_frames.get_frame_count(&"attack") - 1
		hit_frame = clampi(hit_frame, 1, maxi(1, last))


func _setup_health_bar(color: Color) -> void:
	health_bar = HealthBar.new()
	health_bar.fill_color = color
	health_bar.position = Vector2(0.0, HEALTH_BAR_Y)
	health_bar.z_index = 10
	add_child(health_bar)
	health_bar.set_ratio(1.0)


func _setup_flash() -> void:
	if _flash_shader == null:
		_flash_shader = Shader.new()
		_flash_shader.code = FLASH_SHADER_CODE
	_flash_mat = ShaderMaterial.new()
	_flash_mat.shader = _flash_shader
	sprite.material = _flash_mat
#endregion


#region Visual feedback
func _flash(duration: float = 0.12) -> void:
	if _flash_mat == null:
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash_mat.set_shader_parameter("flash", 1.0)
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash_mat, "shader_parameter/flash", 0.0, duration)
#endregion
