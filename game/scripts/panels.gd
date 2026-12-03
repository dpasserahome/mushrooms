extends Node3D
## Builds the panels for a grid: four per cell, one on each wall, all facing into the cell.
## Panels are one-sided, so from behind they can't be seen.


func build(grid: CellGrid) -> void:
	for child in get_children():
		child.queue_free()

	var mesh := QuadMesh.new()
	mesh.size = Vector2(GameSettings.CELL_SIZE, GameSettings.PANEL_HEIGHT)
	mesh.material = _make_material(load(GameSettings.PLACEHOLDER_PANEL))

	for y in grid.height:
		for x in grid.width:
			for dir in CellGrid.STEP:
				var panel := MeshInstance3D.new()
				panel.name = "Panel_%d_%d_%s" % [x, y, "NESW"[dir]]
				panel.mesh = mesh
				panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				# Skip drawing panels once every corner is past the fade distance.
				panel.visibility_range_end = GameSettings.FADE_END + GameSettings.CELL_SIZE * 0.6
				var step: Vector2i = CellGrid.STEP[dir]
				var centre := Vector3(x, 0, y) * GameSettings.CELL_SIZE
				var offset := Vector3(step.x, 0, step.y) * GameSettings.CELL_SIZE / 2.0
				panel.position = centre + offset + Vector3.UP * GameSettings.PANEL_HEIGHT / 2.0
				# A quad faces +Z. Turn it so it faces back toward the cell centre.
				panel.rotation.y = deg_to_rad(CellGrid.facing_yaw(dir))
				add_child(panel)


func _make_material(texture: Texture2D) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = texture
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	# Fade out with distance. Setting "min" above "max" makes Godot fade far things, not near ones.
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	mat.distance_fade_min_distance = GameSettings.FADE_END
	mat.distance_fade_max_distance = GameSettings.FADE_START
	return mat
