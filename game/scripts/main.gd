extends Node3D
## Sets up the prototype: a 4×4 grid with the outer edge blocked and all inner walls open.
## The grid is written here for now. It will move to a map file later.

const GRID_WIDTH := 4
const GRID_HEIGHT := 4
const START_CELL := Vector2i(0, 3)
const START_FACING := CellGrid.NORTH

@onready var panels: Node3D = $Panels
@onready var player: Node3D = $Player


func _ready() -> void:
	var grid := CellGrid.new(GRID_WIDTH, GRID_HEIGHT)
	panels.build(grid)
	player.setup(grid, START_CELL, START_FACING)

	# For testing: `godot --path game -- --autoplay` plays a fixed list of moves by itself.
	# See tools/autoplay.gd for how to also save pictures of what the camera sees.
	if "--autoplay" in OS.get_cmdline_user_args():
		var autoplay := preload("res://tools/autoplay.gd").new()
		autoplay.player = player
		add_child(autoplay)
