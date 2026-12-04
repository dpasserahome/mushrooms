extends Node3D
## Places 3D structure models along the open (fenceless) edge of the grid.
## Later, placement will come from the map file rather than settings.gd.

const STRUCTURE_SHADER := preload("res://shaders/furniture.gdshader")

## Horizontal footprints inside the grid where mushrooms should not spawn.
## Each entry is { "rect": Rect2 } in world XZ coordinates.
var footprints: Array[Dictionary] = []


func build(grid: CellGrid) -> void:
	for child in get_children():
		child.queue_free()
	footprints.clear()

	var scene: PackedScene = load(GameSettings.HOUSE_MODEL)
	if scene == null:
		push_error("Could not load house model: %s" % GameSettings.HOUSE_MODEL)
		return

	var bounds := _model_bounds(scene)
	if bounds.size.x <= 0.0 or bounds.size.y <= 0.0:
		push_error("House model has empty bounds: %s" % GameSettings.HOUSE_MODEL)
		return

	var scale_factor := GameSettings.HOUSE_WIDTH / bounds.size.x
	var model_centre := bounds.get_center()
	var frame := _open_edge_frame(grid)

	var anchor := Node3D.new()
	anchor.name = "House"
	anchor.position = frame["origin"]
	anchor.rotation.y = frame["yaw"]

	var instance: Node3D = scene.instantiate()
	instance.scale = Vector3.ONE * scale_factor
	# Align the house's facing edge (in model +Z) with local Z = 0 (the grid edge),
	# so the stairs beyond HOUSE_FACING_EDGE_Z extend inward into the grid (+Z).
	instance.position = Vector3(
		-model_centre.x * scale_factor + GameSettings.HOUSE_LATERAL_OFFSET,
		-bounds.position.y * scale_factor - GameSettings.HOUSE_GROUND_SINK,
		-GameSettings.HOUSE_FACING_EDGE_Z * scale_factor + GameSettings.HOUSE_DEPTH_OFFSET
	)

	var bounding_radius := bounds.size.length() * 0.5 * scale_factor
	_apply_fade_materials(instance, bounding_radius, bounds)
	anchor.add_child(instance)
	add_child(anchor)

	# Keep floor mushrooms out of the stairs extending into the grid and block occupied cells.
	var overhang := (bounds.end.z - GameSettings.HOUSE_FACING_EDGE_Z) * scale_factor + GameSettings.HOUSE_DEPTH_OFFSET
	if overhang > 0.0:
		var stair_half_w := bounds.size.x * GameSettings.HOUSE_STAIR_HALF_WIDTH_FRACTION * scale_factor
		var world_xform := Transform3D(Basis(Vector3.UP, frame["yaw"]), frame["origin"])

		var mushroom_rect := _local_rect_to_world(
			world_xform,
			GameSettings.HOUSE_LATERAL_OFFSET - stair_half_w - GameSettings.HOUSE_MUSHROOM_CLEARANCE,
			GameSettings.HOUSE_LATERAL_OFFSET + stair_half_w + GameSettings.HOUSE_MUSHROOM_CLEARANCE,
			-GameSettings.HOUSE_MUSHROOM_CLEARANCE,
			overhang + GameSettings.HOUSE_MUSHROOM_CLEARANCE
		)
		footprints.append({
			"rect": mushroom_rect,
		})

		if GameSettings.HOUSE_BLOCKS_STAIR_CELLS:
			var block_rect := _local_rect_to_world(
				world_xform,
				GameSettings.HOUSE_LATERAL_OFFSET - stair_half_w,
				GameSettings.HOUSE_LATERAL_OFFSET + stair_half_w,
				0.0,
				overhang
			)
			for y in grid.height:
				for x in grid.width:
					var cell := Vector2i(x, y)
					var cell_centre := Vector2(x, y) * GameSettings.CELL_SIZE
					if block_rect.has_point(cell_centre):
						for dir in [CellGrid.NORTH, CellGrid.EAST, CellGrid.SOUTH, CellGrid.WEST]:
							grid.set_blocked(cell, dir, true)


