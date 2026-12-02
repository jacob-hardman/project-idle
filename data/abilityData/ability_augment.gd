class_name AbilityAugment
extends Resource

enum Mode { ADD, MULTIPLY, SET }

@export var id: StringName
@export var group: StringName
@export var display_name: String
@export_multiline var description: String
@export var required_level: int = 1
@export var param: StringName # which key it changes, e.g. "crit_bonus"
@export var mode: Mode = Mode.ADD
@export var value: float = 0.0


func apply(params: Dictionary) -> void:
	var cur: float = float(params.get(param, 0.0))
	match mode:
		Mode.ADD: params[param] = cur + value
		Mode.MULTIPLY: params[param] = cur * value
		Mode.SET: params[param] = value
