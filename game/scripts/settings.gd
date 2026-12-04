class_name GameSettings
## All tunable values for the prototype, kept in one place.
## Distances are in metres. Times are in seconds. Angles are in degrees.

# ==============================================================================
# DEBUG: FLOOR & FENCE DECAY GRADIENT
# Quickly adjust where clean grass/fence turns into rot approaching the house.
# ==============================================================================

## Where the transition from clean to affected starts along the north-south axis
## (0.0 = north / house edge, 1.0 = south fence edge). 0.90 starts almost at the south edge.
const DECAY_GRADIENT_START := 0.85

## How long the transition lasts as a share of the north-south grid length (0.25 = 25%).
## Full rot begins at DECAY_GRADIENT_START - DECAY_GRADIENT_LENGTH.
const DECAY_GRADIENT_LENGTH := 0.25

## Rotation of the dividing line in degrees (0 = straight east-west; + or - tilts diagonally).
const DECAY_GRADIENT_ANGLE_DEG := 10.0

## How strongly the dividing line curves and breaks into uneven patches (0 = straight line).
const DECAY_GRADIENT_WIGGLE := 0.16

## Size in metres of the sweeping bends and lobes along the dividing line.
const DECAY_GRADIENT_WIGGLE_SCALE := 3.0

# ==============================================================================
# DEBUG: SPORE MIST COLOR & GLOW
# Quickly switch the spore mist color preset or adjust its glow brightness.
# Presets: "rust_red", "sickly_green", "yellow_ochre"
# Glow: 0.0 = off, 1.0 = default, 2.0 = twice as bright (accepts any number >= 0.0).
# ==============================================================================

const SPORE_COLOR_PRESET := "yellow_ochre"
const SPORE_GLOW_STRENGTH := 1.25

# ==============================================================================

## Width and depth of one grid cell.
const CELL_SIZE := 2.0

## Shape of the screen and of each panel: width divided by height (16:9).
## The window size in project.godot should match it.
const ASPECT := 16.0 / 9.0

## Height of each panel. Panels stand on the floor (height 0).
## Panels have the same shape as the screen, so the panel in front of the camera fills it.
const PANEL_HEIGHT := CELL_SIZE / ASPECT

## Height of the camera above the floor: the middle of the panels.
const CAMERA_HEIGHT := PANEL_HEIGHT / 1.5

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

## Grass photo covering the south end of the yard, away from the house.
## The rot floor fades in over this grass as it approaches the house (FENCE_OPEN_SIDE).
const FLOOR_GRASS_TEXTURE := "res://art/floor/grass_01.jpeg"

## Distance between centres of overlapping hexagonal grass patches, in metres.
const FLOOR_GRASS_PATCH_SIZE := 0.62

## How much of the square grass photo each patch uses (radius from centre, max 0.48).
const FLOOR_GRASS_UV_RADIUS := 0.38

## Overall brightness multiplier for the grass photo under moonlight.
const FLOOR_GRASS_BRIGHTNESS := 0.72

## How strongly fine blotches and raised texture detail break up the floor cross-fade.
const FLOOR_ROT_DETAIL_STRENGTH := 0.26

## How strongly grass dulls and browns along the creeping rot edge before rot covers it.
const FLOOR_ROT_BLIGHT_STRENGTH := 0.55

## 3D fence models placed along the outer sides of the grid.
## FENCE_MODEL is the rotted, fungus-covered fence near the house;
## FENCE_CLEAN_MODEL is the normal wooden fence toward the opposite (south) end.
## Sections inside the clean or transition zones automatically use FENCE_CLEAN_MODEL
## and cross-fade the rotted textures along the shared DECAY_GRADIENT_* line above.
const FENCE_MODEL := "res://art/walls/fence_01.glb"
const FENCE_CLEAN_MODEL := "res://art/walls/fence_01_clean.glb"

## Brightness multiplier for the clean wooden fence under moonlight (darker than raw daylight wood).
const FENCE_CLEAN_BRIGHTNESS := 0.80

## Subtle physical imperfection baked into clean fence sections so planks and rails
## are not geometrically perfect clones (all distances in metres).
const FENCE_PLANK_COUNT := 12
const FENCE_PLANK_DEPTH_JITTER := 0.009
const FENCE_PLANK_BOW := 0.011
const FENCE_PLANK_TWIST := 0.005
const FENCE_RAIL_SAG := 0.016
const FENCE_POST_HEIGHT_JITTER := 0.022
const FENCE_POST_LEAN := 0.016

## Natural outdoor weathering on clean planks (variation per board, sun-silvering, ground dirt).
const FENCE_CLEAN_PLANK_TONE_VAR := 0.16
const FENCE_CLEAN_WEATHER_STRENGTH := 0.36
const FENCE_CLEAN_DIRT_STRENGTH := 0.42

