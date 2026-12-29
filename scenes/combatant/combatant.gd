class_name Combatant
extends Node2D
## Shared base for Hero and Enemy: stats, targeting, movement, attacking, and visual feedback.

#region Constants
const QUEUE_GAP := 24.0          # how close a unit may stand behind the ally in front
const HEALTH_BAR_Y := -25.0
const ABILITY_BAR_Y := -25.0

const FOCUS_MARKER_Y := -35.0   # above the status bar (-39)
const PICK_HEIGHT := 40.0
const PICK_PAD := 4.0

# Stat conversion tuning
const ATTACK_PER_PRIMARY := 1.0
const MAX_CRIT_CHANCE := 0.75
const DEFENSE_K := 20.0
const MIN_DAMAGE := 0.1

const FLASH_SHADER_CODE := """
shader_type canvas_item;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0);
void fragment() {
	COLOR.rgb = mix(COLOR.rgb, flash_color.rgb, flash);
}
"""

const SHIELD_STATUS := &"shield"
const BURN_TICK := 0.5
const STATUS_BAR_Y := -39.0   # above the ability bar
#endregion

static var _flash_shader: Shader

#region Identity (set by Hero / Enemy in _ready)
var facing: int = 1              # +1 faces right (heroes), -1 faces left (enemies)
var ally_group: StringName
var enemy_group: StringName
var _burns: Dictionary = {}   # id -> { damage, remaining, timer, source }
#endregion

#region Stats
var stats: StatBlock = StatBlock.new()
var primary_stat: StatBlock.Stat = StatBlock.Stat.STRENGTH
var base_attack_cooldown: float = 1.0
var basic_state: AbilityState

# Derived by refresh_stats()
var max_health: float
var attack_damage: float
var attack_cooldown: float
var crit_chance: float = 0.0
var crit_damage: float = 1.5
var attack_speed: float = 1.0
var effect_chance: float = 0.0
var _timed_mods: Dictionary = {}   # source -> seconds remaining
var move_mult: float = 1.0
var cooldown_rate: float = 1.0

var _shield: float = 0.0
var _shield_time: float = 0.0

# Copied straight from the data resource
var attack_range: float
var move_speed: float
var stop_distance: float
var body_radius: float = 10.0
var hit_frame: int = 2
var is_ranged: bool = false
var queue_gap: float = QUEUE_GAP
#endregion

#region Runtime state
var projectile_scene: PackedScene
var projectile_speed: float = 260.0
var muzzle_offset: Vector2 = Vector2(10.0, -20.0)
var health: float
var is_dead: bool = false
var target: Combatant = null
var target_in_range: bool = false
var _cooldown: float = 0.0
var _pending_hit: bool = false
var _swing_target: Combatant = null
var _cast_state: AbilityState = null   # non-null while a skill/ult animation plays
var _cast_released: bool = false
var abilities: Array[AbilityState] = []
var _attack_buffs: Dictionary = {}   # source name -> attacks remaining

var random_target := false

var can_focus: bool = false          # set by Hero from HeroData.can_focus
var focus_target: Combatant = null
var _focus_marker: FocusMarker
#endregion

#region Visual state
var health_bar: HealthBar
var ability_bar: AbilityBar
var _flash_mat: ShaderMaterial
var _flash_tween: Tween

var status_bar: StatusBar
var _status_colors: Dictionary = {}   # source -> Color
#endregion

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D


#region Stats
func refresh_stats() -> void:
	var ratio: float = health / max_health if max_health > 0.0 else 1.0
	
	max_health = maxf(1.0, stats.get_stat(StatBlock.Stat.HEALTH))
	
	var base_attack := stats.get_stat(StatBlock.Stat.ATTACK)
	var primary_value := stats.get_stat(primary_stat)
	
	attack_damage = base_attack + primary_value * ATTACK_PER_PRIMARY
	
	crit_chance = clampf(
		stats.get_stat(StatBlock.Stat.CRIT_CHANCE),
		0.0,
		MAX_CRIT_CHANCE
	)
	
	crit_damage = stats.get_stat(StatBlock.Stat.CRIT_DAMAGE)
	attack_speed = maxf(0.2, stats.get_stat(StatBlock.Stat.ATTACK_SPEED))
	attack_cooldown = base_attack_cooldown / attack_speed
	
	effect_chance = clampf(
		stats.get_stat(StatBlock.Stat.EFFECT_CHANCE),
		0.0,
		1.0
	)
	
	move_mult = maxf(0.1, stats.get_stat(StatBlock.Stat.MOVE_SPEED))
	cooldown_rate = maxf(
		0.1,
		1.0 + stats.get_stat(StatBlock.Stat.COOLDOWN_RATE)
	)
	
	health = clampf(max_health * ratio, 0.0, max_health)
	
	if health_bar != null:
		health_bar.set_ratio(health / max_health)


