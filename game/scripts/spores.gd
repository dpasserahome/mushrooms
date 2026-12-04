extends Node3D
## Builds an organic, ground-level rust-red spore blanket originating at the open edge
## (FENCE_OPEN_SIDE) and tapering off halfway across the grid.
## Combines a thin powdery ground veil, depth-softened rolling puffs, and drifting spore specks
## (including stray specks that rise slightly higher above the ~0.1 m blanket).

const BLANKET_SHADER := preload("res://shaders/spore_blanket.gdshader")
const PUFF_SHADER := preload("res://shaders/spore_puff.gdshader")
const SPECK_SHADER := preload("res://shaders/spore_speck.gdshader")
const CASCADE_SHADER := preload("res://shaders/spore_cascade.gdshader")
const CASCADE_PUFF_SHADER := preload("res://shaders/spore_cascade_puff.gdshader")
const CASCADE_SPECK_SHADER := preload("res://shaders/spore_cascade_speck.gdshader")


var _palette: Dictionary = {}


func build(grid: CellGrid, preset: String = GameSettings.SPORE_COLOR_PRESET) -> void:
	for child in get_children():
		child.queue_free()
	_palette = GameSettings.spore_palette(preset)

	var frame := _open_edge_frame(grid)
	var span_width: float = frame["width"]
	var span_depth: float = frame["depth"]
	var origin_world: Vector3 = frame["origin"]
	var inward_dir: Vector3 = frame["inward"]
	var side_dir: Vector3 = frame["side"]
	var reach := span_depth * GameSettings.SPORE_REACH_FRACTION
	var stray_reach := span_depth * GameSettings.SPORE_STRAY_REACH_FRACTION

	var container := Node3D.new()
	container.name = "SporeOrigin"
	container.position = origin_world
	container.rotation.y = frame["yaw"]
	add_child(container)

	_build_blanket_layers(container, span_width, reach)
	_build_puffs(container, span_width, reach, origin_world, inward_dir, side_dir)
	_build_glow_lights(container, span_width, reach)
	_build_cascade_layers(container)
	_build_cascade_puffs(container, origin_world, inward_dir, side_dir)
	_build_cascade_specks(container, origin_world, inward_dir, side_dir)
	_build_cascade_glow_lights(container)
	_build_specks(
		container,
		"SporeSpecks",
		GameSettings.SPORE_SPECK_COUNT,
		GameSettings.SPORE_SPECK_SIZE,
		GameSettings.SPORE_SPECK_OPACITY,
		GameSettings.SPORE_SPECK_LIFETIME,
		0.018,
		GameSettings.SPORE_HEIGHT * 1.15,
		span_width,
		reach,
		origin_world,
		inward_dir,
		side_dir,
		0.018,
		0.12
	)
	_build_specks(
		container,
		"SporeStrays",
		GameSettings.SPORE_STRAY_COUNT,
		GameSettings.SPORE_STRAY_SIZE,
		GameSettings.SPORE_STRAY_OPACITY,
		GameSettings.SPORE_STRAY_LIFETIME,
		GameSettings.SPORE_HEIGHT * 0.70,
		GameSettings.SPORE_STRAY_MAX_HEIGHT,
		span_width,
		stray_reach,
		origin_world,
		inward_dir,
		side_dir,
		0.036,
		0.20
	)


## Computes a local coordinate frame anchored at the centre of the open edge on the floor,
## with local +Z pointing inward across the grid and local +X running along the open edge.
func _open_edge_frame(grid: CellGrid) -> Dictionary:
	var cell_size := GameSettings.CELL_SIZE
	var total_x := grid.width * cell_size
	var total_z := grid.height * cell_size
	var mid_x := (grid.width - 1) * 0.5 * cell_size
	var mid_z := (grid.height - 1) * 0.5 * cell_size

	match GameSettings.FENCE_OPEN_SIDE:
		CellGrid.SOUTH:
			return {
				"origin": Vector3(mid_x, 0.0, (grid.height - 0.5) * cell_size),
				"yaw": PI,
				"inward": Vector3(0.0, 0.0, -1.0),
				"side": Vector3(-1.0, 0.0, 0.0),
				"width": total_x,
				"depth": total_z,
			}
		CellGrid.WEST:
			return {
				"origin": Vector3(-0.5 * cell_size, 0.0, mid_z),
				"yaw": PI * 0.5,
				"inward": Vector3(1.0, 0.0, 0.0),
				"side": Vector3(0.0, 0.0, -1.0),
				"width": total_z,
				"depth": total_x,
			}
		CellGrid.EAST:
			return {
				"origin": Vector3((grid.width - 0.5) * cell_size, 0.0, mid_z),
				"yaw": -PI * 0.5,
				"inward": Vector3(-1.0, 0.0, 0.0),
				"side": Vector3(0.0, 0.0, 1.0),
				"width": total_z,
				"depth": total_x,
			}
		_:
			# CellGrid.NORTH (default): open edge along grid row y = 0, inward is south (+Z).
			return {
				"origin": Vector3(mid_x, 0.0, -0.5 * cell_size),
				"yaw": 0.0,
				"inward": Vector3(0.0, 0.0, 1.0),
				"side": Vector3(1.0, 0.0, 0.0),
				"width": total_x,
				"depth": total_z,
			}


