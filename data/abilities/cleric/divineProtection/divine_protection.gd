class_name DivineProtection
extends AbilityData

@export var buff_color: Color = Color("b48cff")

const SHIELD_COLOR := Color("cdbeaf")


func base_params() -> Dictionary:
	var p := super.base_params()
	p.merge({
		"targets": float(Targets.PARTY),   # resolves non-empty whenever any ally lives
		"shield_percent": 2.0,             # absorb = caster INT * shield_percent
		"duration": 3.0,
	}, true)
	return p


func apply_level(params: Dictionary, rank: int) -> void:
	var steps := rank - 1
	params["shield_percent"] += 0.3 * steps
	params["duration"] += 0.5 * steps


# Support skill: has to work from behind the tank without an enemy in the Cleric's range.
func requires_enemy_in_range() -> bool:
	return false


# Hold the charge until a fight is actually happening.
func can_cast(caster: Combatant, _params: Dictionary) -> bool:
	return caster.frontmost_ally() != null \
			and not caster.resolve_targets(AbilityData.Targets.ALL_ENEMIES).is_empty()


func cast(caster: Combatant, params: Dictionary) -> void:
	var front := caster.frontmost_ally()   # can be the Cleric itself
	if front == null:
		return
	var amount: float = _stat(caster, StatBlock.Stat.INTELLIGENCE) * params["shield_percent"]
	front.add_shield(amount, params["duration"], SHIELD_COLOR)
	DivineProtectionEffect.play(front)


func describe(params: Dictionary) -> String:
	return "Shields the frontmost ally for %d%% of the Cleric's INT, absorbing damage for %.1fs. Can target the Cleric if it is in front." \
			% [roundi(params["shield_percent"] * 100.0), params["duration"]]
