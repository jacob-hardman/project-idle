class_name AbilityData
extends Resource

enum Slot { SKILL, ULT, BASIC }
enum Targets { SELF, PARTY, TARGET, ALL_ENEMIES }
enum ChargeMode { ATTACKS, TIME, HOOKS }

const PARAM_LABELS := {
	"damage_mult": "DMG", "heal_percent": "HEAL", 
	"crit_bonus": "CRIT", "crit_dmg_bonus": "CRIT DMG", 
	"reduction": "ARMOR BREAK", "splash_mult": "SPLASH",
	"effect_duration": "EFFECT TIME", "duration": "DURATION", 
	"int_percent": "BUFF", "cooldown": "COOLDOWN", 
	"burn_percent": "BURN", "str_bonus": "STR", 
	"aspd_bonus": "ATK SPD", "heal_ratio": "LEECH", 
	"party_heal": "PARTY HEAL", "revive_hp": "REVIVE HP",
	"shield_percent": "SHIELD", "bonus_mult": "BONUS SHOT",
	"extra_shots": "BONUS ARROWS",
}
const SECONDS_KEYS := ["duration", "effect_duration", "cooldown"]

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var color: Color = Color("5D9FDE")
@export var max_level: int = 5

@export var augments: Array[AbilityAugment] = []
@export var nodes: Array[AbilityNode] = []

@export var attacks_to_charge: int = 8
@export var slot: Slot = Slot.SKILL
@export var unlock_level: int = 1
@export var rank_levels: Array[int] = [1, 5, 10, 15, 20]   # hero level needed for ranks 1..5; 0 = locked
@export var charge_mode: ChargeMode = ChargeMode.ATTACKS
@export var cooldown: float = 8.0   # seconds to fill, used when charge_mode is TIME
@export var show_bar: bool = true


# Starting values. Subclasses extend this with their own keys.
func base_params() -> Dictionary:
	return {
		"attacks_to_charge": float(attacks_to_charge), 
		"targets": float(Targets.SELF),
		"cooldown": cooldown
	}


# Per-level scaling. Subclasses override.
func apply_level(_params: Dictionary, _level: int) -> void:
	pass


func modify_damage(_caster: Combatant, dmg: float, _p: Dictionary) -> float:
	return dmg


func on_basic_hit(_caster: Combatant, _victim: Combatant, _dmg: float, _state: AbilityState) -> void:
	pass


func on_attack_landed(_caster: Combatant, _state: AbilityState) -> void:
	pass


func on_hit_taken(_caster: Combatant, _state: AbilityState) -> void:
	pass


func cast(_caster: Combatant, _params: Dictionary) -> void:
	pass


func describe(_params: Dictionary) -> String:
	return description


func params_at(rank: int) -> Dictionary:
	var p := base_params()
	if rank > 0:
		apply_level(p, rank)
	return p


# "DMG +12%, HEAL +2%" for the step from rank-1 to rank
func rank_gain_text(rank: int) -> String:
	var prev := params_at(rank - 1)
	var cur := params_at(rank)
	var parts: PackedStringArray = []
	for key in cur:
		var delta: float = float(cur[key]) - float(prev.get(key, 0.0))
		if absf(delta) < 0.0001:
			continue
		var label: String = PARAM_LABELS.get(key, String(key).replace("_", " ").to_upper())
		if key in SECONDS_KEYS:
			parts.append("%s %+.1fs" % [label, delta])
		elif absf(delta) < 1.0:
			parts.append("%s %+d%%" % [label, roundi(delta * 100.0)])
		else:
			parts.append("%s %+.1f" % [label, delta])
	return ", ".join(parts)


func _stat(caster: Combatant, stat: StatBlock.Stat) -> float:
	return caster.stats.get_stat(stat)


# Optional gate for TIME abilities. Default: always castable.
func can_cast(_caster: Combatant, _params: Dictionary) -> bool:
	return true


# Offensive abilities need an enemy in range. Support abilities override to false.
func requires_enemy_in_range() -> bool:
	return true


func find_node(node_id: StringName) -> AbilityNode:
	for n in nodes:
		if n.id == node_id:
			return n
	return null


func nodes_for_rank(rank: int) -> Array[AbilityNode]:
	var out: Array[AbilityNode] = []
	for n in nodes:
		if n.rank == rank:
			out.append(n)
	return out
