class_name StageStartEffect
extends Node2D
## One-shot "STAGE x-y" banner over the action strip. Add as a child of World;
## it frees itself when done.

const VIEW := Vector2(320.0, 144.0)   # the action strip
const STRIP_TOP := 144.0              # strip's top edge in World space
const BANNER_Y := 60.0                # banner center, from the top of the strip

const COLOR_TEXT := Color("fff2a0")
const COLOR_EDGE := Color("f5a623")
const COLOR_BOSS := Color("ff5a7a")
const COLOR_DARK := Color("1a1c2c")

const DIM_ALPHA := 0.45
const BAND_ALPHA := 0.8
const HOLD_TIME := 1.1
const OUT_TIME := 0.3
const LINE_GAP := 8.0                 # space between the text and each line
const LINE_MARGIN := 16.0             # space between each line and the screen edge

var _chapter: int = 1
var _stage: int = 1


static func play(parent: Node, chapter: int, stage: int) -> StageStartEffect:
	var fx := StageStartEffect.new()
	fx._chapter = chapter
	fx._stage = stage
	parent.add_child(fx)
	return fx


func _ready() -> void:
	position = Vector2(0.0, STRIP_TOP)   # follows World when the panel collapses
	z_index = 100                        # above heroes, bars and level-up text
	
	var tag := ""
	if _stage == GameState.STAGES_PER_CHAPTER:
		tag = "BOSS"
	elif _stage == 5:
		tag = "MINI BOSS"
	
	var accent := COLOR_BOSS if tag != "" else COLOR_EDGE
	var center := Vector2(VIEW.x * 0.5, BANNER_Y)
	var band_h := 40.0 if tag != "" else 30.0
	
	var dim := _rect(self, Vector2.ZERO, VIEW, Color(COLOR_DARK, 0.0))
	
	# Dark band with colored edges; unfolds vertically from its middle.
	var band := _rect(self, Vector2(0.0, center.y - band_h * 0.5),
			Vector2(VIEW.x, band_h), Color(COLOR_DARK, BAND_ALPHA))
	band.pivot_offset = Vector2(0.0, band_h * 0.5)
	band.scale.y = 0.0
	_rect(band, Vector2.ZERO, Vector2(VIEW.x, 1.0), accent)
	_rect(band, Vector2(0.0, band_h - 1.0), Vector2(VIEW.x, 1.0), accent)
	
	# Text lives in its own node so it can slide as one piece.
	var text_root := Node2D.new()
	text_root.position.x = -VIEW.x
	add_child(text_root)
	
	var title_y := center.y - (5.0 if tag != "" else 0.0)
	var title := _label(text_root, "STAGE %d-%d" % [_chapter, _stage],
			16, COLOR_TEXT, title_y)
	if tag != "":
		_label(text_root, tag, 8, COLOR_BOSS, center.y + 11.0)
	
	# The ----- on each side, sized to fit around the title.
	var half_text := ceilf(title.get_minimum_size().x * 0.5) + LINE_GAP
	var line_w := maxf(0.0, center.x - half_text - LINE_MARGIN)
	
	var left := _rect(self, Vector2(center.x - half_text - line_w, title_y - 1.0),
			Vector2(line_w, 2.0), accent)
	left.pivot_offset.x = line_w   # grows outward, away from the text
	left.scale.x = 0.0
	
	var right := _rect(self, Vector2(center.x + half_text, title_y - 1.0),
			Vector2(line_w, 2.0), accent)
	right.scale.x = 0.0
	
	# Bright glints that race to the tips of the lines.
	var spark_l := _rect(self, Vector2(center.x - half_text - 6.0, title_y - 1.0),
			Vector2(6.0, 2.0), Color.WHITE)
	var spark_r := _rect(self, Vector2(center.x + half_text, title_y - 1.0),
			Vector2(6.0, 2.0), Color.WHITE)
	spark_l.modulate.a = 0.0
	spark_r.modulate.a = 0.0
	
	var tw := create_tween().set_parallel(true)
	
	# Intro: dim, unfold the band, slam the text in, then shoot the lines out.
	tw.tween_property(dim, "color:a", DIM_ALPHA, 0.2)
	tw.tween_property(band, "scale:y", 1.0, 0.18) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(text_root, "position:x", 0.0, 0.32).set_delay(0.08) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for line: ColorRect in [left, right]:
		tw.tween_property(line, "scale:x", 1.0, 0.25).set_delay(0.3) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for spark: ColorRect in [spark_l, spark_r]:
		var dir := -1.0 if spark == spark_l else 1.0
		tw.tween_property(spark, "modulate:a", 1.0, 0.05).set_delay(0.3)
		tw.tween_property(spark, "position:x",
				spark.position.x + dir * (line_w - 6.0), 0.25).set_delay(0.3) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	
	# Hold: the text drifts slowly while the glints fade.
	tw.chain().tween_property(text_root, "position:x", 6.0, HOLD_TIME)
	tw.tween_property(spark_l, "modulate:a", 0.0, 0.2)
	tw.tween_property(spark_r, "modulate:a", 0.0, 0.2)
	
	# Outro: text flies off to the right, everything else folds away.
	tw.chain().tween_property(text_root, "position:x", VIEW.x, OUT_TIME) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(left, "scale:x", 0.0, OUT_TIME)
	tw.tween_property(right, "scale:x", 0.0, OUT_TIME)
	tw.tween_property(band, "scale:y", 0.0, OUT_TIME).set_ease(Tween.EASE_IN)
	tw.tween_property(dim, "color:a", 0.0, OUT_TIME)
	
	tw.chain().tween_callback(queue_free)


func _rect(parent: Node, pos: Vector2, sz: Vector2, color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.position = pos
	r.size = sz
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE   # don't block enemy clicks
	parent.add_child(r)
	return r


func _label(parent: Node, text: String, font_size: int, color: Color,
		center_y: float) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)   # multiples of 8 stay crisp
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", COLOR_DARK)
	l.add_theme_constant_override("outline_size", 2)
	parent.add_child(l)   # add first so the theme font is used for measuring

	var h := l.get_minimum_size().y
	l.size = Vector2(VIEW.x, h)
	l.position = Vector2(0.0, roundf(center_y - h * 0.5))
	return l
