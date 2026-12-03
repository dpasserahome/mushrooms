extends Node3D
## Places 3D furniture models in specific grid cells.
## Later, placement will come from the map file rather than settings.gd.

const FURNITURE_SHADER := preload("res://shaders/furniture.gdshader")

## Horizontal footprints of placed furniture, used so mushrooms do not spawn inside them.
## Each entry is { "cell": Vector2i, "radius": float }.
var footprints: Array[Dictionary] = []


func build(grid: CellGrid) -> void:
	for child in get_children():
		child.queue_free()
	footprints.clear()

	var material_cache := {}

	for config: Dictionary in GameSettings.FURNITURE_ITEMS:
		var cell: Vector2i = config["cell"]
		if not grid.has_cell(cell):
			push_warning("Furniture cell out of bounds: %s" % [cell])
			continue

		var scene: PackedScene = load(config["model"])
		var bounds := _model_bounds(scene)
		if bounds.size.y <= 0.0:
			push_error("Furniture model has zero height: %s" % config["model"])
			continue

		var scale_factor: float = config["height"] / bounds.size.y
		var model_centre := bounds.get_center()
		var ground_sink: float = config.get("ground_sink", 0.0)

		var holder := Node3D.new()
		holder.name = config.get("name", "Furniture_%d_%d" % [cell.x, cell.y])
		holder.position = Vector3(cell.x, 0.0, cell.y) * GameSettings.CELL_SIZE

		# Models have their front (+Z) facing South at yaw 0.
		var door_dir: int = config["facing"]
		var base_yaw := deg_to_rad(CellGrid.facing_yaw(CellGrid.opposite(door_dir)))
		var yaw_offset := deg_to_rad(float(config.get("yaw_offset", 0.0)))
		holder.rotation.y = base_yaw + yaw_offset

		var instance: Node3D = scene.instantiate()
		instance.scale = Vector3.ONE * scale_factor
		instance.position = Vector3(
			-model_centre.x * scale_factor,
			-bounds.position.y * scale_factor - ground_sink,
			-model_centre.z * scale_factor
		)
		var half_diag := Vector2(bounds.size.x, bounds.size.z).length() * 0.5 * scale_factor
		var dark_interior: bool = config.get("dark_interior", false)
		_apply_fade_materials(instance, material_cache, half_diag, bounds, dark_interior)
		holder.add_child(instance)
		if dark_interior:
			holder.add_child(_make_interior_blocker(bounds, scale_factor, ground_sink, half_diag))
		add_child(holder)

		footprints.append({
			"cell": cell,
			"radius": half_diag + GameSettings.FURNITURE_MUSHROOM_CLEARANCE,
		})

		if config.get("blocks_cell", false):
			for dir in [CellGrid.NORTH, CellGrid.EAST, CellGrid.SOUTH, CellGrid.WEST]:
				grid.set_blocked(cell, dir, true)


## Replaces each mesh material with a distance-fading shader copy and hides meshes
## once they are completely past the fade distance.
func _apply_fade_materials(
	root: Node3D, cache: Dictionary, radius: float, bounds: AABB, dark_interior: bool
) -> void:
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null:
			continue
		mesh.visibility_range_end = GameSettings.FADE_END + radius + 0.2
		for i in mesh.mesh.get_surface_count():
			var original := mesh.get_active_material(i)
			var cache_key := [original, bounds, dark_interior]
			if not cache.has(cache_key):
				cache[cache_key] = _make_fade_material(original, bounds, dark_interior)
			mesh.set_surface_override_material(i, cache[cache_key])


func _make_fade_material(
	original: Material, bounds: AABB, dark_interior: bool
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FURNITURE_SHADER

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

	mat.set_shader_parameter("brightness", GameSettings.FURNITURE_BRIGHTNESS)
	mat.set_shader_parameter("fade_start", GameSettings.FADE_START)
	mat.set_shader_parameter("fade_end", GameSettings.FADE_END)
	mat.set_shader_parameter("model_center", bounds.get_center())
	mat.set_shader_parameter("model_half_extents", bounds.size * 0.5)
	mat.set_shader_parameter(
		"interior_darkness",
		GameSettings.FURNITURE_INTERIOR_DARKNESS if dark_interior else 0.0
	)
	return mat


## Places an unlit black core strictly inside the hollow interior of the model so peering
## through ajar windows or openings sees darkness rather than light from the far side.
func _make_interior_blocker(
	bounds: AABB, scale_factor: float, ground_sink: float, radius: float
) -> MeshInstance3D:
	var box := BoxMesh.new()
	var size := Vector3(
		bounds.size.x * 0.62,
		bounds.size.y * 0.64,
		bounds.size.z * 0.58
	) * scale_factor
	box.size = size

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color.BLACK
	box.material = mat

	var blocker := MeshInstance3D.new()
	blocker.name = "InteriorDarkCore"
	blocker.mesh = box
	blocker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blocker.visibility_range_end = GameSettings.FADE_END + radius + 0.2
	blocker.position = Vector3(0.0, size.y * 0.5 - ground_sink, 0.0)
	return blocker


## The box that holds the whole model, at its original size.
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
