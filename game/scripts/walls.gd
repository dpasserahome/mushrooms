extends Node3D
## Builds 3D fence walls along three outer sides of the grid, leaving one side open.
## Shares the DECAY_GRADIENT_* settings with the floor. Clean sections get per-section
## sag, post lean, and per-plank warp/depth variation so boards are not geometrically
## perfect, while the shader spreads rot plank-by-plank with creeping tendrils.

const FENCE_SHADER := preload("res://shaders/fence_wall.gdshader")


func build(grid: CellGrid) -> void:
	for child in get_children():
		child.queue_free()

	var rot_frame := _rot_gradient_frame(grid)
	var rotted_raw := _load_model_data(GameSettings.FENCE_MODEL)
	if rotted_raw.is_empty():
		push_error("Could not find a mesh in fence model: %s" % GameSettings.FENCE_MODEL)
		return
	var clean_raw := _load_model_data(GameSettings.FENCE_CLEAN_MODEL)

	var rotted := _prepare_variant(rotted_raw, rotted_raw["material"], false, rot_frame)
	var clean := (
		_prepare_variant(clean_raw, rotted_raw["material"], true, rot_frame)
		if not clean_raw.is_empty()
		else rotted
	)

	var center_xz: Vector2 = rot_frame["center"]
	var inward_xz: Vector2 = rot_frame["inward"]
	var span: float = maxf(rot_frame["span"], 0.001)
	var rot_end := GameSettings.DECAY_GRADIENT_START
	var rot_full := rot_end - maxf(GameSettings.DECAY_GRADIENT_LENGTH, 0.01)
	# Keep the clean (plank-rotted) model longer so individual warped boards carry the
	# entire transition and early-to-mid rot; switch to the chewed-up 3D mushroom fence
	# only once a section is deeply consumed.
	var rot_model_cutoff := rot_full - (
		GameSettings.DECAY_GRADIENT_WIGGLE * 1.15
		+ GameSettings.FENCE_PLANK_ROT_JUMP
		+ 0.10
	)
	var half_section := (GameSettings.CELL_SIZE + GameSettings.FENCE_WIDTH_OVERLAP) * 0.5

	for dir: int in [CellGrid.NORTH, CellGrid.EAST, CellGrid.SOUTH, CellGrid.WEST]:
		var cells := _edge_cells(grid, dir)
		if dir == GameSettings.FENCE_OPEN_SIDE:
			cells = cells.filter(func(c: Vector2i) -> bool: return c in GameSettings.FENCE_OPEN_SIDE_CELLS)
			if cells.is_empty():
				continue
		var step: Vector2i = CellGrid.STEP[dir]
		var outward := Vector3(step.x, 0.0, step.y)
		var along := Vector3(-outward.z, 0.0, outward.x)
		var yaw := deg_to_rad(CellGrid.facing_yaw(dir))

		for index in cells.size():
			var cell: Vector2i = cells[index]
			var depth_shift := GameSettings.FENCE_DEPTH_JITTER if (index % 2 == 0) else -GameSettings.FENCE_DEPTH_JITTER

			var centre := Vector3(cell.x, 0.0, cell.y) * GameSettings.CELL_SIZE
			var wall_dist := GameSettings.CELL_SIZE * 0.5 + GameSettings.FENCE_WALL_OFFSET + depth_shift
			var base_pos := centre + outward * wall_dist

			# Measure both ends of this fence section along the rotated house-to-south axis.
			var end_a := base_pos - along * half_section
			var end_b := base_pos + along * half_section
			var prog_a := 0.5 + (Vector2(end_a.x, end_a.z) - center_xz).dot(inward_xz) / span
			var prog_b := 0.5 + (Vector2(end_b.x, end_b.z) - center_xz).dot(inward_xz) / span
			var section_max_prog := maxf(prog_a, prog_b)
			var use_rotted := section_max_prog <= rot_model_cutoff
			var variant: Dictionary = rotted if use_rotted else clean

			var section_mesh: ArrayMesh = variant["mesh"]
			if not use_rotted and not clean_raw.is_empty():
				# Mirror alternating clean sections so identical wood knots never repeat side by side.
				var mirror_x := ((cell.x + cell.y + dir) % 2 == 1)
				var section_seed := GameSettings.FENCE_SEED * 97 + dir * 31 + cell.x * 13 + cell.y * 7
				var section_mid_prog := (prog_a + prog_b) * 0.5
				var rot_boost := clampf(1.0 - (section_mid_prog - rot_full) / maxf(rot_end - rot_full, 0.1), 0.0, 1.0)
				section_mesh = _deform_clean_section(
					clean_raw["mesh"],
					clean_raw["bounds"],
					variant["material"],
					variant["scale"],
					base_pos,
					yaw,
					section_seed,
					mirror_x,
					rot_boost
				)

			var section := MeshInstance3D.new()
			section.name = "Fence_%s_%d_%d" % ["NESW"[dir], cell.x, cell.y]
			section.mesh = section_mesh
			# Stop drawing once every corner of the section has faded fully to black.
			section.visibility_range_end = GameSettings.FADE_END + GameSettings.CELL_SIZE * 0.8
			section.scale = variant["scale"]
			section.rotation.y = yaw
			section.position = base_pos + Vector3.UP * float(variant["lift"])
			add_child(section)


