extends Node3D
## Builds 3D fence walls along three outer sides of the grid, leaving one side open.
## A continuous world-space weathering shader flows across all sections on a side
## so the fence reads as one weathered wall rather than stamped copies.

const FENCE_SHADER := preload("res://shaders/fence_wall.gdshader")


func build(grid: CellGrid) -> void:
	for child in get_children():
		child.queue_free()

	var scene: PackedScene = load(GameSettings.FENCE_MODEL)
	var extracted := _extract_mesh_data(scene)
	if extracted.is_empty():
		push_error("Could not find a mesh in fence model: %s" % GameSettings.FENCE_MODEL)
		return

	var base_mesh: ArrayMesh = extracted["mesh"]
	var bounds: AABB = extracted["bounds"]
	var material := _make_material(extracted["material"])
	var shared_mesh := _mesh_with_material(base_mesh, material)

	var target_width := GameSettings.CELL_SIZE + GameSettings.FENCE_WIDTH_OVERLAP
	var scale_x := target_width / bounds.size.x
	var scale_y := GameSettings.FENCE_HEIGHT / bounds.size.y
	var scale_z := (scale_x + scale_y) * 0.5
	var lift := -bounds.position.y * scale_y - GameSettings.FENCE_GROUND_SINK

	for dir in [CellGrid.NORTH, CellGrid.EAST, CellGrid.SOUTH, CellGrid.WEST]:
		var cells := _edge_cells(grid, dir)
		if dir == GameSettings.FENCE_OPEN_SIDE:
			cells = cells.filter(func(c: Vector2i) -> bool: return c in GameSettings.FENCE_OPEN_SIDE_CELLS)
			if cells.is_empty():
				continue
		var step: Vector2i = CellGrid.STEP[dir]
		var outward := Vector3(step.x, 0.0, step.y)
		var yaw := deg_to_rad(CellGrid.facing_yaw(dir))

		for index in cells.size():
			var cell: Vector2i = cells[index]
			var depth_shift := GameSettings.FENCE_DEPTH_JITTER if (index % 2 == 0) else -GameSettings.FENCE_DEPTH_JITTER

			var section := MeshInstance3D.new()
			section.name = "Fence_%s_%d_%d" % ["NESW"[dir], cell.x, cell.y]
			section.mesh = shared_mesh
			# Stop drawing once every corner of the section has faded fully to black.
			section.visibility_range_end = GameSettings.FADE_END + GameSettings.CELL_SIZE * 0.8
			section.scale = Vector3(scale_x, scale_y, scale_z)
			section.rotation.y = yaw

			var centre := Vector3(cell.x, 0.0, cell.y) * GameSettings.CELL_SIZE
			var wall_dist := GameSettings.CELL_SIZE * 0.5 + GameSettings.FENCE_WALL_OFFSET + depth_shift
			section.position = centre + outward * wall_dist + Vector3.UP * lift
			add_child(section)


## Returns the cells along the outer edge of the grid in direction `dir`, in order along that side.
func _edge_cells(grid: CellGrid, dir: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	match dir:
		CellGrid.NORTH:
			for x in grid.width:
				cells.append(Vector2i(x, 0))
		CellGrid.SOUTH:
			for x in grid.width:
				cells.append(Vector2i(x, grid.height - 1))
		CellGrid.WEST:
			for y in grid.height:
				cells.append(Vector2i(0, y))
		CellGrid.EAST:
			for y in grid.height:
				cells.append(Vector2i(grid.width - 1, y))
	return cells


## Reads the first mesh, its model-space bounds, and its base material from the imported GLB.
func _extract_mesh_data(scene: PackedScene) -> Dictionary:
	var root: Node3D = scene.instantiate()
	var result := {}
	for node: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if node.mesh == null or node.mesh.get_surface_count() == 0:
			continue
		var xform := _transform_to(root, node)
		var baked := _bake_transform(node.mesh, xform)
		result = {
			"mesh": baked,
			"bounds": baked.get_aabb(),
			"material": node.get_active_material(0),
		}
		break
	root.free()
	return result


## Bakes a node transform into a fresh ArrayMesh so bounds are always in model space.
func _bake_transform(source: Mesh, xform: Transform3D) -> ArrayMesh:
	var out := ArrayMesh.new()
	var normal_basis := xform.basis.inverse().transposed()
	for s in source.get_surface_count():
		var arrays := source.surface_get_arrays(s)
		if xform != Transform3D.IDENTITY:
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for i in verts.size():
				verts[i] = xform * verts[i]
			arrays[Mesh.ARRAY_VERTEX] = verts

			if arrays[Mesh.ARRAY_NORMAL] != null:
				var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
				for i in norms.size():
					norms[i] = (normal_basis * norms[i]).normalized()
				arrays[Mesh.ARRAY_NORMAL] = norms

			if arrays[Mesh.ARRAY_TANGENT] != null:
				var tans: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
				for i in range(0, tans.size(), 4):
					var t := (xform.basis * Vector3(tans[i], tans[i + 1], tans[i + 2])).normalized()
					tans[i] = t.x
					tans[i + 1] = t.y
					tans[i + 2] = t.z
				arrays[Mesh.ARRAY_TANGENT] = tans
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


func _mesh_with_material(source: ArrayMesh, material: Material) -> ArrayMesh:
	var copy: ArrayMesh = source.duplicate()
	for s in copy.get_surface_count():
		copy.surface_set_material(s, material)
	return copy


func _make_material(original: Material) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FENCE_SHADER

	if original is BaseMaterial3D:
		var base := original as BaseMaterial3D
		if base.albedo_texture != null:
			mat.set_shader_parameter("albedo_tex", base.albedo_texture)
		if base.roughness_texture != null:
			mat.set_shader_parameter("metallic_roughness_tex", base.roughness_texture)
		elif base.metallic_texture != null:
			mat.set_shader_parameter("metallic_roughness_tex", base.metallic_texture)
		if base.normal_texture != null:
			mat.set_shader_parameter("normal_tex", base.normal_texture)
		mat.set_shader_parameter("roughness_factor", base.roughness)
		mat.set_shader_parameter("metallic_factor", base.metallic)
		mat.set_shader_parameter("normal_scale", base.normal_scale)

	mat.set_shader_parameter("macro_scale", GameSettings.FENCE_MACRO_SCALE)
	mat.set_shader_parameter("shade_strength", GameSettings.FENCE_SHADE_STRENGTH)
	mat.set_shader_parameter("patina_strength", GameSettings.FENCE_PATINA_STRENGTH)
	mat.set_shader_parameter("moss_strength", GameSettings.FENCE_MOSS_STRENGTH)
	mat.set_shader_parameter("streak_strength", GameSettings.FENCE_STREAK_STRENGTH)
	mat.set_shader_parameter("ground_damp_height", GameSettings.FENCE_GROUND_DAMP_HEIGHT)
	mat.set_shader_parameter("ground_damp_strength", GameSettings.FENCE_GROUND_DAMP_STRENGTH)
	mat.set_shader_parameter("brightness", GameSettings.FENCE_BRIGHTNESS)
	mat.set_shader_parameter("fade_start", GameSettings.FADE_START)
	mat.set_shader_parameter("fade_end", GameSettings.FADE_END)
	mat.set_shader_parameter("seed", float(GameSettings.FENCE_SEED))
	return mat


func _transform_to(root: Node3D, node: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	while node != root:
		t = node.transform * t
		node = node.get_parent()
	return t