func _build_blanket_layers(container: Node3D, span_width: float, reach: float) -> void:
	var count := maxi(GameSettings.SPORE_BLANKET_LAYERS, 1)
	var z_start := -0.45
	var z_end := reach * 1.48
	var plane_depth := z_end - z_start
	var plane_z_center := (z_start + z_end) * 0.5
	var min_y := 0.012
	var max_y := GameSettings.SPORE_HEIGHT

	for i in count:
		var frac := float(i) / float(maxi(count - 1, 1))
		var y := lerpf(min_y, max_y, frac)

		var mat := ShaderMaterial.new()
		mat.shader = BLANKET_SHADER
		mat.render_priority = 0
		mat.set_shader_parameter("color_core", _palette["core"])
		mat.set_shader_parameter("color_edge", _palette["edge"])
		mat.set_shader_parameter("opacity", GameSettings.SPORE_BLANKET_OPACITY)
		mat.set_shader_parameter("reach", reach)
		mat.set_shader_parameter("z_offset", plane_z_center)
		mat.set_shader_parameter("half_width", span_width * 0.5)
		mat.set_shader_parameter("layer_fraction", frac)
		mat.set_shader_parameter("drift_speed", GameSettings.SPORE_DRIFT_SPEED * lerpf(0.85, 1.20, frac))
		mat.set_shader_parameter("fade_start", GameSettings.FADE_START)
		mat.set_shader_parameter("fade_end", GameSettings.FADE_END)
		mat.set_shader_parameter("seed", float(GameSettings.SPORE_SEED) + float(i) * 1.37)
		mat.set_shader_parameter("glow_color", _palette["glow"])
		mat.set_shader_parameter("glow_strength", GameSettings.SPORE_BLANKET_GLOW * maxf(GameSettings.SPORE_GLOW_STRENGTH, 0.0))

		var plane := PlaneMesh.new()
		plane.size = Vector2(span_width + 0.16, plane_depth)
		plane.material = mat

		var mesh := MeshInstance3D.new()
		mesh.name = "BlanketLayer_%d" % i
		mesh.mesh = plane
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.position = Vector3(0.0, y, plane_z_center)
		container.add_child(mesh)


func _build_puffs(
	container: Node3D,
	span_width: float,
	reach: float,
	origin_world: Vector3,
	inward_dir: Vector3,
	side_dir: Vector3,
) -> void:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	var emit_depth := reach * 0.54
	process.emission_box_extents = Vector3(
		span_width * 0.49,
		GameSettings.SPORE_HEIGHT * 0.36,
		emit_depth * 0.5
	)
	# Flat horizontal drift keeps 100% of puffs inside the ~0.1 m blanket; vertical bobbing is done in the shader.
	process.direction = Vector3(0.0, 0.0, 1.0)
	process.spread = 18.0
	process.flatness = 1.0
	process.initial_velocity_min = GameSettings.SPORE_DRIFT_SPEED * 0.65
	process.initial_velocity_max = GameSettings.SPORE_DRIFT_SPEED * 1.45
	process.gravity = Vector3.ZERO
	process.damping_min = 0.02
	process.damping_max = 0.05
	process.angle_min = 0.0
	process.angle_max = 360.0
	process.scale_min = 0.72
	process.scale_max = 1.32
	process.scale_curve = _make_scale_curve(0.75, 1.25)
	process.color_ramp = _make_alpha_ramp(0.16, 0.64)

	var draw_mat := ShaderMaterial.new()
	draw_mat.shader = PUFF_SHADER
	draw_mat.render_priority = 1
	draw_mat.set_shader_parameter("color_core", _palette["core"])
	draw_mat.set_shader_parameter("color_edge", _palette["edge"])
	draw_mat.set_shader_parameter("opacity", GameSettings.SPORE_PUFF_OPACITY)
	draw_mat.set_shader_parameter("soft_depth", GameSettings.SPORE_PUFF_SOFT_DEPTH)
	draw_mat.set_shader_parameter("reach", reach)
	draw_mat.set_shader_parameter("half_width", span_width * 0.5)
	draw_mat.set_shader_parameter("max_height", GameSettings.SPORE_HEIGHT * 1.55)
	draw_mat.set_shader_parameter("fade_start", GameSettings.FADE_START)
	draw_mat.set_shader_parameter("fade_end", GameSettings.FADE_END)
	draw_mat.set_shader_parameter("origin_world", origin_world)
	draw_mat.set_shader_parameter("inward_dir", inward_dir)
	draw_mat.set_shader_parameter("side_dir", side_dir)
	draw_mat.set_shader_parameter("glow_color", _palette["glow"])
	draw_mat.set_shader_parameter("glow_strength", GameSettings.SPORE_PUFF_GLOW * maxf(GameSettings.SPORE_GLOW_STRENGTH, 0.0))

	var quad := QuadMesh.new()
	quad.size = GameSettings.SPORE_PUFF_SIZE
	quad.material = draw_mat

	var particles := GPUParticles3D.new()
	particles.name = "SporePuffs"
	particles.amount = GameSettings.SPORE_PUFF_COUNT
	particles.lifetime = GameSettings.SPORE_PUFF_LIFETIME
	particles.preprocess = GameSettings.SPORE_PREPROCESS
	particles.randomness = 0.50
	particles.local_coords = true
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.process_material = process
	particles.draw_pass_1 = quad
	particles.position = Vector3(0.0, GameSettings.SPORE_HEIGHT * 0.62, emit_depth * 0.5 - 0.32)
	particles.visibility_aabb = AABB(
		Vector3(-span_width * 0.6, -0.2, -0.8),
		Vector3(span_width * 1.2, 0.8, reach * 1.8)
	)
	container.add_child(particles)