## Builds a subtly imperfect copy of the clean fence mesh for one section:
## - Unwelds each of the 12 vertical planks so boards step in/out, bow, and twist slightly.
## - Adds gentle rail sag and shared world-space post height/lean variation so the top line is never ruler-flat.
## - Recomputes normals on moved plank faces so moonlight catches crooked boards naturally.
func _deform_clean_section(
	source: ArrayMesh,
	bounds: AABB,
	material: Material,
	mesh_scale: Vector3,
	base_pos: Vector3,
	yaw: float,
	section_seed: int,
	mirror_x: bool,
	rot_boost: float,
) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = section_seed

	var plank_count := maxi(GameSettings.FENCE_PLANK_COUNT, 1)
	var min_x := bounds.position.x
	var max_x := bounds.end.x
	var min_y := bounds.position.y
	var max_y := bounds.end.y
	var size_x := maxf(bounds.size.x, 0.001)
	var size_y := maxf(bounds.size.y, 0.001)

	# Inner plank span between the two end posts in model space.
	var plank_min_x := -0.878
	var plank_max_x := 0.876
	var plank_span_x := plank_max_x - plank_min_x
	var plank_w := plank_span_x / float(plank_count)
	var plank_min_y := -0.544
	var plank_max_y := 0.512
	var plank_span_y := plank_max_y - plank_min_y

	# Convert metre-based deformation settings into model space.
	var inv_sx := 1.0 / maxf(mesh_scale.x, 0.001)
	var inv_sy := 1.0 / maxf(mesh_scale.y, 0.001)
	var inv_sz := 1.0 / maxf(mesh_scale.z, 0.001)

	# Slightly amplify board warp and looseness on sections closer to the rot zone.
	var warp_mult := lerpf(1.0, 1.45, rot_boost)
	var plank_depth := PackedFloat32Array()
	var plank_bow := PackedFloat32Array()
	var plank_twist := PackedFloat32Array()
	var plank_y_shift := PackedFloat32Array()
	plank_depth.resize(plank_count)
	plank_bow.resize(plank_count)
	plank_twist.resize(plank_count)
	plank_y_shift.resize(plank_count)
	for i in plank_count:
		plank_depth[i] = rng.randf_range(-1.0, 1.0) * GameSettings.FENCE_PLANK_DEPTH_JITTER * warp_mult * inv_sz
		plank_bow[i] = rng.randf_range(-1.0, 1.0) * GameSettings.FENCE_PLANK_BOW * warp_mult * inv_sz
		plank_twist[i] = rng.randf_range(-1.0, 1.0) * GameSettings.FENCE_PLANK_TWIST * warp_mult * inv_sz
		plank_y_shift[i] = rng.randf_range(-0.004, 0.004) * warp_mult * inv_sy

	# Shared world-space post jitter so two neighbouring sections meet cleanly at every post and corner.
	var basis_y := Basis(Vector3.UP, yaw)
	var left_post_world := base_pos + basis_y * Vector3(min_x * mesh_scale.x, 0.0, 0.0)
	var right_post_world := base_pos + basis_y * Vector3(max_x * mesh_scale.x, 0.0, 0.0)
	var left_post_h := _world_post_hash(left_post_world, 11.3) * GameSettings.FENCE_POST_HEIGHT_JITTER * inv_sy
	var right_post_h := _world_post_hash(right_post_world, 11.3) * GameSettings.FENCE_POST_HEIGHT_JITTER * inv_sy
	var left_post_lean := _world_post_hash(left_post_world, 37.9) * GameSettings.FENCE_POST_LEAN * inv_sz
	var right_post_lean := _world_post_hash(right_post_world, 37.9) * GameSettings.FENCE_POST_LEAN * inv_sz

	var mid_sag_y := rng.randf_range(-1.0, 0.35) * GameSettings.FENCE_RAIL_SAG * warp_mult * inv_sy
	var mid_bow_z := rng.randf_range(-0.75, 0.75) * GameSettings.FENCE_RAIL_SAG * warp_mult * inv_sz

	var out := ArrayMesh.new()
	for s in source.get_surface_count():
		var arrays := source.surface_get_arrays(s)
		var src_verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var src_norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var src_tans: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
		var src_uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var src_idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]

		var has_norms := src_norms != null and not src_norms.is_empty()
		var has_tans := src_tans != null and not src_tans.is_empty()
		var has_uvs := src_uvs != null and not src_uvs.is_empty()

		var out_verts := PackedVector3Array()
		var out_norms := PackedVector3Array()
		var out_tans := PackedFloat32Array()
		var out_uvs := PackedVector2Array()

		var tri_count := src_idx.size() / 3
		for t in tri_count:
			var i0 := src_idx[t * 3]
			var i1 := src_idx[t * 3 + 1]
			var i2 := src_idx[t * 3 + 2]
			var tri_indices := [i0, i2, i1] if mirror_x else [i0, i1, i2]

			var v0 := src_verts[tri_indices[0]]
			var v1 := src_verts[tri_indices[1]]
			var v2 := src_verts[tri_indices[2]]
			if mirror_x:
				v0.x = -v0.x
				v1.x = -v1.x
				v2.x = -v2.x

			var tri_min_x := minf(v0.x, minf(v1.x, v2.x))
			var tri_max_x := maxf(v0.x, maxf(v1.x, v2.x))
			var tri_min_y := minf(v0.y, minf(v1.y, v2.y))
			var tri_max_y := maxf(v0.y, maxf(v1.y, v2.y))

			# Identify triangles that belong strictly to one of the 12 vertical planks.
			var is_plank_tri := (
				tri_min_x >= plank_min_x - 0.005
				and tri_max_x <= plank_max_x + 0.005
				and tri_min_y >= plank_min_y - 0.005
				and tri_max_y <= plank_max_y + 0.005
				and (tri_max_x - tri_min_x) <= plank_w * 1.15
				and (tri_max_y - tri_min_y) > 0.004
			)
			var pid := -1
			var plank_cx := 0.0
			if is_plank_tri:
				var cx := (v0.x + v1.x + v2.x) / 3.0
				pid = clampi(int(floor((cx - plank_min_x) / plank_w)), 0, plank_count - 1)
				plank_cx = plank_min_x + (float(pid) + 0.5) * plank_w

			var moved: Array[Vector3] = [v0, v1, v2]
			for k in 3:
				var p: Vector3 = moved[k]
				var u_frac := clampf((p.x - min_x) / size_x, 0.0, 1.0)
				var y_frac := clampf((p.y - min_y) / size_y, 0.0, 1.0)
				var span_arch := sin(u_frac * PI)

				# Section-wide post lean, post height difference, and gentle rail sag.
				var dy := lerpf(left_post_h, right_post_h, u_frac) * y_frac + mid_sag_y * span_arch * y_frac
				var dz := lerpf(left_post_lean, right_post_lean, u_frac) * y_frac + mid_bow_z * span_arch * y_frac
				var dx := 0.0

				if pid >= 0:
					var py_frac := clampf((p.y - plank_min_y) / plank_span_y, 0.0, 1.0)
					var py_bow := sin(py_frac * PI)
					var local_edge := clampf((p.x - plank_cx) / (plank_w * 0.5), -1.0, 1.0)
					# Slightly widen each unwelded plank by ~2.5 mm so depth steps never reveal slits.
					dx += local_edge * 0.0025 * inv_sx
					dz += plank_depth[pid] + plank_bow[pid] * py_bow + plank_twist[pid] * local_edge
					dy += plank_y_shift[pid] * py_bow

				moved[k] = Vector3(p.x + dx, p.y + dy, p.z + dz)

			var face_n := (moved[1] - moved[0]).cross(moved[2] - moved[0])
			var has_face_n := face_n.length_squared() > 1e-10
			if has_face_n:
				face_n = face_n.normalized()

			for k in 3:
				var src_i: int = tri_indices[k]
				out_verts.append(moved[k])
				if has_norms:
					var n := src_norms[src_i]
					if mirror_x:
						n.x = -n.x
					# Blend toward the deformed face normal on planks so moonlight catches bowed/twisted boards.
					if pid >= 0 and has_face_n:
						if face_n.dot(n) < 0.0:
							face_n = -face_n
						n = n.lerp(face_n, 0.85).normalized()
					out_norms.append(n)
				if has_tans:
					var tx := src_tans[src_i * 4]
					var ty := src_tans[src_i * 4 + 1]
					var tz := src_tans[src_i * 4 + 2]
					var tw := src_tans[src_i * 4 + 3]
					if mirror_x:
						tx = -tx
						tw = -tw
					out_tans.append(tx)
					out_tans.append(ty)
					out_tans.append(tz)
					out_tans.append(tw)
				if has_uvs:
					out_uvs.append(src_uvs[src_i])

		var new_arrays := []
		new_arrays.resize(Mesh.ARRAY_MAX)
		new_arrays[Mesh.ARRAY_VERTEX] = out_verts
		if has_norms:
			new_arrays[Mesh.ARRAY_NORMAL] = out_norms
		if has_tans:
			new_arrays[Mesh.ARRAY_TANGENT] = out_tans
		if has_uvs:
			new_arrays[Mesh.ARRAY_TEX_UV] = out_uvs
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, new_arrays)
		out.surface_set_material(s, material)

	return out


