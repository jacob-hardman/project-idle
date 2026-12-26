class_name GloriousLightEffect
extends Node2D
## Glorious Light visual: a beam drops from the top of the screen onto the raised
## warhammer, then a basking light rains down over each hero. Calls
## on_impact(ally) as the light appears. Frees itself when done.

const GOLD := Color("ffe27a")    # main colour
const PALE := Color("fff3c0")
const SHINE := Color("fffdf0")
const DEEP := Color("e8b84a")

const PLAY_HEIGHT := 144.0   # height of the action strip
const OVERSHOOT := 8.0
const LAND_OFFSET := 2.0

const HAMMER_OFFSET := Vector2(0.0, -34.0)   # hammer head, from the Cleric's origin

const FALL_TIME := 0.14      # beam reaches the hammer
const HOLD_TIME := 0.22      # hammer soaks up the light
const DRAIN_TIME := 0.14     # rest of the beam pours in
const BLESS_TIME := 1.10     # basking light on the party

const BEAM_WIDTH := 10.0
const LIGHT_SIZE := Vector2(28.0, 40.0)   # area lit around each hero
const DROPS := 12            # falling motes per hero
const DROP_SPEED := 1.3      # falls per second

var _caster: Combatant
var _on_impact: Callable
var _origin: Vector2
var _time: float = 0.0
var _blessed: bool = false
var _allies: Array[Dictionary] = []


static func play(caster: Combatant, on_impact: Callable) -> void:
	var fx := GloriousLightEffect.new()
	fx._caster = caster
	fx._on_impact = on_impact
	fx._origin = (caster.global_position + HAMMER_OFFSET).round()
	fx.top_level = true
	fx.z_index = 20
	
	var layer: Node = caster.get_tree().get_first_node_in_group(&"projectile_layer")
	if layer == null:
		layer = caster.get_parent()
	layer.add_child(fx)


func _process(delta: float) -> void:
	_time += delta
	
	if not _blessed and _time >= FALL_TIME + HOLD_TIME:
		_bless_party()
	
	# Keep the light on each hero
	for a in _allies:
		var ally = a["ally"]   # untyped on purpose: it may have been freed
		if is_instance_valid(ally) and not ally.is_dead:
			a["pos"] = ally.global_position
	
	queue_redraw()
	if _time >= FALL_TIME + HOLD_TIME + BLESS_TIME:
		queue_free()


func _bless_party() -> void:
	_blessed = true
	if not is_instance_valid(_caster):
		return
	
	for ally: Combatant in _caster.resolve_targets(AbilityData.Targets.PARTY):
		_allies.append({"ally": ally, "pos": ally.global_position})
		_on_impact.call(ally)


func _draw() -> void:
	_draw_hammer_beam(get_viewport_rect().size.y - PLAY_HEIGHT - OVERSHOOT)
	if _blessed:
		_draw_basking_light()


func _draw_hammer_beam(top: float) -> void:
	var drain: float = clampf((_time - FALL_TIME - HOLD_TIME) / DRAIN_TIME, 0.0, 1.0)
	
	if drain < 1.0:
		var fall: float = clampf(_time / FALL_TIME, 0.0, 1.0)
		var head: float = lerpf(top, _origin.y, fall * fall)   # speeds up as it drops
		var tail: float = lerpf(top, _origin.y, drain)
		var flicker: float = 2.0 if fmod(_time, 0.08) < 0.04 else 0.0
		_draw_beam(_origin.x, tail, head, BEAM_WIDTH + flicker, 1.0)
	
	if _time < FALL_TIME:
		return
	
	# Flare on the hammer: a four-point star that fades after the beam drains
	var since: float = _time - FALL_TIME
	var k: float = 1.0 - clampf((since - HOLD_TIME) / 0.35, 0.0, 1.0)
	if k <= 0.0:
		return
	var arm: float = roundf(lerpf(4.0, 14.0, clampf(since / 0.1, 0.0, 1.0)) * k)
	draw_rect(Rect2(_origin.x - arm, _origin.y - 1.0, arm * 2.0, 2.0), Color(PALE, k))
	draw_rect(Rect2(_origin.x - 1.0, _origin.y - arm, 2.0, arm * 2.0), Color(PALE, k))
	draw_rect(Rect2(_origin - Vector2(4.0, 4.0), Vector2(8.0, 8.0)), Color(GOLD, 0.6 * k))
	draw_rect(Rect2(_origin - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), Color(SHINE, k))


# Soft light pouring over each hero, only as big as their sprite
func _draw_basking_light() -> void:
	var t: float = _time - FALL_TIME - HOLD_TIME
	var fade_in: float = clampf(t / 0.2, 0.0, 1.0)
	var fade_out: float = clampf((BLESS_TIME - t) / 0.4, 0.0, 1.0)
	var alpha: float = fade_in * fade_out
	
	for a in _allies:
		var x: float = roundf(a["pos"].x)
		var feet: float = roundf(a["pos"].y + Hero.FX_FEET_Y + LAND_OFFSET)
		var top: float = feet - LIGHT_SIZE.y
		# The glow pours downward as it appears
		var height: float = roundf(LIGHT_SIZE.y * clampf(t / 0.25, 0.0, 1.0))
		
		# Three nested rects give soft edges; each gets shorter toward the outside
		for i in 3:
			var w: float = roundf(LIGHT_SIZE.x * (1.0 - i * 0.28))
			var inset: float = (2 - i) * 3.0
			if height > inset:
				draw_rect(Rect2(x - roundf(w * 0.5), top + inset, w, height - inset),
						Color(GOLD, 0.12 * alpha))
		
		# Motes of light raining down through the glow
		for i in DROPS:
			var phase: float = t * DROP_SPEED - fmod(i * 0.618, 1.0) * 0.7
			if phase < 0.0:
				continue
			var fall: float = fmod(phase, 1.0)
			var dx: float = roundf((fmod(i * 0.381, 1.0) - 0.5) * (LIGHT_SIZE.x - 4.0))
			var y: float = roundf(top + fall * (LIGHT_SIZE.y - 4.0))
			var strength: float = fade_out * sin(fall * PI)   # soft at both ends
			var color := SHINE if i % 3 == 0 else (PALE if i % 3 == 1 else DEEP)
			draw_rect(Rect2(x + dx, y, 1.0, 4.0), Color(color, strength))
		
		# Warm pool at the feet
		#draw_rect(Rect2(x - 10.0, feet - 2.0, 20.0, 2.0), Color(PALE, 0.8 * alpha))


# Soft glow, body, bright core
func _draw_beam(x: float, y_top: float, y_bottom: float, width: float, alpha: float) -> void:
	if y_bottom <= y_top:
		return
	var layers: Array = [
		[width + 4.0, Color(GOLD, 0.25 * alpha)],
		[width, Color(GOLD, 0.7 * alpha)],
		[roundf(width * 0.4), Color(SHINE, alpha)],
	]
	for layer in layers:
		var w: float = layer[0]
		draw_rect(Rect2(roundf(x - w * 0.5), roundf(y_top), w, roundf(y_bottom - y_top)),
				layer[1])