func add_timed_multiplier(id: StringName, stat: StatBlock.Stat, mult: float,
		duration: float, status_color: Color = Color(0, 0, 0, 0)) -> void:
	if is_dead:
		return
	var source := StringName("timed_%s" % id)
	stats.remove_source(source)
	stats.set_multiplier(source, stat, mult)
	_timed_mods[source] = duration
	
	refresh_stats()
	
	if status_color.a > 0.0:
		_set_status(source, status_color)
#endregion


#region Damage and death
func take_damage(amount: float, source: Combatant, _is_crit: bool = false, is_dot: bool = false) -> void:
	if is_dead:
		return
	
	var defense: float = maxf(0.0, stats.get_stat(StatBlock.Stat.DEFENSE))
	var final_amount: float = maxf(MIN_DAMAGE, amount * DEFENSE_K / (DEFENSE_K + defense))
	
	# Shield soaks damage after defense
	var shield_hit := false
	if _shield > 0.0:
		var absorbed: float = minf(_shield, final_amount)
		_shield -= absorbed
		final_amount -= absorbed
		shield_hit = true
		if _shield <= 0.0:
			_clear_shield()
	
	health = maxf(0.0, health - final_amount)
	
	if health_bar != null:
		health_bar.set_ratio(health / max_health)
	
	if shield_hit and final_amount <= 0.0:
		_flash(0.08, Color("cdbeaf"))
	elif is_dot:
		_flash(0.08, Color("ff8a3d"))
	else:
		_flash()
	
	_on_damaged(source)
	
	if health <= 0.0:
		_pending_hit = false
		_cast_state = null
		clear_focus() 
		_burns.clear()
		_status_colors.clear()
		_shield = 0.0
		_shield_time = 0.0
		_refresh_status_visuals()
		if status_bar != null:
			status_bar.hide()
		
		for src in _timed_mods:
			stats.remove_source(src)
			
		_timed_mods.clear()
		
		for src in _attack_buffs:
			stats.remove_source(src)
			
		_attack_buffs.clear()
		refresh_stats()
		
		if health_bar != null:
			health_bar.hide()
		if ability_bar != null:
			ability_bar.hide()
		_die()
	
	if not is_dead and not is_dot and basic_state != null and basic_state.unlocked:
		basic_state.data.on_hit_taken(self, basic_state)


# Hooks for Hero / Enemy to override
func _on_damaged(_source: Combatant) -> void:
	pass   # Enemy overrides this to become engaged


func _die() -> void:
	pass   # Enemy and Hero override


func revive_at(fraction: float) -> void:
	if not is_dead:
		return
	
	is_dead = false
	
	# Reset combat state
	target = null
	target_in_range = false
	_pending_hit = false
	_swing_target = null
	_cooldown = 0.5          # brief grace period before the first swing
	clear_focus()
	
	# HP: set directly. refresh_stats() would keep the old ratio (0), so don't rely on it.
	refresh_stats()
	health = maxf(1.0, max_health * clampf(fraction, 0.0, 1.0))
	
	# Undo the visual state from take_damage() and _die()
	add_to_group(ally_group)          # harmless if _die() didn't remove it
	show()
	modulate = Color.WHITE
	sprite.modulate = Color.WHITE
	_refresh_status_visuals()         # resets self_modulate now that is_dead is false
	sprite.play(&"idle")
	
	if health_bar != null:
		health_bar.show()
		health_bar.set_ratio(health / max_health)
	if ability_bar != null:
		ability_bar.show()
		ability_bar.refresh()
	if status_bar != null:
		status_bar.show()
	
	_flash(0.25, Color("7dff9a"))
#endregion


#region Targeting
# Positive = target is in front of me, negative = behind me.
func _distance_to(other: Node2D) -> float:
	return (other.global_position.x - global_position.x) * facing


