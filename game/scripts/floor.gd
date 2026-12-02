extends Node3D
## Builds the forest floor covering the grid.
## Uses a hex-patch blending shader so four square photos form one continuous organic ground.

const FLOOR_SHADER := preload("res://shaders/floor.gdshader")


func build(grid: CellGrid) -> void:
	for child in get_children():
		child.queue_free()

	var width := grid.width * GameSettings.CELL_SIZE
	var depth := grid.height * GameSettings.CELL_SIZE

	var plane := PlaneMesh.new()
	plane.size = Vector2(width, depth)
	plane.material = _make_material()

	var mesh := MeshInstance3D.new()
	mesh.name = "FloorSurface"
	mesh.mesh = plane
	mesh.position = Vector3(
		(grid.width - 1) * 0.5 * GameSettings.CELL_SIZE,
		0.0,
		(grid.height - 1) * 0.5 * GameSettings.CELL_SIZE
	)
	add_child(mesh)


func _make_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FLOOR_SHADER
	for i in GameSettings.FLOOR_TEXTURES.size():
		mat.set_shader_parameter("tex_%d" % i, load(GameSettings.FLOOR_TEXTURES[i]))
	mat.set_shader_parameter("patch_size", GameSettings.FLOOR_PATCH_SIZE)
	mat.set_shader_parameter("uv_radius_0", GameSettings.FLOOR_UV_RADIUS_FIRST)
	mat.set_shader_parameter("uv_radius_rest", GameSettings.FLOOR_UV_RADIUS_REST)
	mat.set_shader_parameter("height_contrast", GameSettings.FLOOR_HEIGHT_CONTRAST)
	mat.set_shader_parameter("blend_depth", GameSettings.FLOOR_BLEND_DEPTH)
	mat.set_shader_parameter("macro_scale", GameSettings.FLOOR_MACRO_SCALE)
	mat.set_shader_parameter("macro_strength", GameSettings.FLOOR_MACRO_STRENGTH)
	mat.set_shader_parameter("brightness", GameSettings.FLOOR_BRIGHTNESS)
	mat.set_shader_parameter("fade_start", GameSettings.FADE_START)
	mat.set_shader_parameter("fade_end", GameSettings.FADE_END)
	mat.set_shader_parameter("seed", float(GameSettings.FLOOR_SEED))
	return mat
