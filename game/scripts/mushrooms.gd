extends Node3D
## Scatters mushrooms on the floor of each cell: a random number per cell, at random spots,
## each turned a random way and given a slight random size variation.
## This is a test. Later, placement will come from the map file.


func build(grid: CellGrid, exclusions: Array[Dictionary] = []) -> void:
	for child in get_children():
		child.queue_free()

	var excluded_radius := {}
	var excluded_rects: Array[Rect2] = []
	for entry: Dictionary in exclusions:
		if entry.has("cell"):
			var cell: Vector2i = entry["cell"]
			var radius: float = entry["radius"]
			excluded_radius[cell] = maxf(excluded_radius.get(cell, 0.0), radius)
		elif entry.has("rect"):
			excluded_rects.append(entry["rect"])

	var catalog: Array[Dictionary] = []
	for config: Dictionary in GameSettings.MUSHROOM_TYPES:
		var model: PackedScene = load(config["model"])
		var bounds := _model_bounds(model)
		catalog.append({
			"model": model,
			"bounds": bounds,
			"base_scale": config["height"] / bounds.size.y,
			"min_count": config["min_count"],
			"max_count": config["max_count"],
			"scale_min": config["scale_min"],
			"scale_max": config["scale_max"],
		})

	var faded := {}  # each model material, mapped to its copy that fades with distance

	var rng := RandomNumberGenerator.new()
	rng.seed = GameSettings.MUSHROOM_SEED
	var half := GameSettings.CELL_SIZE / 2.0 - GameSettings.MUSHROOM_WALL_GAP

	for y in grid.height:
		for x in grid.width:
			var cell := Vector2i(x, y)
			var keep_out: float = excluded_radius.get(cell, 0.0)
			var centre := Vector3(x, 0, y) * GameSettings.CELL_SIZE
			var placed: Array[Vector2] = []
			for type_index in catalog.size():
				var entry: Dictionary = catalog[type_index]
				var model: PackedScene = entry["model"]
				var bounds: AABB = entry["bounds"]
				var base_scale: float = entry["base_scale"]
				var count := rng.randi_range(entry["min_count"], entry["max_count"])
				for i in count:
					var spot := _free_spot(rng, half, placed, keep_out, centre, excluded_rects)
					var scale_factor := base_scale * rng.randf_range(
						entry["scale_min"], entry["scale_max"]
					)
					var yaw := rng.randf_range(0.0, TAU)
					if _is_excluded(spot, keep_out, centre, excluded_rects):
						continue
					placed.append(spot)
					# The model's centre is in its middle. Raise it so its base sits on the floor.
					var lift := -bounds.position.y * scale_factor
					var mushroom: Node3D = model.instantiate()
					mushroom.name = "Mushroom_%d_%d_%d_%d" % [x, y, type_index + 1, i]
					mushroom.scale = Vector3.ONE * scale_factor
					mushroom.position = centre + Vector3(spot.x, lift, spot.y)
					mushroom.rotation.y = yaw
					_use_faded_materials(mushroom, faded)
					add_child(mushroom)


## Swaps the model's materials for copies that fade out with distance, like the panels,
## and skips drawing meshes completely once they are past the fade distance.
## Copies are made once and shared by all mushrooms.
func _use_faded_materials(mushroom: Node3D, faded: Dictionary) -> void:
	for mesh: MeshInstance3D in mushroom.find_children("*", "MeshInstance3D", true, false):
		# Stop sending triangles to the graphics card once the mushroom has fully faded out.
		mesh.visibility_range_end = GameSettings.FADE_END + 0.2
		for i in mesh.mesh.get_surface_count():
			var original := mesh.get_active_material(i)
			if not original is BaseMaterial3D:
				continue
			if not faded.has(original):
				var copy: BaseMaterial3D = original.duplicate()
				# Dithering fades by leaving out a growing share of pixels. Unlike see-through
				# fading, it keeps the mushroom solid, so it is always drawn correctly
				# behind or in front of panels.
				copy.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
				# Setting "min" above "max" makes Godot fade far things, not near ones.
				copy.distance_fade_min_distance = GameSettings.FADE_END
				copy.distance_fade_max_distance = GameSettings.FADE_START
				faded[original] = copy
			mesh.set_surface_override_material(i, faded[original])


## Picks a random spot in the cell, trying a few times to keep clear of mushrooms already placed
## and any furniture or structure footprints.
func _free_spot(
	rng: RandomNumberGenerator,
	half: float,
	placed: Array[Vector2],
	keep_out: float = 0.0,
	centre: Vector3 = Vector3.ZERO,
	excluded_rects: Array[Rect2] = []
) -> Vector2:
	var spot := Vector2.ZERO
	for attempt in 20:
		spot = Vector2(rng.randf_range(-half, half), rng.randf_range(-half, half))
		if _is_excluded(spot, keep_out, centre, excluded_rects):
			continue
		var clear := true
		for other in placed:
			if spot.distance_to(other) < GameSettings.MUSHROOM_SPACING:
				clear = false
				break
		if clear:
			break
	return spot


func _is_excluded(
	spot: Vector2, keep_out: float, centre: Vector3, excluded_rects: Array[Rect2]
) -> bool:
	if keep_out > 0.0 and spot.length() < keep_out:
		return true
	if not excluded_rects.is_empty():
		var world_xz := Vector2(centre.x + spot.x, centre.z + spot.y)
		for rect: Rect2 in excluded_rects:
			if rect.has_point(world_xz):
				return true
	return false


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