func _find_target() -> Combatant:
	# NEW: focus wins once it's in range
	if focus_target != null:
		if not is_instance_valid(focus_target) or focus_target.is_dead:
			clear_focus()
		else:
			var fd: float = _distance_to(focus_target)
			if focus_target.is_on_screen() and fd >= -4.0 and fd <= attack_range:
				return focus_target
	
	var best: Combatant = null
	var best_dist: float = INF
	var view_w: float = get_viewport_rect().size.x
	for node in get_tree().get_nodes_in_group(enemy_group):
		var c := node as Combatant
		if c == null or c.is_dead:
			continue
		if c.global_position.x > view_w or c.global_position.x < 0.0:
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
	var in_position: bool = _can_attack_from_here()
	
	var moved: bool = false
	if dist > _hold_distance() or not in_position:
		moved = _step_forward(delta)
	
	if in_position and dist <= attack_range and _cooldown <= 0.0 and not _pending_hit:
		_try_attack()
	elif moved:
		_play(&"run")
	else:
		_play(&"idle")


# Overridden by Enemy
func _can_attack_from_here() -> bool:
	return true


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
	
	return maxf(stop_distance, attack_range - behind * queue_gap)


func _step_forward(delta: float) -> bool:
	var limit: float = _blocker_limit()
	var room: float = maxf(0.0, (limit - global_position.x) * facing)
	
	var step: float = minf(move_speed * move_mult * delta, room)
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
			var l: float = ally.global_position.x - facing * _gap_behind(ally)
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


# Overridden by Hero
func _gap_behind(_ally: Combatant) -> float:
	return queue_gap


func is_on_screen() -> bool:
	var x: float = global_position.x
	return x >= 0.0 and x <= get_viewport_rect().size.x
#endregion


#region Casting
func is_casting() -> bool:
	return _cast_state != null


# Overridden by Hero
func _cast_release_frame(_anim: StringName) -> int:
	return 0


# Starts the first ready ability. Returns true if one was used.
func _try_cast_ready() -> bool:
	if is_dead or is_casting() or _pending_hit:
		return false
	for s in abilities:
		if not s.unlocked or s.data.charge_mode == AbilityData.ChargeMode.HOOKS:
			continue
		if s.charge < s.needed():
			continue
		if target != null:
			_swing_target = target
		if not _can_cast_on_target(s):
			continue
		_start_cast(s)
		return true
	return false


func _start_cast(state: AbilityState) -> void:
	_cast_state = state
	_cast_released = false
	state.charge = 0.0
	if ability_bar != null:
		ability_bar.refresh()
	
	var anim: StringName = &"ult" if state.data.slot == AbilityData.Slot.ULT else &"skill"
	if not sprite.sprite_frames.has_animation(anim):
		_release_cast()      # no art yet: cast instantly
		_cast_state = null
		return
	
	sprite.play(anim)
	_check_cast_frame()      # covers a release frame of 0


func _check_cast_frame() -> void:
	var last: int = sprite.sprite_frames.get_frame_count(sprite.animation) - 1
	if sprite.frame >= mini(_cast_release_frame(sprite.animation), last):
		_release_cast()


func _release_cast() -> void:
	if _cast_released or _cast_state == null:
		return
	_cast_released = true
	
	# The target may have died during the wind-up
	if not is_instance_valid(_swing_target) or _swing_target.is_dead:
		_swing_target = _find_target()
	
	if resolve_targets(int(_cast_state.params["targets"])).is_empty():
		_cast_state.charge = _cast_state.needed()   # refund
		return
	
	_cast_state.data.cast(self, _cast_state.params)


func _end_cast() -> void:
	_release_cast()          # safety net
	_cast_state = null
	sprite.play(&"idle")
#endregion


#region Attacking
func _try_attack() -> void:
	if _try_cast_ready():    # a ready ability takes the place of this swing
		return
	_cooldown = attack_cooldown
	_swing_target = target
	_pending_hit = true
	sprite.play(&"attack")


func _on_sprite_frame_changed() -> void:
	if is_casting():
		_check_cast_frame()
	elif _pending_hit and sprite.animation == &"attack" and sprite.frame >= hit_frame:
		_resolve_hit()


func _on_sprite_animation_finished() -> void:
	if is_casting():
		_end_cast()
	elif sprite.animation == &"attack":
		_resolve_hit()   # safety net in case the hit frame was skippeded