## Plank-by-plank rot & creeping tendrils settings.
## PLANK_ROT_JUMP lets rot leap unevenly from board to board instead of a straight fade.
const FENCE_PLANK_ROT_JUMP := 0.13
const FENCE_TENDRIL_STRENGTH := 0.82
const FENCE_ROT_AGE_STRENGTH := 0.72
const FENCE_ROT_STAIN_STRENGTH := 0.55
const FENCE_ROT_SPORE_STRENGTH := 0.45

## Which outer side of the grid is left open (no fence wall).
## The other three sides are fenced.
const FENCE_OPEN_SIDE := CellGrid.NORTH

## Cells along FENCE_OPEN_SIDE that still get a fence section (for example,
## to close the gap between the house and the east fence).
const FENCE_OPEN_SIDE_CELLS: Array[Vector2i] = [
	Vector2i(3, 0),
]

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
		"model": "res://art/furniture/playhouse_0_b.glb",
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

## Ground-level spore cloud originating at the open edge (FENCE_OPEN_SIDE) and tapering off halfway across.
## How far across the grid the main spore blanket reaches (0.5 = halfway to the opposite edge).
const SPORE_REACH_FRACTION := 0.54
## Nominal height of the main spore blanket above the floor, in metres (~0.1 m, around mushroom height).
const SPORE_HEIGHT := 0.10
## Spore mist color presets (sRGB): core (dense patches), edge (wispy outer dust),
## glow (self-emission inside the cloud), and light (ambient underglow cast on nearby surfaces).
## Pick one via SPORE_COLOR_PRESET in the debug block at the top of this file.
const SPORE_COLOR_PALETTES := {
	"rust_red": {
		"core": Color(0.42, 0.11, 0.075, 1.0),
		"edge": Color(0.72, 0.26, 0.14, 1.0),
		"glow": Color(0.78, 0.16, 0.17, 1.0),
		"light": Color(0.84, 0.17, 0.18, 1.0),
	},
	"sickly_green": {
		"core": Color(0.18, 0.27, 0.10, 1.0),
		"edge": Color(0.42, 0.54, 0.20, 1.0),
		"glow": Color(0.36, 0.56, 0.15, 1.0),
		"light": Color(0.42, 0.62, 0.17, 1.0),
	},
	"yellow_ochre": {
		"core": Color(0.34, 0.26, 0.09, 1.0),
		"edge": Color(0.64, 0.52, 0.19, 1.0),
		"glow": Color(0.58, 0.46, 0.14, 1.0),
		"light": Color(0.66, 0.52, 0.16, 1.0),
	},
}


static func spore_palette(preset: String = SPORE_COLOR_PRESET) -> Dictionary:
	if SPORE_COLOR_PALETTES.has(preset):
		return SPORE_COLOR_PALETTES[preset]
	return SPORE_COLOR_PALETTES["rust_red"]
## Slow, languid inward drift speed of the spores away from the open edge, in metres per second.
const SPORE_DRIFT_SPEED := 0.095
## Number of thin floor-hugging powdery layers and their per-layer strength.
const SPORE_BLANKET_LAYERS := 5
const SPORE_BLANKET_OPACITY := 0.28
## Rolling low powdery puffs that give the blanket 3D volume and curl around mushrooms.
const SPORE_PUFF_COUNT := 340
const SPORE_PUFF_SIZE := Vector2(0.66, 0.19)
const SPORE_PUFF_OPACITY := 0.68
const SPORE_PUFF_LIFETIME := 26.0
const SPORE_PUFF_SOFT_DEPTH := 0.045
## Tiny floating spore specks suspended inside the 0.1 m blanket.
const SPORE_SPECK_COUNT := 760
const SPORE_SPECK_SIZE := 0.015
const SPORE_SPECK_OPACITY := 0.90
const SPORE_SPECK_LIFETIME := 24.0
## Stray organic specks that drift slightly higher above the blanket and a little farther inward.
const SPORE_STRAY_COUNT := 150
const SPORE_STRAY_MAX_HEIGHT := 0.25
const SPORE_STRAY_REACH_FRACTION := 0.68
const SPORE_STRAY_SIZE := 0.014
const SPORE_STRAY_OPACITY := 0.82
const SPORE_STRAY_LIFETIME := 28.0
## Seconds to pre-run particles on startup so the spore blanket is already settled on frame 1.
const SPORE_PREPROCESS := 28.0
## Starting number for spore cloud noise patterns.
const SPORE_SEED := 1
## Soft self-glow strength inside the spore mist (all scaled by SPORE_GLOW_STRENGTH at top).
const SPORE_BLANKET_GLOW := 0.42
const SPORE_PUFF_GLOW := 0.50
const SPORE_SPECK_GLOW := 0.65
## Subtle ground-hugging ambient light cast by the mist onto nearby floor, mushrooms, and porch base.
const SPORE_GLOW_LIGHT_COUNT := 4
const SPORE_GLOW_LIGHT_ENERGY := 0.20
const SPORE_GLOW_LIGHT_RANGE := 2.8
const SPORE_GLOW_LIGHT_ATTENUATION := 1.4
const SPORE_GLOW_LIGHT_HEIGHT := 0.24
const SPORE_GLOW_LIGHT_SPECULAR := 0.06

