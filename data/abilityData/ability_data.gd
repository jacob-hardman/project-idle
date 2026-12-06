class_name AbilityData
extends Resource

enum Slot { SKILL, ULT, BASIC }
enum Targets { SELF, PARTY, TARGET, ALL_ENEMIES }

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var color: Color = Color("5D9FDE")
@export var max_level: int = 10
@export var augments: Array[AbilityAugment] = []
@export var attacks_to_charge: int = 8
@export var slot: Slot = Slot.SKILL
@export var rank_levels: Array[int] = [1, 5, 10, 15, 20]   # hero level needed for ranks 1..5; 0 = locked


# Starting values. Subclasses extend this with their own keys.
func base_params() -> Dictionary:
	return {"attacks_to_charge": float(attacks_to_charge), "targets": float(Targets.SELF)}


# Per-level scaling. Subclasses override.
func apply_level(_params: Dictionary, _level: int) -> void:
	pass


func modify_damage(_caster: Combatant, dmg: float, _p: Dictionary) -> float:
	return dmg


func on_attack_landed(_caster: Combatant, _state: AbilityState) -> void:
	pass


func on_hit_taken(_caster: Combatant, _state: AbilityState) -> void:
	pass


func cast(_caster: Combatant, _params: Dictionary) -> void:
	pass


func describe(_params: Dictionary) -> String:
	return description
