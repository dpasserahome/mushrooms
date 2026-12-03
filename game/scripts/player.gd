extends Node3D
## The player's viewpoint. Steps one cell forward or back and turns 90° at a time.
## Every move is animated. Key presses during a move are ignored.

signal cell_changed(cell: Vector2i)
signal move_finished

var grid: CellGrid
var cell := Vector2i.ZERO
var facing := CellGrid.NORTH
var busy := false

## Current Y rotation in degrees. It is not wrapped to 0–360, so turns always take the short way.
var _yaw := 0.0

@onready var camera: Camera3D = $Camera3D


func setup(map: CellGrid, start_cell: Vector2i, start_facing: int) -> void:
	grid = map
	cell = start_cell
	facing = start_facing
	_yaw = CellGrid.facing_yaw(facing)
	position = _cell_position(cell)
	rotation.y = deg_to_rad(_yaw)
	camera.keep_aspect = Camera3D.KEEP_WIDTH # makes `fov` the side-to-side angle
	camera.fov = GameSettings.FIELD_OF_VIEW
	cell_changed.emit(cell)


func _unhandled_input(event: InputEvent) -> void:
	if busy:
		return
	if event.is_action_pressed("step_forward"):
		_step(facing)
	elif event.is_action_pressed("step_back"):
		_step(CellGrid.opposite(facing))
	elif event.is_action_pressed("turn_left"):
		_turn(CellGrid.turn_left(facing), 90.0)
	elif event.is_action_pressed("turn_right"):
		_turn(CellGrid.turn_right(facing), -90.0)


## Moves one cell in direction `dir` without changing which way the camera faces.
func _step(dir: int) -> void:
	if grid.is_blocked(cell, dir):
		return
	cell += CellGrid.STEP[dir]
	cell_changed.emit(cell)
	_animate("position", _cell_position(cell), GameSettings.STEP_TIME)


func _turn(new_facing: int, degrees: float) -> void:
	facing = new_facing
	_yaw += degrees
	_animate("rotation:y", deg_to_rad(_yaw), GameSettings.TURN_TIME)


func _animate(property: String, target: Variant, duration: float) -> void:
	busy = true
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(self, property, target, duration)
	await tween.finished
	busy = false
	move_finished.emit()


func _cell_position(c: Vector2i) -> Vector3:
	return Vector3(c.x * GameSettings.CELL_SIZE, GameSettings.CAMERA_HEIGHT, c.y * GameSettings.CELL_SIZE)
