class_name BackdropLayerData
extends Resource

@export var texture: Texture2D          # seamless horizontally
@export_range(0.0, 1.0, 0.01) var factor: float = 0.3   # 0 = static, 1 = same as ground
@export var drift: float = 0.0          # px/s, keeps moving even during fights (clouds)
@export var y: float = 144.0            # top of the texture in World space
