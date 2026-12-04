extends Node3D
## Builds an organic, ground-level rust-red spore blanket originating at the open edge
## (FENCE_OPEN_SIDE) and tapering off halfway across the grid.
## Combines a thin powdery ground veil, depth-softened rolling puffs, and drifting spore specks
## (including stray specks that rise slightly higher above the ~0.1 m blanket).

const BLANKET_SHADER := preload("res://shaders/spore_blanket.gdshader")
const PUFF_SHADER := preload("res://shaders/spore_puff.gdshader")
const SPECK_SHADER := preload("res://shaders/spore_speck.gdshader")


func build(grid: CellGrid) -> void:
	for child in get_children():
		child.queue_free()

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
		mat.set_shader_parameter("color_core", GameSettings.SPORE_COLOR_CORE)
		mat.set_shader_parameter("color_edge", GameSettings.SPORE_COLOR_EDGE)
		mat.set_shader_parameter("opacity", GameSettings.SPORE_BLANKET_OPACITY)
		mat.set_shader_parameter("reach", reach)
		mat.set_shader_parameter("z_offset", plane_z_center)
		mat.set_shader_parameter("half_width", span_width * 0.5)
		mat.set_shader_parameter("layer_fraction", frac)
		mat.set_shader_parameter("drift_speed", GameSettings.SPORE_DRIFT_SPEED * lerpf(0.85, 1.20, frac))
		mat.set_shader_parameter("fade_start", GameSettings.FADE_START)
		mat.set_shader_parameter("fade_end", GameSettings.FADE_END)
		mat.set_shader_parameter("seed", float(GameSettings.SPORE_SEED) + float(i) * 1.37)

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
	draw_mat.set_shader_parameter("color_core", GameSettings.SPORE_COLOR_CORE)
	draw_mat.set_shader_parameter("color_edge", GameSettings.SPORE_COLOR_EDGE)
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
	draw_mat.set_shader_parameter("color_core", GameSettings.SPORE_COLOR_CORE)
	draw_mat.set_shader_parameter("color_edge", GameSettings.SPORE_COLOR_EDGE)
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