func _resolve_hit() -> void:
	if not _pending_hit:
		return
	
	_pending_hit = false
	
	if is_dead:
		return
	
	if not is_instance_valid(_swing_target) or _swing_target.is_dead:
		return
	
	var dmg: float = attack_damage
	
	if basic_state != null and basic_state.unlocked:
		dmg = basic_state.data.modify_damage(self, dmg, basic_state.params)
	
	if random_target:
		var options := get_tree().get_nodes_in_group(enemy_group).filter(
			func(h): return not h.is_dead and h.is_on_screen())
		if not options.is_empty():
			_swing_target = options.pick_random()
	
	var crit: bool = roll_crit(_swing_target)
	
	if crit:
		dmg *= crit_damage
	
	if random_target and projectile_scene != null:
		_throw_rock(dmg, crit)
	elif projectile_scene != null:
		_fire_projectile(dmg, crit)
	else:
		_swing_target.take_damage(dmg, self, crit)
		_on_basic_impact(_swing_target, dmg)
	
	_tick_attack_buffs()
	
	if basic_state != null and basic_state.unlocked:
		basic_state.data.on_attack_landed(self, basic_state)
	
	_charge_abilities()


func _on_basic_impact(victim: Combatant, dmg: float) -> void:
	if basic_state == null or not basic_state.unlocked or not is_instance_valid(victim):
		return
	basic_state.data.on_basic_hit(self, victim, dmg, basic_state)


func lowest_hp_ally() -> Combatant:
	var best: Combatant = null
	var best_ratio := 2.0
	for a in get_tree().get_nodes_in_group(ally_group):
		if a.is_dead:
			continue
		var r: float = a.health / a.max_health   # verify var names
		if r < best_ratio:
			best_ratio = r
			best = a
	return best


func _fire_projectile(dmg: float, crit: bool) -> void:
	var p := projectile_scene.instantiate() as Projectile
	p.damage = dmg
	p.is_crit = crit
	p.speed = projectile_speed
	p.facing = facing
	p.enemy_group = enemy_group
	p.hit_callback = _on_basic_impact
	p.shooter = self
	p.locked_target = _swing_target if can_focus else null
	
	var layer: Node = get_tree().get_first_node_in_group(&"projectile_layer")
	if layer == null:
		layer = get_parent()
	layer.add_child(p)
	
	p.global_position = global_position + Vector2(muzzle_offset.x * facing, muzzle_offset.y)
	p.scale.x = facing   # mirror the art for enemies shooting left


func _throw_rock(dmg: float, crit: bool) -> void:
	var rock := projectile_scene.instantiate()
	
	var layer: Node = get_tree().get_first_node_in_group(&"projectile_layer")
	if layer == null:
		layer = get_parent()
	layer.add_child(rock)
	
	rock.global_position = global_position + Vector2(muzzle_offset.x * facing, muzzle_offset.y)
	rock.launch(self, _swing_target, dmg, crit, projectile_speed)
#endregion


#region Animation
# Switches animation, but never interrupts an attack swing that's still playing.
func _play(anim: StringName) -> void:
	if sprite.animation == &"attack" and sprite.is_playing():
		return
	if sprite.animation != anim:
		sprite.play(anim)
#endregion

func _setup_abilities(list: Array[AbilityData]) -> void:
	for d in list:
		var s := AbilityState.new()
		s.data = d
		if d.slot == AbilityData.Slot.BASIC:
			basic_state = s
		abilities.append(s)
	ability_bar = AbilityBar.new()
	
	if health_bar != null:
		ability_bar.total_width = health_bar.bar_size.x
	
	ability_bar.position = Vector2(0.0, ABILITY_BAR_Y)
	ability_bar.z_index = 10
	add_child(ability_bar)
	
	var bar_states: Array[AbilityState] = []
	for s in abilities:
		if s.data.show_bar:
			bar_states.append(s)
	ability_bar.setup(bar_states)


#region Focus
func set_focus(enemy: Combatant) -> void:
	if not can_focus or is_dead:
		return
	var toggle_off: bool = enemy == null or enemy == focus_target
	clear_focus()
	if toggle_off or enemy.is_dead:
		return
	focus_target = enemy
	_focus_marker = FocusMarker.new()
	enemy.add_child(_focus_marker)
	_focus_marker.position = Vector2(0.0, FOCUS_MARKER_Y)