func _build_specks(
	container: Node3D,
	node_name: String,
	count: int,
	speck_size: float,
	speck_opacity: float,
	lifetime: float,
	min_height: float,
	max_height: float,
	span_width: float,
	reach: float,
	origin_world: Vector3,
	inward_dir: Vector3,
	side_dir: Vector3,
	bob_amplitude: float,
	sway_amplitude: float,
) -> void:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	var emit_depth := reach * 0.68
	var height_mid := (min_height + max_height) * 0.5
	var height_half := maxf((max_height - min_height) * 0.5, 0.01)
	process.emission_box_extents = Vector3(span_width * 0.49, height_half, emit_depth * 0.5)
	# Flat horizontal drift keeps specks inside their height band; bobbing and sway happen in the shader.
	process.direction = Vector3(0.0, 0.0, 1.0)
	process.spread = 26.0
	process.flatness = 1.0
	process.initial_velocity_min = GameSettings.SPORE_DRIFT_SPEED * 0.35
	process.initial_velocity_max = GameSettings.SPORE_DRIFT_SPEED * 1.15
	process.gravity = Vector3.ZERO
	process.angle_min = 0.0
	process.angle_max = 360.0
	process.scale_min = 0.55
	process.scale_max = 1.45
	process.color_ramp = _make_alpha_ramp(0.15, 0.72)

	var draw_mat := ShaderMaterial.new()
	draw_mat.shader = SPECK_SHADER
	draw_mat.render_priority = 2
	draw_mat.set_shader_parameter("color_core", _palette["core"])
	draw_mat.set_shader_parameter("color_edge", _palette["edge"])
	draw_mat.set_shader_parameter("opacity", speck_opacity)
	draw_mat.set_shader_parameter("reach", reach)
	draw_mat.set_shader_parameter("half_width", span_width * 0.5)
	draw_mat.set_shader_parameter("max_height", max_height + bob_amplitude)
	draw_mat.set_shader_parameter("bob_amplitude", bob_amplitude)
	draw_mat.set_shader_parameter("sway_amplitude", sway_amplitude)
	draw_mat.set_shader_parameter("fade_start", GameSettings.FADE_START)
	draw_mat.set_shader_parameter("fade_end", GameSettings.FADE_END)
	draw_mat.set_shader_parameter("origin_world", origin_world)
	draw_mat.set_shader_parameter("inward_dir", inward_dir)
	draw_mat.set_shader_parameter("side_dir", side_dir)
	draw_mat.set_shader_parameter("glow_color", _palette["glow"])
	draw_mat.set_shader_parameter("glow_strength", GameSettings.SPORE_SPECK_GLOW * maxf(GameSettings.SPORE_GLOW_STRENGTH, 0.0))

	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * speck_size
	quad.material = draw_mat

	var particles := GPUParticles3D.new()
	particles.name = node_name
	particles.amount = count
	particles.lifetime = lifetime
	particles.preprocess = GameSettings.SPORE_PREPROCESS
	particles.randomness = 0.55
	particles.local_coords = true
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.process_material = process
	particles.draw_pass_1 = quad
	particles.position = Vector3(0.0, height_mid, emit_depth * 0.5 - 0.12)
	particles.visibility_aabb = AABB(
		Vector3(-span_width * 0.6, -0.2, -0.8),
		Vector3(span_width * 1.2, max_height + 0.6, reach * 1.8)
	)
	container.add_child(particles)