func _local_rect_to_world(
	world_xform: Transform3D, min_lx: float, max_lx: float, min_lz: float, max_lz: float
) -> Rect2:
	var local_corners := [
		Vector3(min_lx, 0.0, min_lz),
		Vector3(max_lx, 0.0, min_lz),
		Vector3(min_lx, 0.0, max_lz),
		Vector3(max_lx, 0.0, max_lz),
	]
	var min_x := INF
	var max_x := -INF
	var min_z := INF
	var max_z := -INF
	for c: Vector3 in local_corners:
		var w := world_xform * c
		min_x = minf(min_x, w.x)
		max_x = maxf(max_x, w.x)
		min_z = minf(min_z, w.z)
		max_z = maxf(max_z, w.z)
	return Rect2(Vector2(min_x, min_z), Vector2(max_x - min_x, max_z - min_z))


## Computes a local coordinate frame anchored at the centre of the open edge on the floor,
## with local +Z pointing inward into the grid and local +X running along the open edge.
func _open_edge_frame(grid: CellGrid) -> Dictionary:
	var cell_size := GameSettings.CELL_SIZE
	var mid_x := (grid.width - 1) * 0.5 * cell_size
	var mid_z := (grid.height - 1) * 0.5 * cell_size

	match GameSettings.FENCE_OPEN_SIDE:
		CellGrid.SOUTH:
			return {
				"origin": Vector3(mid_x, 0.0, (grid.height - 0.5) * cell_size),
				"yaw": PI,
			}
		CellGrid.WEST:
			return {
				"origin": Vector3(-0.5 * cell_size, 0.0, mid_z),
				"yaw": PI * 0.5,
			}
		CellGrid.EAST:
			return {
				"origin": Vector3((grid.width - 0.5) * cell_size, 0.0, mid_z),
				"yaw": -PI * 0.5,
			}
		_:
			return {
				"origin": Vector3(mid_x, 0.0, -0.5 * cell_size),
				"yaw": 0.0,
			}


func _apply_fade_materials(root: Node3D, radius: float, bounds: AABB) -> void:
	var cache := {}
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null:
			continue
		mesh.visibility_range_end = GameSettings.FADE_END + radius + 0.5
		for i in mesh.mesh.get_surface_count():
			var original := mesh.get_active_material(i)
			if not cache.has(original):
				cache[original] = _make_fade_material(original, bounds)
			mesh.set_surface_override_material(i, cache[original])


func _make_fade_material(original: Material, bounds: AABB) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = STRUCTURE_SHADER

	if original is BaseMaterial3D:
		var base := original as BaseMaterial3D
		mat.set_shader_parameter("albedo_color", Vector3(base.albedo_color.r, base.albedo_color.g, base.albedo_color.b))
		if base.albedo_texture != null:
			mat.set_shader_parameter("albedo_tex", base.albedo_texture)
			mat.set_shader_parameter("has_albedo_tex", true)
		var mr_tex: Texture2D = base.roughness_texture if base.roughness_texture != null else base.metallic_texture
		if mr_tex != null:
			mat.set_shader_parameter("metallic_roughness_tex", mr_tex)
			mat.set_shader_parameter("has_mr_tex", true)
		if base.normal_texture != null:
			mat.set_shader_parameter("normal_tex", base.normal_texture)
			mat.set_shader_parameter("has_normal_tex", true)
		mat.set_shader_parameter("roughness_factor", base.roughness)
		mat.set_shader_parameter("metallic_factor", base.metallic)
		mat.set_shader_parameter("normal_scale", base.normal_scale)

	mat.set_shader_parameter("brightness", GameSettings.HOUSE_BRIGHTNESS)
	mat.set_shader_parameter("fade_start", GameSettings.FADE_START)
	mat.set_shader_parameter("fade_end", GameSettings.FADE_END)
	mat.set_shader_parameter("model_center", bounds.get_center())
	mat.set_shader_parameter("model_half_extents", bounds.size * 0.5)
	mat.set_shader_parameter("interior_darkness", 0.0)
	return mat


func _model_bounds(model: PackedScene) -> AABB:
	var root: Node3D = model.instantiate()
	var box := AABB()
	var first := true
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var part := _transform_to(root, mesh) * mesh.get_aabb()
		box = part if first else box.merge(part)
		first = false
	root.free()
	return box


func _transform_to(root: Node3D, node: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	while node != root:
		t = node.transform * t
		node = node.get_parent()
	return t