func clear_focus() -> void:
	focus_target = null
	if is_instance_valid(_focus_marker):
		_focus_marker.queue_free()
	_focus_marker = null


# Used by World to pick an enemy under the mouse.
func contains_point(p: Vector2) -> bool:
	var half: float = body_radius + PICK_PAD
	var r := Rect2(global_position + Vector2(-half, -PICK_HEIGHT),
			Vector2(half * 2.0, PICK_HEIGHT + 4.0))
	return r.has_point(p)
#endregion


#region Bonus shots
# Extra arrows that don't count as attacks (no buff ticks, no ability charge).
func fire_bonus_shots(count: int, dmg_mult: float, delay: float) -> void:
	for i in count:
		await get_tree().create_timer(delay).timeout
		if is_dead or not is_inside_tree():
			return
		var victim: Combatant = _find_target()   # respects focus
		if victim == null or _distance_to(victim) > attack_range:
			return
		var dmg: float = attack_damage
		if basic_state != null and basic_state.unlocked:
			dmg = basic_state.data.modify_damage(self, dmg, basic_state.params)
		var crit: bool = roll_crit(victim)
		if crit:
			dmg *= crit_damage
		_swing_target = victim
		_fire_projectile(dmg * dmg_mult, crit)
#endregion


func heal(amount: float) -> void:
	if is_dead:
		return
	health = minf(max_health, health + amount)
	if health_bar != null:
		health_bar.set_ratio(health / max_health)
	_flash(0.2, Color("7dff9a"))


func frontmost_ally() -> Combatant:
	var best: Combatant = null
	var best_x: float = -INF
	for n in get_tree().get_nodes_in_group(ally_group):
		var c := n as Combatant
		if c == null or c.is_dead:
			continue
		var x: float = c.global_position.x * facing
		if x > best_x:
			best_x = x
			best = c
	return best


func has_shield() -> bool:
	return _shield > 0.0


func add_shield(amount: float, duration: float, status_color: Color) -> void:
	if is_dead:
		return
	_shield = amount
	_shield_time = duration
	_set_status(SHIELD_STATUS, status_color)
	_flash(0.2, status_color)


func _clear_shield() -> void:
	_shield = 0.0
	_shield_time = 0.0
	_clear_status(SHIELD_STATUS)


# A stat buff that lasts for a number of attacks. Recasting refreshes it instead of stacking.
func add_attack_buff(id: StringName, stat: StatBlock.Stat, flat: float, percent: float, attacks: int) -> void:
	var source := StringName("buff_%s" % id)
	stats.remove_source(source)
	stats.add_modifier(source, stat, flat, percent)
	_attack_buffs[source] = attacks
	refresh_stats()


func _tick_attack_buffs() -> void:
	var expired: Array[StringName] = []
	for source in _attack_buffs:
		_attack_buffs[source] -= 1
		if _attack_buffs[source] <= 0:
			expired.append(source)
	for source in expired:
		_attack_buffs.erase(source)
		stats.remove_source(source)
	if not expired.is_empty():
		refresh_stats()


func _charge_abilities() -> void:
	for s in abilities:
		if not s.unlocked or s.data.charge_mode != AbilityData.ChargeMode.ATTACKS:
			continue
		s.charge = minf(s.charge + 1.0, s.needed())
	
	if ability_bar != null:
		ability_bar.refresh()


func _tick_ability_cooldowns(delta: float) -> void:
	if is_dead:
		return
	
	var changed := false
	for s in abilities:
		if not s.unlocked or s.data.charge_mode != AbilityData.ChargeMode.TIME:
			continue
		if s.charge < s.needed():
			s.charge = minf(s.charge + delta * cooldown_rate, s.needed())
			changed = true
	
	if changed and ability_bar != null:
		ability_bar.refresh()
	
	# Don't cut off a swing that's still playing
	if not (sprite.animation == &"attack" and sprite.is_playing()):
		_try_cast_ready()


func _can_cast_on_target(s: AbilityState) -> bool:
	if not s.data.can_cast(self, s.params):
		return false
	if s.data.requires_enemy_in_range():
		if target == null or not target_in_range:
			return false
	return not resolve_targets(int(s.params["targets"])).is_empty()


