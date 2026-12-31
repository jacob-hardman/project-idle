class_name Hero
extends Combatant

signal died(hero: Hero)

# Must stay below the world's scroll_speed so returning heroes still look like they move forward.
const RETURN_SPEED := 40.0
const FX_FEET_Y := 15.0
const SUPPORT_GAP := 14.0        # how close the 2nd melee stands behind the 1st
const MAX_MELEE_ATTACKERS := 2

@export var data: HeroData

var slot_x: float   # formation position, set by World
var progress: HeroProgress
var leash: float
var _last_applied_level: int = -1
var _death_tween: Tween 
var _level_fx: LevelUpEffect


func _ready() -> void:
	if data == null:
		push_error("Hero '%s' has no HeroData (path: %s)" % [name, get_path()])
		queue_free()
		return
	facing = 1
	ally_group = &"heroes"
	enemy_group = &"enemies"
	
	sprite.sprite_frames = data.sprite_frames
	for anim: StringName in [&"attack", &"skill", &"ult"]:
		if sprite.sprite_frames.has_animation(anim):
			sprite.sprite_frames.set_animation_loop(anim, false)
	
	_setup_combat_signals()
	_setup_health_bar(Color("4cd964"))
	
	var list: Array[AbilityData] = []
	if data.basic_attack != null:
		list.append(data.basic_attack)
	list.append_array(data.abilities)
	_setup_abilities(list)
	
	_setup_flash()
	body_radius = data.body_radius
	hit_frame = data.hit_frame
	
	progress = GameState.get_progress(data.id)
	GameState.progress_changed.connect(_on_progress_changed)
	
	stats = data.build_stats()
	primary_stat = data.primary_stat
	base_attack_cooldown = data.attack_cooldown
	
	apply_progression()
	
	leash = data.leash
	attack_range = data.attack_range
	move_speed = data.move_speed
	stop_distance = data.stop_distance
	is_ranged = data.is_ranged
	projectile_scene = data.projectile_scene
	projectile_speed = data.projectile_speed
	muzzle_offset = data.muzzle_offset
	can_focus = data.can_focus
	
	add_to_group("heroes")
	sprite.play(&"run")


func _process(delta: float) -> void:
	if is_dead:
		return
	_cooldown = maxf(0.0, _cooldown - delta)
	
	target = _find_target()
	target_in_range = target != null and _distance_to(target) <= attack_range and _can_attack_from_here()
	
	if is_casting():    # ADD: no walking or attacking mid-cast
		return
	
	if GameState.in_combat:
		if target != null:
			_fight(delta)
		else:
			_play(&"idle")
	else:
		position.x = move_toward(position.x, slot_x, RETURN_SPEED * delta)
		_play(&"run")


func _cast_release_frame(anim: StringName) -> int:
	return data.ult_hit_frame if anim == &"ult" else data.skill_hit_frame


func _die() -> void:
	is_dead = true
	target = null
	target_in_range = false
	_attack_buffs.clear()
	sprite.self_modulate = Color.WHITE   # clear any burn tint
	
	var fade_time: float = 0.6
	if sprite.sprite_frames.has_animation(&"death"):
		sprite.sprite_frames.set_animation_loop(&"death", false)
		sprite.play(&"death")            # holds on the last frame
		var speed: float = sprite.sprite_frames.get_animation_speed(&"death")
		if speed > 0.0:
			var anim_time: float = float(sprite.sprite_frames.get_frame_count(&"death")) / speed
			fade_time = maxf(fade_time, anim_time)
	else:
		sprite.play(&"idle")
		sprite.pause()
	
	# Let the death animation play for the first half, then fade out completely
	_death_tween = create_tween()
	_death_tween.tween_interval(fade_time * 0.5)
	_death_tween.tween_property(sprite, "modulate:a", 0.0, fade_time * 0.5)
	_death_tween.tween_callback(hide)
	
	died.emit(self)


func revive_at(fraction: float) -> void:
	if not is_dead:
		return
	if _death_tween != null and _death_tween.is_valid():
		_death_tween.kill()
	_death_tween = null
	super.revive_at(fraction)
	# Optional: snap to formation instead of walking back at RETURN_SPEED.
	# position.x = slot_x