## Deterministic hash in [-1, 1] keyed by quantized world post position so overlapping posts match.
func _world_post_hash(pos: Vector3, salt: float) -> float:
	var qx := roundf(pos.x * 2.0) * 0.5
	var qz := roundf(pos.z * 2.0) * 0.5
	var v := sin(qx * 12.9898 + qz * 78.233 + salt + float(GameSettings.FENCE_SEED) * 3.17) * 43758.5453
	return (v - floorf(v)) * 2.0 - 1.0


func _load_model_data(model_path: String) -> Dictionary:
	var scene: PackedScene = load(model_path)
	if scene == null:
		return {}
	return _extract_mesh_data(scene)


## Builds the shared shader material and fit transform for one fence model variant.
func _prepare_variant(
	extracted: Dictionary,
	rot_source_material: Material,
	is_clean: bool,
	rot_frame: Dictionary,
) -> Dictionary:
	var base_mesh: ArrayMesh = extracted["mesh"]
	var bounds: AABB = extracted["bounds"]
	var material := _make_material(extracted["material"], rot_source_material, bounds, is_clean, rot_frame)
	var shared_mesh := _mesh_with_material(base_mesh, material)

	var target_width := GameSettings.CELL_SIZE + GameSettings.FENCE_WIDTH_OVERLAP
	var scale_x := target_width / bounds.size.x
	var scale_y := GameSettings.FENCE_HEIGHT / bounds.size.y
	var scale_z := (scale_x + scale_y) * 0.5
	var lift := -bounds.position.y * scale_y - GameSettings.FENCE_GROUND_SINK

	return {
		"mesh": shared_mesh,
		"material": material,
		"scale": Vector3(scale_x, scale_y, scale_z),
		"lift": lift,
	}