func resolve_targets(mode: int) -> Array[Combatant]:
	var out: Array[Combatant] = []
	match mode:
		AbilityData.Targets.PARTY:
			for n in get_tree().get_nodes_in_group(ally_group):
				var c := n as Combatant
				if c != null and not c.is_dead:
					out.append(c)
		AbilityData.Targets.TARGET:
			if is_instance_valid(_swing_target) and not _swing_target.is_dead:
				out.append(_swing_target)
		AbilityData.Targets.ALL_ENEMIES:
			for n in get_tree().get_nodes_in_group(enemy_group):
				var c := n as Combatant
				if c != null and not c.is_dead and c.is_on_screen():
					out.append(c)
		_:
			out.append(self)
	return out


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
func _flash(duration: float = 0.12, color: Color = Color.WHITE) -> void:
	if _flash_mat == null:
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash_mat.set_shader_parameter("flash_color", color)
	_flash_mat.set_shader_parameter("flash", 1.0)
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash_mat, "shader_parameter/flash", 0.0, duration)
#endregion


# Recasting refreshes the burn instead of stacking it.
func apply_burn(id: StringName, damage_per_tick: float, duration: float, source: Combatant) -> void:
	if is_dead:
		return
	
	_burns[id] = {
		"damage": damage_per_tick, 
		"remaining": duration,
		"timer": BURN_TICK, 
		"source": source
	}
	
	_set_status(StringName("burn_%s" % id), Color("ff8a3d"))


func _set_status(source: StringName, color: Color) -> void:
	_status_colors[source] = color
	_refresh_status_visuals()


func _clear_status(source: StringName) -> void:
	if _status_colors.erase(source):
		_refresh_status_visuals()


func _refresh_status_visuals() -> void:
	var list: Array[Color] = []
	var sum := Vector3.ZERO
	for c in _status_colors.values():
		list.append(c)
		sum += Vector3(c.r, c.g, c.b)
	
	if list.is_empty() or is_dead:
		sprite.self_modulate = Color.WHITE
	else:
		var avg := sum / list.size()
		# A gentle tint toward the average status color
		sprite.self_modulate = Color.WHITE.lerp(Color(avg.x, avg.y, avg.z), 0.45)
	
	if status_bar == null:
		if list.is_empty():
			return
		status_bar = StatusBar.new()
		status_bar.position = Vector2(0.0, STATUS_BAR_Y)
		status_bar.z_index = 10
		add_child(status_bar)
	status_bar.set_colors(list)


func roll_crit(victim: Combatant) -> bool:
	var bonus: float = victim.stats.get_stat(StatBlock.Stat.CRIT_VULN) if victim != null else 0.0
	return randf() < minf(1.0, crit_chance + bonus)


# Not _process, because Hero and Enemy override that and return early.
func _physics_process(delta: float) -> void:
	if is_dead:
		return
	
	_tick_ability_cooldowns(delta)
	
	if not _timed_mods.is_empty():
		_tick_timed_mods(delta)
	
	if _shield > 0.0:
		_shield_time -= delta
		if _shield_time <= 0.0:
			_clear_shield()
	
	if _burns.is_empty():
		return
	
	var finished: Array[StringName] = []
	for id in _burns:
		var b: Dictionary = _burns[id]
		b["remaining"] -= delta
		b["timer"] -= delta
		if b["timer"] <= 0.0:
			b["timer"] += BURN_TICK
			var src: Combatant = b["source"] if is_instance_valid(b["source"]) else null
			take_damage(b["damage"], src, false, true)
			if is_dead:
				return
		if b["remaining"] <= 0.0:
			finished.append(id)
	
	for id in finished:
		_burns.erase(id)
		_clear_status(StringName("burn_%s" % id))


func add_timed_modifier(id: StringName, stat: StatBlock.Stat, flat: float, percent: float,
		duration: float, status_color: Color = Color(0, 0, 0, 0)) -> void:
	if is_dead:
		return
	var source := StringName("timed_%s" % id)
	stats.remove_source(source)
	stats.add_modifier(source, stat, flat, percent)
	_timed_mods[source] = duration
	
	refresh_stats()
	
	if status_color.a > 0.0:
		_set_status(source, status_color)


func _tick_timed_mods(delta: float) -> void:
	var expired: Array[StringName] = []
	for source in _timed_mods:
		_timed_mods[source] -= delta
		if _timed_mods[source] <= 0.0:
			expired.append(source)
	for source in expired:
		_timed_mods.erase(source)
		stats.remove_source(source)
		_clear_status(source)
	if not expired.is_empty():
		refresh_stats()
