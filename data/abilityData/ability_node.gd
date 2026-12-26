@tool   # lets the EditorScript generator create these in the editor
class_name AbilityNode
extends Resource
## One of the two upgrade options offered at a non-capstone ability rank.

enum Kind { STAT, PARAM }               # STAT: hero-wide stat. PARAM: this ability's params.
enum Format { PERCENT, FLAT, SECONDS }  # append-only, saved as ints in .tres

const NODE_RANKS := 4                   # ranks 1..4; rank 5 is the capstone
const STAT_SOURCE := &"nodes"

@export var id: StringName              # stored in saves, so don't rename after release
@export var display_name: String
@export_range(1, 4) var rank: int = 1
@export var kind: Kind = Kind.PARAM
@export var stat: StatBlock.Stat = StatBlock.Stat.EFFECT_CHANCE   # Kind.STAT only
@export var param: String = ""                                    # Kind.PARAM only
@export var value_per_level: float = 0.005
@export var format: Format = Format.PERCENT
@export var max_level: int = 5
@export var costs: Array[int] = [100, 500, 1000, 1500]   # 1->2, 2->3, 3->4, 4->5


# Cost of the next level, or -1 when maxed.
func upgrade_cost(level: int) -> int:
	if level >= max_level or costs.is_empty():
		return -1
	return costs[clampi(level - 1, 0, costs.size() - 1)]


func bonus_text(level: int) -> String:
	var v: float = value_per_level * level
	match format:
		Format.PERCENT:
			return "%+.1f%%" % (v * 100.0)
		Format.SECONDS:
			return "%+.1fs" % v
	var amount: String = String.num(v, 2)   # up to 2 decimals, e.g. +0.02
	return "+" + amount if v >= 0.0 else amount


# picks: { rank:int -> { "id": StringName, "level": int } }
static func apply_picks(data: AbilityData, ability_rank: int, picks: Dictionary,
		params: Dictionary, stats: StatBlock) -> void:
	for r: int in picks:
		if r > ability_rank:
			continue
		var pick: Dictionary = picks[r]
		var node: AbilityNode = data.find_node(pick["id"])
		if node == null:
			continue
		var total: float = node.value_per_level * mini(int(pick["level"]), node.max_level)
		if node.kind == Kind.STAT:
			stats.add_modifier(STAT_SOURCE, node.stat, total, 0.0)
		elif params.has(node.param):
			params[node.param] = float(params[node.param]) + total
			if node.param == "cooldown":
				params[node.param] = maxf(0.5, params[node.param])
		else:
			push_warning("Node '%s': '%s' has no param '%s'" % [node.id, data.display_name, node.param])
