class_name CombatantData
extends Resource

@export_group("Stats")
@export var health: float = 30.0
@export var attack: float = 5.0
@export var defense: float = 0.0
@export var crit_chance: float = 0.05 # 0.05 = 5%
@export var crit_damage: float = 1.5 # multiplier
@export var attack_speed: float = 1.0 # multiplier
@export var strength: float = 0.0
@export var intelligence: float = 0.0
@export var agility: float = 0.0


func build_stats() -> StatBlock:
	var s := StatBlock.new()
	s.set_base(StatBlock.Stat.HEALTH, health)
	s.set_base(StatBlock.Stat.ATTACK, attack)
	s.set_base(StatBlock.Stat.DEFENSE, defense)
	s.set_base(StatBlock.Stat.CRIT_CHANCE, crit_chance)
	s.set_base(StatBlock.Stat.CRIT_DAMAGE, crit_damage)
	s.set_base(StatBlock.Stat.ATTACK_SPEED, attack_speed)
	s.set_base(StatBlock.Stat.STRENGTH, strength)
	s.set_base(StatBlock.Stat.INTELLIGENCE, intelligence)
	s.set_base(StatBlock.Stat.AGILITY, agility)
	return s