## Spore mist emerging from the open front door, spreading organically onto the porch deck,
## and cascading down the front stairs into the ground-level spore blanket.
## All local offsets are in metres relative to the house anchor (HOUSE_LATERAL_OFFSET).
const SPORE_DOOR_CENTER_X_OFFSET := -0.14
const SPORE_DOOR_HALF_WIDTH := 0.30
const SPORE_DOOR_INNER_Z := -1.48
const SPORE_DOOR_WALL_Z := -1.14
const SPORE_DECK_HEIGHT := 0.71
const SPORE_DECK_FRONT_Z := 0.15
## How far sideways (half-width from the door centre) the mist spreads organically across the porch deck.
const SPORE_DECK_SPREAD_HALF_WIDTH := 1.78
## Inner stair opening relative to HOUSE_LATERAL_OFFSET (between the left and right stair rails).
const SPORE_STAIR_MIN_X_OFFSET := -0.60
const SPORE_STAIR_MAX_X_OFFSET := 0.62
const SPORE_STAIR_END_Z := 1.30
## Draped veil layers on the porch deck and stairs.
const SPORE_CASCADE_LAYERS := 5
const SPORE_CASCADE_HEIGHT := 0.09
const SPORE_DOOR_RISE_HEIGHT := 0.15
const SPORE_CASCADE_OPACITY := 0.22
const SPORE_CASCADE_DRIFT_SPEED := 0.14
## Rolling 3D puffs emerging from the open door, fanning slightly onto the deck, and tumbling down the stairs.
const SPORE_DOOR_PUFF_COUNT := 45
const SPORE_DECK_PUFF_COUNT := 55
const SPORE_STAIR_PUFF_COUNT := 55
const SPORE_CASCADE_PUFF_SIZE := Vector2(0.54, 0.15)
const SPORE_CASCADE_PUFF_OPACITY := 0.46
const SPORE_CASCADE_PUFF_LIFETIME := 16.0
const SPORE_CASCADE_PUFF_SOFT_DEPTH := 0.050
## Glowing spore specks drifting out of the open door, across the deck, and down the stairs.
const SPORE_CASCADE_SPECK_COUNT := 180
const SPORE_CASCADE_SPECK_SIZE := 0.015
const SPORE_CASCADE_SPECK_OPACITY := 0.85
const SPORE_CASCADE_SPECK_LIFETIME := 16.0
## Soft sickly-red glow lights inside the doorway threshold and over the upper stairs (scaled by SPORE_GLOW_STRENGTH).
const SPORE_DOOR_GLOW_ENERGY := 0.18
const SPORE_DOOR_GLOW_RANGE := 2.6
const SPORE_STAIR_GLOW_ENERGY := 0.13
const SPORE_STAIR_GLOW_RANGE := 2.0

## 3D house placed at the open (fenceless) edge of the grid.
## Later, placement will come from the map file.
const HOUSE_MODEL := "res://art/structures/house_low.glb"
## Target overall width of the house model in metres (scaled evenly on all axes).
const HOUSE_WIDTH := 7.6
## Model-space Z coordinate of the house's facing porch edge that aligns with the grid edge.
## Geometry beyond this value (+Z) is the front stairs extending into the grid.
const HOUSE_FACING_EDGE_Z := 0.66
## Extra shift inward (+, into the grid) or outward (-, back from the grid) in metres.
const HOUSE_DEPTH_OFFSET := 0.0
## Shift along the open edge in metres (0 centres on the grid; -1 aligns the stairs with column 1).
const HOUSE_LATERAL_OFFSET := -1.0
## How far the base of the house sinks into the floor, in metres, to prevent gaps.
const HOUSE_GROUND_SINK := 0.02
## Overall brightness multiplier for the house model.
const HOUSE_BRIGHTNESS := 1.0
## Whether grid cells occupied by the protruding stairs block player movement.
const HOUSE_BLOCKS_STAIR_CELLS := true
## Half-width of the protruding stairs as a share of total house width (used for cell blocking and mushroom clearance).
const HOUSE_STAIR_HALF_WIDTH_FRACTION := 0.12
## Extra clearance around the protruding stairs footprint, in metres, so mushrooms don't clip into it.
const HOUSE_MUSHROOM_CLEARANCE := 0.12