func _build_glow_lights(container: Node3D, span_width: float, reach: float) -> void:
	var count := GameSettings.SPORE_GLOW_LIGHT_COUNT
	var energy := GameSettings.SPORE_GLOW_LIGHT_ENERGY * maxf(GameSettings.SPORE_GLOW_STRENGTH, 0.0)
	if count <= 0 or energy <= 0.0:
		return
	var z_pos := reach * 0.38
	var half_span := span_width * 0.36
	for i in count:
		var t := 0.0 if count == 1 else (float(i) / float(count - 1)) * 2.0 - 1.0
		var light := OmniLight3D.new()
		light.name = "SporeGlowLight_%d" % i
		light.light_color = _palette["light"]
		light.light_energy = energy
		light.light_specular = GameSettings.SPORE_GLOW_LIGHT_SPECULAR
		light.omni_range = GameSettings.SPORE_GLOW_LIGHT_RANGE
		light.omni_attenuation = GameSettings.SPORE_GLOW_LIGHT_ATTENUATION
		light.shadow_enabled = false
		light.position = Vector3(t * half_span, GameSettings.SPORE_GLOW_LIGHT_HEIGHT, z_pos)
		container.add_child(light)


func _make_alpha_ramp(fade_in_end: float, fade_out_start: float) -> GradientTexture1D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, fade_in_end, fade_out_start, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 0.0),
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	var tex := GradientTexture1D.new()
	tex.gradient = grad
	return tex


func _make_scale_curve(start_scale: float, end_scale: float) -> CurveTexture:
	var curve := Curve.new()
	curve.min_value = 0.0
	curve.max_value = maxf(start_scale, end_scale) + 0.2
	curve.add_point(Vector2(0.0, start_scale))
	curve.add_point(Vector2(1.0, end_scale))
	var tex := CurveTexture.new()
	tex.curve = curve
	return tex


func _cascade_layout() -> Dictionary:
	var house_x := GameSettings.HOUSE_LATERAL_OFFSET
	var door_center_x := house_x + GameSettings.SPORE_DOOR_CENTER_X_OFFSET
	var stair_min_x := house_x + GameSettings.SPORE_STAIR_MIN_X_OFFSET
	var stair_max_x := house_x + GameSettings.SPORE_STAIR_MAX_X_OFFSET
	return {
		"door_center_x": door_center_x,
		"door_half_width": GameSettings.SPORE_DOOR_HALF_WIDTH,
		"door_inner_z": GameSettings.SPORE_DOOR_INNER_Z,
		"door_wall_z": GameSettings.SPORE_DOOR_WALL_Z,
		"deck_height": GameSettings.SPORE_DECK_HEIGHT,
		"deck_front_z": GameSettings.SPORE_DECK_FRONT_Z,
		"deck_spread_half_width": GameSettings.SPORE_DECK_SPREAD_HALF_WIDTH,
		"stair_min_x": stair_min_x,
		"stair_max_x": stair_max_x,
		"stair_center_x": 0.5 * (stair_min_x + stair_max_x),
		"stair_end_z": GameSettings.SPORE_STAIR_END_Z,
	}


func _stair_surface_y(z: float) -> float:
	var deck_z := GameSettings.SPORE_DECK_FRONT_Z
	var deck_h := GameSettings.SPORE_DECK_HEIGHT
	if z <= deck_z:
		return deck_h
	if z <= 0.36:
		return lerpf(deck_h, 0.58, smoothstep(deck_z, 0.36, z))
	if z <= 0.57:
		return lerpf(0.58, 0.43, smoothstep(0.36, 0.57, z))
	if z <= 0.77:
		return lerpf(0.43, 0.29, smoothstep(0.57, 0.77, z))
	if z <= 1.14:
		return lerpf(0.29, 0.16, smoothstep(0.77, 1.14, z))
	if z <= 1.26:
		return lerpf(0.16, 0.0, smoothstep(1.14, 1.26, z))
	return 0.0