func apply_progression() -> void:
	stats.remove_source(&"level")
	var lv: float = float(progress.level - 1)
	
	stats.add_modifier(&"level", StatBlock.Stat.HEALTH, data.health_per_level * lv)
	stats.add_modifier(&"level", StatBlock.Stat.DEFENSE, data.defense_per_level * lv)
	stats.add_modifier(&"level", primary_stat, data.primary_per_level * lv)
	
	for slot in GearItem.Slot.values():
		var source := StringName("gear_%d" % slot)
		stats.remove_source(source)
		if progress.equipment.has(slot):
			(progress.equipment[slot] as GearItem).apply_to(stats, source)
	
	stats.remove_source(AbilityNode.STAT_SOURCE)
	for s in abilities:
		var ability_unlocked: bool = GameState.ability_unlocked(data.id, s.data)
		var ability_rank: int = GameState.ability_rank(data.id, s.data)
		s.rebuild(ability_rank, ability_unlocked, progress.augments.get(s.data.id, []))
		if s.unlocked:
			AbilityNode.apply_picks(s.data, s.rank, progress.nodes.get(s.data.id, {}),
				s.params, stats)
	
	stats.remove_source(&"set_bonus")
	GameState.apply_set_bonuses(stats, progress.equipment)
	
	refresh_stats()
	
	if ability_bar != null:
		ability_bar.refresh()
	
	# Initial setup: start at full health.
	if _last_applied_level == -1:
		health = max_health
	
	# Level-up: restore health completely.
	elif progress.level > _last_applied_level:
		health = max_health
		_play_level_up_effect()
	
	if health_bar != null:
		health_bar.set_ratio(health / max_health)
	
	_last_applied_level = progress.level


func _play_level_up_effect() -> void:
	if is_dead or not is_inside_tree():
		return   # dead party members still gain levels but are hidden
	
	if is_instance_valid(_level_fx):
		_level_fx.queue_free()   # back-to-back level-ups restart the effect
	
	_level_fx = LevelUpEffect.new()
	_level_fx.position = Vector2(0.0, FX_FEET_Y)
	add_child(_level_fx)
	move_child(_level_fx, 0)   # draw order: beam is behind the AnimatedSprite2D
	
	_flash(0.35, LevelUpEffect.COLOR_CORE)


func _on_progress_changed(id: StringName) -> void:
	if id == data.id:
		apply_progression()


func _step_forward(delta: float) -> bool:
	var max_x: float = max_forward_x()
	if global_position.x >= max_x:
		return false
	var old_x: float = global_position.x
	var moved: bool = super._step_forward(delta)
	global_position.x = minf(global_position.x, max_x)   # never overshoot the leash
	return moved and global_position.x > old_x


# Living melee heroes ahead of this one, front-most first.
func _melee_ahead() -> Array[Hero]:
	var out: Array[Hero] = []
	for n in get_tree().get_nodes_in_group(ally_group):
		var h := n as Hero
		if h != null and h != self and not h.is_dead and not h.is_ranged and h.slot_x > slot_x:
			out.append(h)
	out.sort_custom(func(a: Hero, b: Hero) -> bool: return a.slot_x > b.slot_x)
	return out


# 0 = front melee, 1 = second, and so on.
func melee_rank() -> int:
	return _melee_ahead().size()


func max_forward_x() -> float:
	var own: float = slot_x + leash
	var ahead: Array[Hero] = _melee_ahead()
	if is_ranged or ahead.size() != 1:
		return own
	return maxf(own, ahead[0].slot_x + ahead[0].leash - SUPPORT_GAP)


func max_reach_x() -> float:
	return max_forward_x() + attack_range


func _can_attack_from_here() -> bool:
	return is_ranged or melee_rank() < MAX_MELEE_ATTACKERS


func _gap_behind(ally: Combatant) -> float:
	if not is_ranged and not ally.is_ranged and melee_rank() == 1:
		return SUPPORT_GAP
	return queue_gap
