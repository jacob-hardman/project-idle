class_name CombatantData
extends Resource

@export_group("Stats")
@export var health: float = 10.0
@export var attack: float = 1.0
@export var defense: float = 1.0
@export var crit_chance: float = 0.05 # 0.05 = 5%
@export var crit_damage: float = 1.5 # multiplier
@export var attack_speed: float = 1.0 # multiplier
@export var effect_chance: float = 0.1   # 0.25 = 25%
@export var strength: float = 0.0
@export var intelligence: float = 0.0
@export var agility: float = 0.0

@export_group("Projectile")
@export var projectile_scene: PackedScene     # leave empty for melee
@export var projectile_speed: float = 260.0
@export var muzzle_offset: Vector2 = Vector2(10.0, -20.0)   # from the feet, in facing direction


func build_stats() -> StatBlock:
	var s := StatBlock.new()
	s.set_base(StatBlock.Stat.HEALTH, health)
	s.set_base(StatBlock.Stat.ATTACK, attack)
	s.set_base(StatBlock.Stat.DEFENSE, defense)
	s.set_base(StatBlock.Stat.CRIT_CHANCE, crit_chance)
	s.set_base(StatBlock.Stat.CRIT_DAMAGE, crit_damage)
	s.set_base(StatBlock.Stat.ATTACK_SPEED, attack_speed)
	s.set_base(StatBlock.Stat.EFFECT_CHANCE, effect_chance)
	s.set_base(StatBlock.Stat.MOVE_SPEED, 1.0)
	
	s.set_base(StatBlock.Stat.STRENGTH, strength)
	s.set_base(StatBlock.Stat.INTELLIGENCE, intelligence)
	s.set_base(StatBlock.Stat.AGILITY, agility)
	
	return s
