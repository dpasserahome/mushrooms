class_name CellGrid
extends RefCounted
## The map: a grid of square cells. Each wall between cells is passable or blocked.
## The map edge is always blocked.
##
## Cells are numbered (x, y). x grows to the east, y grows to the south.
## In the 3D scene, east is +X and south is +Z.

enum { NORTH, EAST, SOUTH, WEST }

## Step from a cell to its neighbour in each direction.
const STEP := {
	NORTH: Vector2i(0, -1),
	EAST: Vector2i(1, 0),
	SOUTH: Vector2i(0, 1),
	WEST: Vector2i(-1, 0),
}

var width: int
var height: int
## Blocked inner walls. Each wall is stored once, under the cell to its north or west.
var _blocked := {}


func _init(grid_width: int, grid_height: int) -> void:
	width = grid_width
	height = grid_height


func has_cell(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height


## True if the player can't move from `cell` through its wall in direction `dir`.
func is_blocked(cell: Vector2i, dir: int) -> bool:
	if not has_cell(cell) or not has_cell(cell + STEP[dir]):
		return true
	return _blocked.has(_wall_key(cell, dir))


## Blocks or opens a wall. This affects both sides, so there are no one-way passages.
func set_blocked(cell: Vector2i, dir: int, blocked: bool) -> void:
	if blocked:
		_blocked[_wall_key(cell, dir)] = true
	else:
		_blocked.erase(_wall_key(cell, dir))


static func turn_left(dir: int) -> int:
	return (dir + 3) % 4


static func turn_right(dir: int) -> int:
	return (dir + 1) % 4


static func opposite(dir: int) -> int:
	return (dir + 2) % 4


## The Y rotation, in degrees, that makes the camera look in direction `dir`.
## The panel on a cell's wall in direction `dir` uses the same rotation, which makes it face inward.
static func facing_yaw(dir: int) -> float:
	return -90.0 * dir


## The same wall seen from either side gives the same key.
func _wall_key(cell: Vector2i, dir: int) -> Vector3i:
	if dir == SOUTH or dir == EAST:
		var other: Vector2i = cell + STEP[dir]
		return Vector3i(other.x, other.y, opposite(dir))
	return Vector3i(cell.x, cell.y, dir)
