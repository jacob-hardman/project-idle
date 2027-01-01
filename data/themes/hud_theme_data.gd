class_name HudThemeData
extends Resource
## One selectable HUD look. Add a theme by adding a .tres in res://data/themes/.

enum Shape { NONE, DOT, HEART, PETAL, LEAF, SPARK, DUST, RAIN, STORM, SUNRAYS, FOX, CAT, WOLF, FISH, DIAMOND, NIGHTMARE }
enum Frame { NONE, SUN, VOID, FIRE, LOVE, BLOSSOM, BAMBOO, WESTERN, MECH, RAIN, SNOW, STORM, FOX, CAT, WOLF, AQUARIUM, DIAMOND, NIGHTMARE }

const DIR := "res://data/themes/"

@export var id: StringName
@export var display_name: String
@export var sort_order: int = 0
@export var use_project_theme: bool = false   # true = keep hud_theme.tres untouched
@export var frame_style: Frame = Frame.NONE

@export_group("Palette")
@export var bg_dark: Color
@export var panel: Color
@export var button: Color
@export var hover: Color
@export var border: Color
@export var accent: Color      # headings, primary stat, bar fill
@export var text: Color
@export var dim_text: Color

@export_group("Ambience")
@export var particle_shape: Shape = Shape.NONE
@export var particle_color: Color
@export var particle_count: int = 0
@export var particle_velocity: Vector2   # px per second; negative y rises

@export_group("Unlock")
@export var cost: int = 0              # bits
@export var required_stage: int = 0    # GameState.stage_index() of best stage


static func all() -> Array[HudThemeData]:
	var out: Array[HudThemeData] = []
	for file in DirAccess.get_files_at(DIR):
		var clean := file.trim_suffix(".remap")   # exported builds
		if clean.ends_with(".tres"):
			out.append(load(DIR + clean) as HudThemeData)
	out.sort_custom(func(a, b): return a.sort_order < b.sort_order)
	return out


static func by_id(theme_id: StringName) -> HudThemeData:
	var list := all()
	for t in list:
		if t.id == theme_id:
			return t
	return list[0]
