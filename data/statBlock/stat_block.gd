class_name StatBlock
extends RefCounted

enum Stat { 
		HEALTH, ATTACK, DEFENSE, 
		CRIT_CHANCE, CRIT_DAMAGE, 
		ATTACK_SPEED, STRENGTH, 
		INTELLIGENCE, AGILITY, 
		EFFECT_CHANCE, CRIT_VULN,
		MOVE_SPEED, COOLDOWN_RATE
	}

var _base: Dictionary = {} # Stat -> float
var _mods: Dictionary = {} # source name -> { Stat: Vector2(flat, percent) }
var _cache: Dictionary = {}
var _mults: Dictionary = {}   # source -> { Stat: float }


func set_base(stat: Stat, value: float) -> void:
	_base[stat] = value
	_cache.clear()


# One entry per source ("level", "weapon", "upgrade_3"), so a source can be replaced or removed.
func set_modifier(source: StringName, stat: Stat, flat: float, percent: float = 0.0) -> void:
	if not _mods.has(source):
		_mods[source] = {}
	_mods[source][stat] = Vector2(flat, percent)
	_cache.clear()


func add_modifier(source: StringName, stat: Stat, flat: float, percent: float = 0.0) -> void:
	if not _mods.has(source):
		_mods[source] = {}
	var cur: Vector2 = _mods[source].get(stat, Vector2.ZERO)
	_mods[source][stat] = cur + Vector2(flat, percent)
	_cache.clear()


func set_multiplier(source: StringName, stat: Stat, mult: float) -> void:
	if not _mults.has(source):
		_mults[source] = {}
	_mults[source][stat] = mult
	_cache.clear()


func remove_source(source: StringName) -> void:
	_mods.erase(source)
	_mults.erase(source)
	_cache.clear()


func get_stat(stat: Stat) -> float:
	if _cache.has(stat):
		return _cache[stat]
	var flat: float = float(_base.get(stat, 0.0))
	var pct: float = 0.0
	for source in _mods:
		var m: Dictionary = _mods[source]
		if m.has(stat):
			flat += m[stat].x
			pct += m[stat].y
	
	var value: float = flat * (1.0 + pct)
	for source in _mults:
		if _mults[source].has(stat):
			value *= _mults[source][stat]
	_cache[stat] = value
	return value
