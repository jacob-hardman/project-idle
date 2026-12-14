class_name BackdropLayer
extends Node2D

var factor: float = 0.0
var drift: float = 0.0
var _tex_w: float = 1.0
var _offset: float = 0.0
var _sprite: Sprite2D


func setup(d: BackdropLayerData, view_w: float) -> void:
	factor = d.factor
	drift = d.drift
	_tex_w = float(d.texture.get_width())
	position.y = d.y
	
	_sprite = Sprite2D.new()
	_sprite.texture = d.texture
	_sprite.centered = false
	_sprite.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_sprite.region_enabled = true
	_sprite.region_rect = Rect2(0, 0, view_w + _tex_w, d.texture.get_height())
	add_child(_sprite)
	_apply()


func advance(dx: float) -> void:        # called by World only while scrolling
	_offset = fposmod(_offset + dx * factor, _tex_w)
	_apply()


func _process(delta: float) -> void:    # ambient drift (clouds), independent of combat
	if drift == 0.0:
		return
	_offset = fposmod(_offset + drift * delta, _tex_w)
	_apply()


func _apply() -> void:
	_sprite.position.x = -floorf(_offset)
