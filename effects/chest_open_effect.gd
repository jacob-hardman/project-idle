class_name ChestOpenEffect
extends Node2D
## One-shot chest-open visual: light burst, then reward orbs. Frees itself.
## Add as a child of the HUD, positioned at the chest button's center.

const COLOR_GOLD := Color("ffe066")
const COLOR_KEY := Color("5df2e8")   # cool aqua, distinct from the rarity colors

# Same order as GearItem.Rarity and hud.gd RARITY_COLORS.
const RARITY_COLORS: Array[Color] = [
	Color("c8c8c8"), Color("4cd964"), Color("4a90e2"), Color("b45ce6"),
	Color("f5a623"), Color("4ae0d0"), Color("ff5a7a"),
]

const GLOW_SIZE := 64
const BASE_RAYS := 8
const RAY_LENGTH := 30.0
const GOLD_ORBS := 3
const MAX_GEAR_ORBS := 5
const BURST_TIME := 0.2
const HOLD_TIME := 0.12
const FLY_TIME := 0.35
const STAGGER := 0.025
const LIFETIME := 1.2
const DROP_DISTANCE := 45.0
const DROP_TIME := 0.1
const BOUNCE_HEIGHT := 20.0
const BOUNCE_TIME := 0.08

static var _glow_tex: GradientTexture2D
static var _orb_tex: ImageTexture
static var _add_mat: CanvasItemMaterial

var _result: Dictionary
var _targets: Dictionary      # "gold" / "gear" / "key" -> Vector2 (canvas position), optional
var _light: Color = Color("ffe9a8")
var _best_rarity: int = 0


## targets is optional: orbs fly to these positions instead of floating up.
static func play(parent: Node, center: Vector2, result: Dictionary,
		glow_color: Color = Color("ffe9a8"), targets: Dictionary = {}) -> ChestOpenEffect:
	var fx := ChestOpenEffect.new()
	fx._result = result
	fx._light = glow_color
	fx._targets = targets
	fx.position = center
	parent.add_child(fx)
	return fx


func _ready() -> void:
	var orbs: Array[Dictionary] = _collect_orbs()
	
	# Big drops tint the light toward their rarity color.
	if _best_rarity >= 3:
		_light = _light.lerp(RARITY_COLORS[_best_rarity], 0.4)
	
	_build_glow()
	_build_rays()
	_spawn_orbs(orbs)
	
	var life := create_tween()
	life.tween_interval(LIFETIME)
	life.tween_callback(queue_free)


# --- Reward list ---

func _collect_orbs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	
	if float(_result.get("gold", 0.0)) > 0.0:
		for i in GOLD_ORBS:
			out.append({"color": COLOR_GOLD, "scale": 1.0, "halo": false, "kind": "gold"})
	
	var gear: Array = _result.get("gear", [])
	for item in gear:   # best rarity considers every item, not just the orbs shown
		_best_rarity = maxi(_best_rarity, clampi(int(item.rarity), 0, RARITY_COLORS.size() - 1))
	for i in mini(gear.size(), MAX_GEAR_ORBS):
		var r: int = clampi(int(gear[i].rarity), 0, RARITY_COLORS.size() - 1)
		out.append({"color": RARITY_COLORS[r], "scale": 1.0 + 0.15 * r, "halo": r >= 2, "kind": "gear"})
	
	if int(_result.get("key_count", 0)) > 0:
		out.append({"color": COLOR_KEY, "scale": 1.5, "halo": true, "kind": "key"})
	
	return out


# --- Light ---

func _build_glow() -> void:
	var glow := Sprite2D.new()
	glow.texture = _get_glow_tex()
	glow.material = _get_additive()
	glow.modulate = _light
	glow.scale = Vector2.ONE * 0.3
	add_child(glow)
	
	var peak: float = 1.0 + 0.2 * _best_rarity
	var tw := create_tween().set_parallel(true)
	tw.tween_property(glow, "scale", Vector2.ONE * peak, 0.15) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(glow, "modulate:a", 0.0, 0.3).set_delay(0.1)


func _build_rays() -> void:
	var count: int = BASE_RAYS + 2 * _best_rarity
	var length: float = RAY_LENGTH * (1.0 + 0.15 * _best_rarity)
	
	var rays := Node2D.new()
	rays.scale = Vector2.ONE * 0.3
	add_child(rays)
	
	for i in count:
		var ray := Polygon2D.new()
		ray.polygon = PackedVector2Array([
			Vector2(0.0, -2.0), Vector2(length, 0.0), Vector2(0.0, 2.0),
		])
		ray.vertex_colors = PackedColorArray([
			Color(_light, 0.9), Color(_light, 0.0), Color(_light, 0.9),
		])
		ray.material = _get_additive()
		ray.rotation = TAU * i / count + randf_range(-0.08, 0.08)
		rays.add_child(ray)
	
	var tw := create_tween().set_parallel(true)
	tw.tween_property(rays, "scale", Vector2.ONE, 0.2) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(rays, "rotation", 0.35, 0.5)
	tw.tween_property(rays, "modulate:a", 0.0, 0.3).set_delay(0.15)