func _apply_cascade_layout_uniforms(mat: ShaderMaterial, layout: Dictionary) -> void:
	mat.set_shader_parameter("door_center_x", layout["door_center_x"])
	mat.set_shader_parameter("door_half_width", layout["door_half_width"])
	mat.set_shader_parameter("door_inner_z", layout["door_inner_z"])
	mat.set_shader_parameter("door_wall_z", layout["door_wall_z"])
	mat.set_shader_parameter("deck_front_z", layout["deck_front_z"])
	mat.set_shader_parameter("deck_spread_half_width", layout["deck_spread_half_width"])
	mat.set_shader_parameter("stair_min_x", layout["stair_min_x"])
	mat.set_shader_parameter("stair_max_x", layout["stair_max_x"])
	mat.set_shader_parameter("stair_end_z", layout["stair_end_z"])


func _build_cascade_layers(container: Node3D) -> void:
	var layout := _cascade_layout()
	var count := maxi(GameSettings.SPORE_CASCADE_LAYERS, 1)
	var deck_margin: float = layout["deck_spread_half_width"] + 0.65
	var deck_min_x: float = layout["door_center_x"] - deck_margin
	var deck_max_x: float = layout["door_center_x"] + deck_margin

	for i in count:
		var frac := float(i) / float(maxi(count - 1, 1))

		# Part 1: Doorway & porch deck veil (fans organically out onto the deck around the door).
		var deck_mat := _make_cascade_veil_material(layout, i, frac, false)
		var deck_mesh := _make_contoured_mesh(
			deck_min_x,
			deck_max_x,
			layout["door_inner_z"],
			layout["deck_front_z"] + 0.10,
			28,
			18,
			frac,
			false,
			layout
		)
		deck_mesh.surface_set_material(0, deck_mat)
		var deck_node := MeshInstance3D.new()
		deck_node.name = "DeckVeilLayer_%d" % i
		deck_node.mesh = deck_mesh
		deck_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		container.add_child(deck_node)

		# Part 2: Sloped stair cascade veil (pours smoothly down the steps into the yard mist).
		var stair_mat := _make_cascade_veil_material(layout, i, frac, true)
		var stair_mesh := _make_contoured_mesh(
			layout["stair_min_x"],
			layout["stair_max_x"],
			layout["deck_front_z"] - 0.06,
			layout["stair_end_z"] + 0.08,
			16,
			28,
			frac,
			true,
			layout
		)
		stair_mesh.surface_set_material(0, stair_mat)
		var stair_node := MeshInstance3D.new()
		stair_node.name = "StairVeilLayer_%d" % i
		stair_node.mesh = stair_mesh
		stair_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		container.add_child(stair_node)


