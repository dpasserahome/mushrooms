extends Node3D
## Sets up the prototype: a 4×4 grid with the outer edge blocked and all inner walls open.
## The grid is written here for now. It will move to a map file later.

const GRID_WIDTH := 4
const GRID_HEIGHT := 4
const START_CELL := Vector2i(1, 3)
const START_FACING := GameSettings.FENCE_OPEN_SIDE

@onready var world_environment: WorldEnvironment = $WorldEnvironment
@onready var moon_light: DirectionalLight3D = $Light
@onready var floor_surface: Node3D = $Floor
@onready var walls: Node3D = $Walls
@onready var panels: Node3D = $Panels
@onready var mushrooms: Node3D = $Mushrooms
@onready var furniture: Node3D = $Furniture
@onready var structures: Node3D = $Structures
@onready var spores: Node3D = $Spores
@onready var player: Node3D = $Player
@onready var hud: CanvasLayer = $Hud


func _ready() -> void:
	_setup_lighting()
	var grid := CellGrid.new(GRID_WIDTH, GRID_HEIGHT)
	floor_surface.build(grid)
	walls.build(grid)
	panels.build(grid)
	furniture.build(grid)
	structures.build(grid)
	var exclusions: Array[Dictionary] = []
	exclusions.append_array(furniture.footprints)
	exclusions.append_array(structures.footprints)
	mushrooms.build(grid, exclusions)
	spores.build(grid)
	player.cell_changed.connect(hud.set_grid_position)
	player.setup(grid, START_CELL, START_FACING)

	hud.wall_textures_toggled.connect(func(shown: bool) -> void: panels.visible = shown)
	hud.set_wall_textures_visible(GameSettings.WALL_TEXTURES_DEFAULT)

	# For testing: `godot --path game -- --autoplay` plays a fixed list of moves by itself.
	# See tools/autoplay.gd for how to also save pictures of what the camera sees.
	if "--autoplay" in OS.get_cmdline_user_args():
		var autoplay := preload("res://tools/autoplay.gd").new()
		autoplay.player = player
		autoplay.hud = hud
		add_child(autoplay)


func _setup_lighting() -> void:
	moon_light.light_color = GameSettings.MOON_COLOR
	moon_light.light_energy = GameSettings.MOON_ENERGY
	moon_light.rotation_degrees = Vector3(GameSettings.MOON_PITCH, GameSettings.MOON_YAW, 0.0)
	moon_light.shadow_enabled = true
	moon_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	moon_light.directional_shadow_max_distance = GameSettings.MOON_SHADOW_MAX_DISTANCE
	moon_light.shadow_blur = GameSettings.MOON_SHADOW_BLUR
	moon_light.shadow_bias = GameSettings.MOON_SHADOW_BIAS
	moon_light.shadow_normal_bias = GameSettings.MOON_SHADOW_NORMAL_BIAS

	if world_environment.environment != null:
		world_environment.environment.ambient_light_color = GameSettings.AMBIENT_LIGHT_COLOR
		world_environment.environment.ambient_light_energy = GameSettings.AMBIENT_LIGHT_ENERGY
