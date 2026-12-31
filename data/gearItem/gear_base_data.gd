class_name GearBaseData
extends Resource

@export var id: StringName
@export var display_name: String
@export var slot: GearItem.Slot
@export var icon: Texture2D
@export var weapon_stat: StatBlock.Stat = StatBlock.Stat.STRENGTH
@export var drop_weight: float = 1.0
@export var set_id: StringName = &""
