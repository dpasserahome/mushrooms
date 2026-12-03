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
		"model": "res://art/fungus/fungus_01_low.gltf",
		"height": MUSHROOM_HEIGHT,
		"min_count": 1,
		"max_count": 3,
		"scale_min": 0.85,
		"scale_max": 1.15,
	},
	{
		"model": "res://art/fungus/fungus_02_low.gltf",
		"height": MUSHROOM_HEIGHT * 0.65,
		"min_count": 0,
		"max_count": 2,
		"scale_min": 0.85,
		"scale_max": 1.15,
	},
	{
		"model": "res://art/fungus/fungus_03_low.gltf",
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

## Whether the camera's grid position (X, Y) readout is visible when the game starts.
const SHOW_GRID_POSITION_DEFAULT := false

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

## 3D fence model placed along the outer sides of the grid.
const FENCE_MODEL := "res://art/walls/fence_01.glb"

## Which outer side of the grid is left open (no fence wall).
## The other three sides are fenced.
const FENCE_OPEN_SIDE := CellGrid.NORTH

## Extra width beyond one cell, in metres, so adjacent end posts overlap cleanly
## and corners meet without leaving a gap.
const FENCE_WIDTH_OVERLAP := 0.14

## Total height of a fence section (including posts), in metres.
## At 1.24 m, the planks sit near panel height (1.125 m) and posts rise slightly above.
const FENCE_HEIGHT := 1.24

## How far outside the cell boundary the fence centre sits, in metres,
## so the front surface stays just behind the optional wall-texture panels.
const FENCE_WALL_OFFSET := 0.068

## How far the bottom of the fence sinks into the floor, in metres, to prevent gaps.
const FENCE_GROUND_SINK := 0.02

## Tiny alternating depth shift between neighbouring sections, in metres,
## so overlapping end posts never flicker.
const FENCE_DEPTH_JITTER := 0.004

## Size in metres of broad weathering patches that flow across all sections on a side.
## Chosen not to divide evenly into CELL_SIZE so patterns drift across seams.
const FENCE_MACRO_SCALE := 2.9

## Strength of broad diagonal dappled light and shadow across each wall side.
const FENCE_SHADE_STRENGTH := 0.26

## Strength of dry silvered-wood vs wet dark-wood patina across each wall side.
const FENCE_PATINA_STRENGTH := 0.28

## Strength of continuous mossy/lichen weathering veil spanning across fence joints.
const FENCE_MOSS_STRENGTH := 0.30

## Strength of subtle vertical rain-stain streaks in world space.
const FENCE_STREAK_STRENGTH := 0.12

## Height in metres and darkening strength of the wavy damp band near the forest floor.
const FENCE_GROUND_DAMP_HEIGHT := 0.36
const FENCE_GROUND_DAMP_STRENGTH := 0.32

## Overall brightness multiplier for the fence wall texture.
const FENCE_BRIGHTNESS := 1.24

## Starting number for fence weathering noise.
const FENCE_SEED := 1

## Side of the grid opposite the fenceless edge (the back of the scene).
const FENCE_BACK_SIDE := (FENCE_OPEN_SIDE + 2) % 4

## 3D furniture models placed in specific grid cells.
## Later, placement will come from the map file.
## - height: target height of the model in metres (scaled evenly on all axes).
## - facing: direction the front (door, +Z in model space) faces.
## - yaw_offset: extra turn in degrees (+ is counterclockwise when viewed from above).
## - ground_sink: how far the base sinks into the floor, in metres, to prevent gaps.
## - blocks_cell: whether the player is blocked from stepping into this cell.
## - dark_interior: whether to block light inside the hollow model and darken inner surfaces.
const FURNITURE_ITEMS := [
	{
		"name": "Playhouse",
		"model": "res://art/furniture/playhouse.glb",
		"cell": Vector2i(2, 2),
		"height": 1.05,
		"facing": CellGrid.WEST,
		"yaw_offset": 15.0,
		"ground_sink": 0.015,
		"blocks_cell": true,
		"dark_interior": true,
	},
]

## Overall brightness multiplier for furniture models.
const FURNITURE_BRIGHTNESS := 1.0

## How strongly inward-facing interior surfaces of furniture darken (0 = none, 1 = pitch black).
const FURNITURE_INTERIOR_DARKNESS := 0.90

## Extra clearance around furniture footprints, in metres, so mushrooms don't clip into them.
const FURNITURE_MUSHROOM_CLEARANCE := 0.08

## Moonlight directional light settings (cool silver-blue light from the northeast night sky).
const MOON_COLOR := Color(0.76, 0.85, 1.0, 1.0)
const MOON_ENERGY := 1.6
const MOON_PITCH := -38.0
const MOON_YAW := 132.0
const MOON_SHADOW_MAX_DISTANCE := 16.0
const MOON_SHADOW_BLUR := 1.5
const MOON_SHADOW_BIAS := 0.03
const MOON_SHADOW_NORMAL_BIAS := 1.0

## Cool night-sky ambient fill so shadowed sides stay readable in blue gloom while interiors stay dark.
const AMBIENT_LIGHT_COLOR := Color(0.32, 0.44, 0.66, 1.0)
const AMBIENT_LIGHT_ENERGY := 0.25
