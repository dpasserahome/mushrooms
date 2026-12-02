extends Node3D
## Sets up the prototype: a 4×4 grid with the outer edge blocked and all inner walls open.
## The grid is written here for now. It will move to a map file later.

const GRID_WIDTH := 4
const GRID_HEIGHT := 4
const START_CELL := Vector2i(0, 3)
const START_FACING := CellGrid.NORTH

@onready var floor_surface: Node3D = $Floor
@onready var panels: Node3D = $Panels
@onready var mushrooms: Node3D = $Mushrooms
@onready var player: Node3D = $Player
@onready var hud: CanvasLayer = $Hud


func _ready() -> void:
	var grid := CellGrid.new(GRID_WIDTH, GRID_HEIGHT)
	floor_surface.build(grid)
	panels.build(grid)
	mushrooms.build(grid)
	player.setup(grid, START_CELL, START_FACING)

	hud.wall_textures_toggled.connect(func(shown: bool) -> void: panels.visible = shown)
	hud.set_wall_textures_visible(GameSettings.WALL_TEXTURES_DEFAULT)

	# For testing: `godot --path game -- --autoplay` plays a fixed list of moves by itself.
	# See tools/autoplay.gd for how to also save pictures of what the camera sees.
	if "--autoplay" in OS.get_cmdline_user_args():
		var autoplay := preload("res://tools/autoplay.gd").new()
		autoplay.player = player
		add_child(autoplay)
