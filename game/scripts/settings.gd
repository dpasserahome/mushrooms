class_name GameSettings
## All tunable values for the prototype, kept in one place.
## Distances are in metres. Times are in seconds. Angles are in degrees.

## Width and depth of one grid cell.
const CELL_SIZE := 2.0

## Shape of the screen and of each panel: width divided by height (16:9).
## The window size in project.godot should match it.
const ASPECT := 16.0 / 9.0

## Height of each panel. Panels stand on the floor (height 0).
## Panels have the same shape as the screen, so the panel in front of the camera fills it.
const PANEL_HEIGHT := CELL_SIZE / ASPECT

## Height of the camera above the floor: the middle of the panels.
const CAMERA_HEIGHT := PANEL_HEIGHT / 2.0

## Field of view, side to side: how much of the scene the camera takes in.
## The panel in front of the camera is half a cell away and one cell wide, so at 90°
## it fills the screen from edge to edge.
const FIELD_OF_VIEW := 90.0

## How long one step forward or back takes.
const STEP_TIME := 0.35

## How long one 90° turn takes.
const TURN_TIME := 0.3

## Panels closer than this are fully visible.
const FADE_START := 2.0

## Panels farther than this are fully invisible. Between the two they fade.
const FADE_END := 8.0

## Picture used on every panel for now.
const PLACEHOLDER_PANEL := "res://art/panels/placeholder.png"

## Base height of a reference mushroom: a tenth of the panel height (the height of a cell).
const MUSHROOM_HEIGHT := PANEL_HEIGHT / 10.0

## Mushroom models scattered on cell floors. This is a test: placement is random for now.
## Each entry sets the model file, its base height, how many appear per cell (min to max),
## and the random scale range around its base height.
const MUSHROOM_TYPES := [
	{
		"model": "res://models/mushroom_01.glb",
		"height": MUSHROOM_HEIGHT,
		"min_count": 1,
		"max_count": 3,
		"scale_min": 0.85,
		"scale_max": 1.15,
	},
	{
		"model": "res://models/mushroom_02.glb",
		"height": MUSHROOM_HEIGHT * 0.65,
		"min_count": 0,
		"max_count": 2,
		"scale_min": 0.85,
		"scale_max": 1.15,
	},
	{
		"model": "res://models/mushroom_03.glb",
		"height": MUSHROOM_HEIGHT * 0.75,
		"min_count": 0,
		"max_count": 2,
		"scale_min": 0.85,
		"scale_max": 1.15,
	},
]

## Mushrooms stay at least this far from a cell's walls, so they don't poke through panels.
const MUSHROOM_WALL_GAP := 0.1

## Mushrooms in the same cell try to stay at least this far apart (centre to centre).
const MUSHROOM_SPACING := 0.2

## Starting number for the random placement. The same number gives the same layout every run.
## Change it to get a different layout.
const MUSHROOM_SEED := 1

## Whether the cell wall textures are visible when the game starts.
const WALL_TEXTURES_DEFAULT := false

## Whether the polygon count and FPS readout is visible when the game starts.
const SHOW_STATS_DEFAULT := false

## Four square forest floor photos blended together by the floor shader.
const FLOOR_TEXTURES := [
	"res://art/floor/forest_05.png",
	"res://art/floor/forest_06.png",
	"res://art/floor/forest_07.png",
	"res://art/floor/forest_08.png",
]

## Distance between centres of overlapping hexagonal floor patches, in metres.
const FLOOR_PATCH_SIZE := 0.7

## How much of each square photo a patch uses (radius from centre, max 0.48).
## The first image has slightly bigger leaves, so a larger radius shrinks them to match.
const FLOOR_UV_RADIUS_FIRST := 0.44
const FLOOR_UV_RADIUS_REST := 0.35

## How strongly raised shapes (leaves, moss) win over dark soil where patches meet.
const FLOOR_HEIGHT_CONTRAST := 0.9

## Softness of the join between overlapping floor patches (smaller is crisper; max 0.45).
const FLOOR_BLEND_DEPTH := 0.24

## Size in metres and strength of gentle large-scale light/dark shading across the whole floor.
const FLOOR_MACRO_SCALE := 3.5
const FLOOR_MACRO_STRENGTH := 0.14

## Overall brightness multiplier for the floor photos.
const FLOOR_BRIGHTNESS := 1.2

## Starting number for random floor patch choices and rotations.
const FLOOR_SEED := 1