func _make_cascade_veil_material(
	layout: Dictionary, layer_idx: int, frac: float, is_stair: bool
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = CASCADE_SHADER
	mat.render_priority = 0
	mat.set_shader_parameter("color_core", _palette["core"])
	mat.set_shader_parameter("color_edge", _palette["edge"])
	mat.set_shader_parameter("opacity", GameSettings.SPORE_CASCADE_OPACITY)
	mat.set_shader_parameter("soft_depth", 0.035)
	mat.set_shader_parameter("layer_fraction", frac)
	mat.set_shader_parameter("drift_speed", GameSettings.SPORE_CASCADE_DRIFT_SPEED * lerpf(0.85, 1.20, frac))
	mat.set_shader_parameter("fade_start", GameSettings.FADE_START)
	mat.set_shader_parameter("fade_end", GameSettings.FADE_END)
	mat.set_shader_parameter("seed", float(GameSettings.SPORE_SEED) + 17.3 + float(layer_idx) * 1.37)
	mat.set_shader_parameter("glow_color", _palette["glow"])
	mat.set_shader_parameter("glow_strength", GameSettings.SPORE_BLANKET_GLOW * maxf(GameSettings.SPORE_GLOW_STRENGTH, 0.0))
	mat.set_shader_parameter("is_stair_mesh", 1.0 if is_stair else 0.0)
	_apply_cascade_layout_uniforms(mat, layout)
	return mat


func _make_contoured_mesh(
	min_x: float,
	max_x: float,
	min_z: float,
	max_z: float,
	seg_x: int,
	seg_z: int,
	frac: float,
	is_stair: bool,
	layout: Dictionary,
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var cols := seg_x + 1
	var rows := seg_z + 1
	var door_x: float = layout["door_center_x"]
	var door_hw: float = layout["door_half_width"]
	var door_wall_z: float = layout["door_wall_z"]
	var deck_h: float = layout["deck_height"]

	for iz in rows:
		var vz := float(iz) / float(seg_z)
		var z := lerpf(min_z, max_z, vz)
		var base_y := _stair_surface_y(z) if is_stair else (
			deck_h if z <= layout["deck_front_z"] else _stair_surface_y(z)
		)
		var dy_dz := (_stair_surface_y(z + 0.02) - _stair_surface_y(z - 0.02)) / 0.04
		var normal := Vector3(0.0, 1.0, -dy_dz).normalized() if is_stair else Vector3.UP

		for ix in cols:
			var vx := float(ix) / float(seg_x)
			var x := lerpf(min_x, max_x, vx)
			var top_offset := GameSettings.SPORE_CASCADE_HEIGHT
			if not is_stair:
				var in_door_z := 1.0 - smoothstep(door_wall_z - 0.05, door_wall_z + 0.60, z)
				var in_door_x := 1.0 - smoothstep(door_hw - 0.02, door_hw + 0.35, absf(x - door_x))
				top_offset = lerpf(GameSettings.SPORE_CASCADE_HEIGHT, GameSettings.SPORE_DOOR_RISE_HEIGHT, in_door_z * in_door_x)
			var y := base_y + lerpf(0.015, top_offset, frac)
			st.set_normal(normal)
			st.set_uv(Vector2(vx, vz))
			st.add_vertex(Vector3(x, y, z))

	for iz in seg_z:
		for ix in seg_x:
			var a := iz * cols + ix
			var b := a + 1
			var c := a + cols
			var d := c + 1
			st.add_index(a)
			st.add_index(b)
			st.add_index(c)
			st.add_index(b)
			st.add_index(d)
			st.add_index(c)

	return st.commit()


func _build_cascade_puffs(
	container: Node3D,
	origin_world: Vector3,
	inward_dir: Vector3,
	side_dir: Vector3,
) -> void:
	var layout := _cascade_layout()
	var draw_mat := ShaderMaterial.new()
	draw_mat.shader = CASCADE_PUFF_SHADER
	draw_mat.render_priority = 1
	draw_mat.set_shader_parameter("color_core", _palette["core"])
	draw_mat.set_shader_parameter("color_edge", _palette["edge"])
	draw_mat.set_shader_parameter("opacity", GameSettings.SPORE_CASCADE_PUFF_OPACITY)
	draw_mat.set_shader_parameter("soft_depth", GameSettings.SPORE_CASCADE_PUFF_SOFT_DEPTH)
	draw_mat.set_shader_parameter("fade_start", GameSettings.FADE_START)
	draw_mat.set_shader_parameter("fade_end", GameSettings.FADE_END)
	draw_mat.set_shader_parameter("origin_world", origin_world)
	draw_mat.set_shader_parameter("inward_dir", inward_dir)
	draw_mat.set_shader_parameter("side_dir", side_dir)
	draw_mat.set_shader_parameter("glow_color", _palette["glow"])
	draw_mat.set_shader_parameter("glow_strength", GameSettings.SPORE_PUFF_GLOW * maxf(GameSettings.SPORE_GLOW_STRENGTH, 0.0))
	draw_mat.set_shader_parameter("deck_height", layout["deck_height"])
	_apply_cascade_layout_uniforms(draw_mat, layout)

	var quad := QuadMesh.new()
	quad.size = GameSettings.SPORE_CASCADE_PUFF_SIZE
	quad.material = draw_mat

	# Emitter 1: Puffs emerging low from inside the open doorway and fanning onto the porch deck & top stairs.
	var door_proc := ParticleProcessMaterial.new()
	door_proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	door_proc.emission_box_extents = Vector3(layout["door_half_width"] * 0.85, 0.028, 0.24)
	door_proc.direction = Vector3(0.0, 0.0, 1.0)
	door_proc.spread = 60.0
	door_proc.flatness = 1.0
	door_proc.initial_velocity_min = 0.08
	door_proc.initial_velocity_max = 0.20
	door_proc.gravity = Vector3.ZERO
	door_proc.damping_min = 0.03
	door_proc.damping_max = 0.07
	door_proc.angle_min = 0.0
	door_proc.angle_max = 360.0
	door_proc.scale_min = 0.70
	door_proc.scale_max = 1.18
	door_proc.scale_curve = _make_scale_curve(0.70, 1.20)
	door_proc.color_ramp = _make_alpha_ramp(0.14, 0.62)

	var door_particles := GPUParticles3D.new()
	door_particles.name = "DoorDeckPuffs"
	door_particles.amount = GameSettings.SPORE_DOOR_PUFF_COUNT
	door_particles.lifetime = GameSettings.SPORE_CASCADE_PUFF_LIFETIME
	door_particles.preprocess = GameSettings.SPORE_CASCADE_PUFF_LIFETIME
	door_particles.randomness = 0.50
	door_particles.local_coords = true
	door_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	door_particles.process_material = door_proc
	door_particles.draw_pass_1 = quad
	door_particles.position = Vector3(
		layout["door_center_x"],
		0.052,
		lerpf(layout["door_inner_z"], layout["door_wall_z"], 0.55)
	)
	door_particles.visibility_aabb = AABB(Vector3(-2.6, -0.3, -1.2), Vector3(5.2, 2.2, 4.4))
	container.add_child(door_particles)

	# Emitter 2: Slow, low curling puffs spreading sideways out from the doorway across the porch deck
	# behind the inner left and right porch railings so the mist doesn't look like a straight carpet.
	var deck_proc := ParticleProcessMaterial.new()
	deck_proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	deck_proc.emission_box_extents = Vector3(layout["deck_spread_half_width"] * 0.92, 0.030, 0.44)
	deck_proc.direction = Vector3(0.0, 0.0, 1.0)
	deck_proc.spread = 120.0
	deck_proc.flatness = 1.0
	deck_proc.initial_velocity_min = 0.025
	deck_proc.initial_velocity_max = 0.065
	deck_proc.gravity = Vector3.ZERO
	deck_proc.damping_min = 0.03
	deck_proc.damping_max = 0.06
	deck_proc.angle_min = 0.0
	deck_proc.angle_max = 360.0
	deck_proc.scale_min = 0.72
	deck_proc.scale_max = 1.22
	deck_proc.scale_curve = _make_scale_curve(0.72, 1.20)
	deck_proc.color_ramp = _make_alpha_ramp(0.18, 0.64)

	var deck_particles := GPUParticles3D.new()
	deck_particles.name = "DeckSpreadPuffs"
	deck_particles.amount = GameSettings.SPORE_DECK_PUFF_COUNT
	deck_particles.lifetime = GameSettings.SPORE_CASCADE_PUFF_LIFETIME
	deck_particles.preprocess = GameSettings.SPORE_CASCADE_PUFF_LIFETIME
	deck_particles.randomness = 0.55
	deck_particles.local_coords = true
	deck_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	deck_particles.process_material = deck_proc
	deck_particles.draw_pass_1 = quad
	deck_particles.position = Vector3(
		layout["door_center_x"],
		0.062,
		lerpf(layout["door_wall_z"], layout["deck_front_z"], 0.48)
	)
	deck_particles.visibility_aabb = AABB(Vector3(-2.8, -0.3, -1.2), Vector3(5.6, 2.2, 3.0))
	container.add_child(deck_particles)

	# Emitter 3: Continuous rolling puffs pouring from the porch threshold down the stairs into the yard.
	var stair_proc := ParticleProcessMaterial.new()
	stair_proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	var stair_half_w: float = 0.5 * (layout["stair_max_x"] - layout["stair_min_x"])
	stair_proc.emission_box_extents = Vector3(stair_half_w * 0.88, 0.032, 0.85)
	stair_proc.direction = Vector3(0.0, 0.0, 1.0)
	stair_proc.spread = 24.0
	stair_proc.flatness = 1.0
	stair_proc.initial_velocity_min = 0.07
	stair_proc.initial_velocity_max = 0.16
	stair_proc.gravity = Vector3.ZERO
	stair_proc.damping_min = 0.02
	stair_proc.damping_max = 0.05
	stair_proc.angle_min = 0.0
	stair_proc.angle_max = 360.0
	stair_proc.scale_min = 0.68
	stair_proc.scale_max = 1.20
	stair_proc.scale_curve = _make_scale_curve(0.75, 1.24)
	stair_proc.color_ramp = _make_alpha_ramp(0.16, 0.64)

	var stair_particles := GPUParticles3D.new()
	stair_particles.name = "StairCascadePuffs"
	stair_particles.amount = GameSettings.SPORE_STAIR_PUFF_COUNT
	stair_particles.lifetime = GameSettings.SPORE_CASCADE_PUFF_LIFETIME
	stair_particles.preprocess = GameSettings.SPORE_CASCADE_PUFF_LIFETIME
	stair_particles.randomness = 0.50
	stair_particles.local_coords = true
	stair_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stair_particles.process_material = stair_proc
	stair_particles.draw_pass_1 = quad
	stair_particles.position = Vector3(layout["stair_center_x"], 0.055, 0.20)
	stair_particles.visibility_aabb = AABB(Vector3(-2.0, -0.3, -1.6), Vector3(4.0, 2.0, 4.0))
	container.add_child(stair_particles)


func _build_cascade_specks(
	container: Node3D,
	origin_world: Vector3,
	inward_dir: Vector3,
	side_dir: Vector3,
) -> void:
	var layout := _cascade_layout()
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(layout["deck_spread_half_width"] * 0.90, 0.08, 1.32)
	process.direction = Vector3(0.0, 0.0, 1.0)
	process.spread = 36.0
	process.flatness = 1.0
	process.initial_velocity_min = 0.04
	process.initial_velocity_max = 0.12
	process.gravity = Vector3.ZERO
	process.angle_min = 0.0
	process.angle_max = 360.0
	process.scale_min = 0.55
	process.scale_max = 1.45
	process.color_ramp = _make_alpha_ramp(0.15, 0.70)

	var draw_mat := ShaderMaterial.new()
	draw_mat.shader = CASCADE_SPECK_SHADER
	draw_mat.render_priority = 2
	draw_mat.set_shader_parameter("color_core", _palette["core"])
	draw_mat.set_shader_parameter("color_edge", _palette["edge"])
	draw_mat.set_shader_parameter("opacity", GameSettings.SPORE_CASCADE_SPECK_OPACITY)
	draw_mat.set_shader_parameter("bob_amplitude", 0.025)
	draw_mat.set_shader_parameter("sway_amplitude", 0.10)
	draw_mat.set_shader_parameter("fade_start", GameSettings.FADE_START)
	draw_mat.set_shader_parameter("fade_end", GameSettings.FADE_END)
	draw_mat.set_shader_parameter("origin_world", origin_world)
	draw_mat.set_shader_parameter("inward_dir", inward_dir)
	draw_mat.set_shader_parameter("side_dir", side_dir)
	draw_mat.set_shader_parameter("glow_color", _palette["glow"])
	draw_mat.set_shader_parameter("glow_strength", GameSettings.SPORE_SPECK_GLOW * maxf(GameSettings.SPORE_GLOW_STRENGTH, 0.0))
	draw_mat.set_shader_parameter("deck_height", layout["deck_height"])
	_apply_cascade_layout_uniforms(draw_mat, layout)

	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * GameSettings.SPORE_CASCADE_SPECK_SIZE
	quad.material = draw_mat

	var particles := GPUParticles3D.new()
	particles.name = "DoorStairSpecks"
	particles.amount = GameSettings.SPORE_CASCADE_SPECK_COUNT
	particles.lifetime = GameSettings.SPORE_CASCADE_SPECK_LIFETIME
	particles.preprocess = GameSettings.SPORE_CASCADE_SPECK_LIFETIME
	particles.randomness = 0.55
	particles.local_coords = true
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.process_material = process
	particles.draw_pass_1 = quad
	particles.position = Vector3(layout["door_center_x"], 0.11, -0.15)
	particles.visibility_aabb = AABB(Vector3(-2.4, -0.3, -1.8), Vector3(4.8, 2.2, 4.4))
	container.add_child(particles)


func _build_cascade_glow_lights(container: Node3D) -> void:
	var strength := maxf(GameSettings.SPORE_GLOW_STRENGTH, 0.0)
	if strength <= 0.0:
		return
	var layout := _cascade_layout()

	var door_energy := GameSettings.SPORE_DOOR_GLOW_ENERGY * strength
	if door_energy > 0.0:
		var door_light := OmniLight3D.new()
		door_light.name = "SporeDoorGlowLight"
		door_light.light_color = _palette["light"]
		door_light.light_energy = door_energy
		door_light.light_specular = GameSettings.SPORE_GLOW_LIGHT_SPECULAR
		door_light.omni_range = GameSettings.SPORE_DOOR_GLOW_RANGE
		door_light.omni_attenuation = GameSettings.SPORE_GLOW_LIGHT_ATTENUATION
		door_light.shadow_enabled = false
		door_light.position = Vector3(
			layout["door_center_x"],
			layout["deck_height"] + 0.25,
			layout["door_wall_z"] + 0.22
		)
		container.add_child(door_light)

	var stair_energy := GameSettings.SPORE_STAIR_GLOW_ENERGY * strength
	if stair_energy > 0.0:
		var stair_light := OmniLight3D.new()
		stair_light.name = "SporeStairGlowLight"
		stair_light.light_color = _palette["light"]
		stair_light.light_energy = stair_energy
		stair_light.light_specular = GameSettings.SPORE_GLOW_LIGHT_SPECULAR
		stair_light.omni_range = GameSettings.SPORE_STAIR_GLOW_RANGE
		stair_light.omni_attenuation = GameSettings.SPORE_GLOW_LIGHT_ATTENUATION
		stair_light.shadow_enabled = false
		stair_light.position = Vector3(layout["stair_center_x"], 0.62, 0.38)
		container.add_child(stair_light)
