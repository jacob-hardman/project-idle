class_name GearBaseData
extends Resource

@export var id: StringName                  # saved on items, so don't rename later
@export var display_name: String
@export var slot: GearItem.Slot
@export var icon: Texture2D                 # 16x16
@export var weapon_stat: StatBlock.Stat = StatBlock.Stat.STRENGTH   # weapons only
@export var drop_weight: float = 1.0
@export var set_id: StringName = &""        # for set bonuses later