# --- Orbs ---

func _spawn_orbs(orbs: Array[Dictionary]) -> void:
	var n: int = orbs.size()
	
	for i in n:
		var o: Dictionary = orbs[i]
		var kind: String = o["kind"]
		var orb_scale: float = o["scale"]
		
		# Fan out across the upper half.
		var t: float = 0.5 if n == 1 else float(i) / float(n - 1)
		var angle: float = deg_to_rad(lerpf(-155.0, -25.0, t)) \
				+ randf_range(-0.08, 0.08)
		var burst_pos: Vector2 = Vector2.from_angle(angle) \
				* randf_range(22.0, 34.0)
		
		# Each orb gets a slightly different downward distance.
		var drop_pos: Vector2 = burst_pos + Vector2(
			randf_range(-5.0, 5.0),
			DROP_DISTANCE + randf_range(-4.0, 4.0)
		)
		
		var orb: Sprite2D = _make_orb(o)
		orb.scale = Vector2.ZERO
		add_child(orb)
		
		var delay: float = i * STAGGER \
				+ (0.08 if kind == "key" else 0.0)
		
		var tw := create_tween()
		
		# 1. Initial burst outward.
		tw.tween_interval(delay)
		tw.tween_property(
			orb,
			"position",
			burst_pos,
			BURST_TIME
		).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		
		tw.parallel().tween_property(
			orb,
			"scale",
			Vector2.ONE * orb_scale,
			BURST_TIME
		)
		
		# 2. Drop downward.
		tw.tween_property(
			orb,
			"position",
			drop_pos,
			DROP_TIME
		).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		
		# 3. Small bounce upward.
		var bounce_pos: Vector2 = drop_pos + Vector2(0.0, -BOUNCE_HEIGHT)
		
		tw.tween_property(
			orb,
			"position",
			bounce_pos,
			BOUNCE_TIME
		).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		
		# 4. Settle back down.
		tw.tween_property(
			orb,
			"position",
			drop_pos,
			BOUNCE_TIME
		).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)

		# 5. Brief pause before collection.
		#tw.tween_interval(HOLD_TIME)
		
		# 6. Fly toward the reward destination.
		if _targets.get(kind) is Vector2:
			var fly_to: Vector2 = to_local(_targets[kind])
			
			tw.tween_property(
				orb,
				"position",
				fly_to,
				FLY_TIME
			).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			
			tw.parallel().tween_property(
				orb,
				"scale",
				Vector2.ONE * 0.5,
				FLY_TIME
			)
		else:
			tw.tween_property(
				orb,
				"position",
				drop_pos + Vector2(0.0, -10.0),
				FLY_TIME
			)
			
			tw.parallel().tween_property(
				orb,
				"modulate:a",
				0.0,
				FLY_TIME
			)
		
		tw.tween_callback(orb.queue_free)


func _make_orb(o: Dictionary) -> Sprite2D:
	var color: Color = o["color"]
	var orb := Sprite2D.new()
	orb.texture = _get_orb_tex()
	orb.modulate = color
	orb.z_index = 1
	
	if o["halo"]:
		var halo := Sprite2D.new()
		halo.texture = _get_glow_tex()
		halo.material = _get_additive()
		halo.modulate = Color(1.0, 1.0, 1.0, 0.55)   # inherits the orb's color
		halo.scale = Vector2.ONE * 0.25
		halo.show_behind_parent = true
		orb.add_child(halo)
	return orb


# --- Shared resources (built once) ---

static func _get_glow_tex() -> GradientTexture2D:
	if _glow_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1.0, 1.0, 1.0, 0.9))
		g.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
		_glow_tex = GradientTexture2D.new()
		_glow_tex.gradient = g
		_glow_tex.fill = GradientTexture2D.FILL_RADIAL
		_glow_tex.fill_from = Vector2(0.5, 0.5)
		_glow_tex.fill_to = Vector2(1.0, 0.5)
		_glow_tex.width = GLOW_SIZE
		_glow_tex.height = GLOW_SIZE
	return _glow_tex


static func _get_orb_tex() -> ImageTexture:
	if _orb_tex == null:
		var img := Image.create(5, 5, false, Image.FORMAT_RGBA8)
		for y in 5:
			for x in 5:
				var d: float = Vector2(x - 2, y - 2).length()
				if d <= 1.5:
					img.set_pixel(x, y, Color.WHITE)
				elif d <= 2.2:
					img.set_pixel(x, y, Color(1.0, 1.0, 1.0, 0.5))
		_orb_tex = ImageTexture.create_from_image(img)
	return _orb_tex


static func _get_additive() -> CanvasItemMaterial:
	if _add_mat == null:
		_add_mat = CanvasItemMaterial.new()
		_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _add_mat