## Computes the rotated gradient axes anchored at the centre of the grid,
## matching floor.gd exactly so the floor and fence dividing lines line up.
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


func _make_material(
	original: Material,
	rot_source: Material,
	bounds: AABB,
	is_clean: bool,
	rot_frame: Dictionary,
) -> ShaderMaterial:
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

	# Pass the rotted fence's textures so clean sections can consume planks with real rotted wood.
	if rot_source is BaseMaterial3D:
		var rot_base := rot_source as BaseMaterial3D
		if rot_base.albedo_texture != null:
			mat.set_shader_parameter("rot_albedo_tex", rot_base.albedo_texture)
		if rot_base.roughness_texture != null:
			mat.set_shader_parameter("rot_mr_tex", rot_base.roughness_texture)
		elif rot_base.metallic_texture != null:
			mat.set_shader_parameter("rot_mr_tex", rot_base.metallic_texture)
		if rot_base.normal_texture != null:
			mat.set_shader_parameter("rot_normal_tex", rot_base.normal_texture)
		mat.set_shader_parameter("rot_roughness_factor", rot_base.roughness)
		mat.set_shader_parameter("rot_metallic_factor", rot_base.metallic)
		mat.set_shader_parameter("rot_normal_scale", rot_base.normal_scale)

	var rot_end := GameSettings.DECAY_GRADIENT_START
	var rot_full := rot_end - maxf(GameSettings.DECAY_GRADIENT_LENGTH, 0.01)

	mat.set_shader_parameter("bounds_min", bounds.position)
	mat.set_shader_parameter("bounds_size", bounds.size)
	mat.set_shader_parameter("plank_count", float(GameSettings.FENCE_PLANK_COUNT))
	mat.set_shader_parameter("macro_scale", GameSettings.FENCE_MACRO_SCALE)
	mat.set_shader_parameter("shade_strength", GameSettings.FENCE_SHADE_STRENGTH)
	mat.set_shader_parameter("patina_strength", GameSettings.FENCE_PATINA_STRENGTH)
	mat.set_shader_parameter("moss_strength", GameSettings.FENCE_MOSS_STRENGTH)
	mat.set_shader_parameter("streak_strength", GameSettings.FENCE_STREAK_STRENGTH)
	mat.set_shader_parameter("ground_damp_height", GameSettings.FENCE_GROUND_DAMP_HEIGHT)
	mat.set_shader_parameter("ground_damp_strength", GameSettings.FENCE_GROUND_DAMP_STRENGTH)
	mat.set_shader_parameter("clean_brightness", GameSettings.FENCE_CLEAN_BRIGHTNESS)
	mat.set_shader_parameter("rot_brightness", GameSettings.FENCE_BRIGHTNESS)
	mat.set_shader_parameter("clean_plank_tone_var", GameSettings.FENCE_CLEAN_PLANK_TONE_VAR)
	mat.set_shader_parameter("clean_weather_strength", GameSettings.FENCE_CLEAN_WEATHER_STRENGTH)
	mat.set_shader_parameter("clean_dirt_strength", GameSettings.FENCE_CLEAN_DIRT_STRENGTH)
	mat.set_shader_parameter("is_clean_model", 1.0 if is_clean else 0.0)
	mat.set_shader_parameter("rot_center_xz", rot_frame["center"])
	mat.set_shader_parameter("rot_inward_xz", rot_frame["inward"])
	mat.set_shader_parameter("rot_perp_xz", rot_frame["perp"])
	mat.set_shader_parameter("rot_span", rot_frame["span"])
	mat.set_shader_parameter("rot_tex_full_fraction", rot_full)
	mat.set_shader_parameter("rot_tex_end_fraction", rot_end)
	mat.set_shader_parameter("rot_wiggle_scale", GameSettings.DECAY_GRADIENT_WIGGLE_SCALE)
	mat.set_shader_parameter("rot_wiggle_amount", GameSettings.DECAY_GRADIENT_WIGGLE)
	mat.set_shader_parameter("rot_line_seed", float(GameSettings.FLOOR_SEED))
	mat.set_shader_parameter("plank_rot_jump", GameSettings.FENCE_PLANK_ROT_JUMP)
	mat.set_shader_parameter("tendril_strength", GameSettings.FENCE_TENDRIL_STRENGTH)
	mat.set_shader_parameter("rot_age_strength", GameSettings.FENCE_ROT_AGE_STRENGTH)
	mat.set_shader_parameter("rot_stain_strength", GameSettings.FENCE_ROT_STAIN_STRENGTH)
	mat.set_shader_parameter("rot_spore_strength", GameSettings.FENCE_ROT_SPORE_STRENGTH)
	mat.set_shader_parameter("spore_color", GameSettings.spore_palette()["core"])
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
