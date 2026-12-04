extends Node3D
## Builds the forest floor covering the grid.
## Blends normal grass at the south end into four rot/decay floor photos approaching the house,
## using the shared DECAY_GRADIENT_* settings so floor and fence follow the same crooked line.

const FLOOR_SHADER := preload("res://shaders/floor.gdshader")


func build(grid: CellGrid) -> void:
	for child in get_children():
		child.queue_free()

	# Tuck the floor slightly under fenced edges so no dark crack shows at the base.
	var wall_pad := GameSettings.FENCE_WALL_OFFSET + 0.08
	var open_has_fence := not GameSettings.FENCE_OPEN_SIDE_CELLS.is_empty()
	var pad_west := wall_pad if (open_has_fence or GameSettings.FENCE_OPEN_SIDE != CellGrid.WEST) else 0.0
	var pad_east := wall_pad if (open_has_fence or GameSettings.FENCE_OPEN_SIDE != CellGrid.EAST) else 0.0
	var pad_north := wall_pad if (open_has_fence or GameSettings.FENCE_OPEN_SIDE != CellGrid.NORTH) else 0.0
	var pad_south := wall_pad if (open_has_fence or GameSettings.FENCE_OPEN_SIDE != CellGrid.SOUTH) else 0.0

	var width := grid.width * GameSettings.CELL_SIZE + pad_west + pad_east
	var depth := grid.height * GameSettings.CELL_SIZE + pad_north + pad_south

	var plane := PlaneMesh.new()
	plane.size = Vector2(width, depth)
	plane.material = _make_material(grid)

	var mesh := MeshInstance3D.new()
	mesh.name = "FloorSurface"
	mesh.mesh = plane
	mesh.position = Vector3(
		(grid.width - 1) * 0.5 * GameSettings.CELL_SIZE + (pad_east - pad_west) * 0.5,
		0.0,
		(grid.height - 1) * 0.5 * GameSettings.CELL_SIZE + (pad_south - pad_north) * 0.5
	)
	add_child(mesh)


func _make_material(grid: CellGrid) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FLOOR_SHADER
	for i in GameSettings.FLOOR_TEXTURES.size():
		mat.set_shader_parameter("tex_%d" % i, load(GameSettings.FLOOR_TEXTURES[i]))
	mat.set_shader_parameter("grass_tex", load(GameSettings.FLOOR_GRASS_TEXTURE))
	mat.set_shader_parameter("patch_size", GameSettings.FLOOR_PATCH_SIZE)
	mat.set_shader_parameter("uv_radius_0", GameSettings.FLOOR_UV_RADIUS_FIRST)
	mat.set_shader_parameter("uv_radius_rest", GameSettings.FLOOR_UV_RADIUS_REST)
	mat.set_shader_parameter("grass_patch_size", GameSettings.FLOOR_GRASS_PATCH_SIZE)
	mat.set_shader_parameter("grass_uv_radius", GameSettings.FLOOR_GRASS_UV_RADIUS)
	mat.set_shader_parameter("grass_brightness", GameSettings.FLOOR_GRASS_BRIGHTNESS)
	mat.set_shader_parameter("height_contrast", GameSettings.FLOOR_HEIGHT_CONTRAST)
	mat.set_shader_parameter("blend_depth", GameSettings.FLOOR_BLEND_DEPTH)
	mat.set_shader_parameter("macro_scale", GameSettings.FLOOR_MACRO_SCALE)
	mat.set_shader_parameter("macro_strength", GameSettings.FLOOR_MACRO_STRENGTH)
	mat.set_shader_parameter("brightness", GameSettings.FLOOR_BRIGHTNESS)
	mat.set_shader_parameter("fade_start", GameSettings.FADE_START)
	mat.set_shader_parameter("fade_end", GameSettings.FADE_END)
	mat.set_shader_parameter("seed", float(GameSettings.FLOOR_SEED))

	var rot_frame := _rot_gradient_frame(grid)
	var rot_end := GameSettings.DECAY_GRADIENT_START
	var rot_full := rot_end - maxf(GameSettings.DECAY_GRADIENT_LENGTH, 0.01)
	mat.set_shader_parameter("rot_center_xz", rot_frame["center"])
	mat.set_shader_parameter("rot_inward_xz", rot_frame["inward"])
	mat.set_shader_parameter("rot_perp_xz", rot_frame["perp"])
	mat.set_shader_parameter("rot_span", rot_frame["span"])
	mat.set_shader_parameter("rot_full_fraction", rot_full)
	mat.set_shader_parameter("rot_end_fraction", rot_end)
	mat.set_shader_parameter("rot_wiggle_scale", GameSettings.DECAY_GRADIENT_WIGGLE_SCALE)
	mat.set_shader_parameter("rot_wiggle_amount", GameSettings.DECAY_GRADIENT_WIGGLE)
	mat.set_shader_parameter("rot_detail_strength", GameSettings.FLOOR_ROT_DETAIL_STRENGTH)
	mat.set_shader_parameter("rot_blight_strength", GameSettings.FLOOR_ROT_BLIGHT_STRENGTH)
	return mat


## Computes the rotated gradient axes anchored at the centre of the grid,
## running from the house edge (0.0) toward the opposite fence (1.0).
func _rot_gradient_frame(grid: CellGrid) -> Dictionary:
	var cell_size := GameSettings.CELL_SIZE
	var center := Vector2(
		(grid.width - 1) * 0.5 * cell_size,
		(grid.height - 1) * 0.5 * cell_size
	)
	var base_inward: Vector2
	var span: float
	match GameSettings.FENCE_OPEN_SIDE:
		CellGrid.SOUTH:
			base_inward = Vector2(0.0, -1.0)
			span = grid.height * cell_size
		CellGrid.WEST:
			base_inward = Vector2(1.0, 0.0)
			span = grid.width * cell_size
		CellGrid.EAST:
			base_inward = Vector2(-1.0, 0.0)
			span = grid.width * cell_size
		_:
			base_inward = Vector2(0.0, 1.0)
			span = grid.height * cell_size

	var inward := base_inward.rotated(deg_to_rad(GameSettings.DECAY_GRADIENT_ANGLE_DEG))
	var perp := Vector2(-inward.y, inward.x)
	return {
		"center": center,
		"inward": inward,
		"perp": perp,
		"span": span,
	}
