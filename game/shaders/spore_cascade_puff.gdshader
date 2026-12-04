shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_lambert_wrap;

// Depth-softened 3D rolling spore puffs that emerge from the open house door,
// fan organically onto the porch deck, and tumble down the front stairs into the yard mist.
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;

uniform vec3 color_core : source_color = vec3(0.42, 0.11, 0.075);
uniform vec3 color_edge : source_color = vec3(0.72, 0.26, 0.14);
uniform float opacity = 0.66;
uniform float soft_depth = 0.055;
uniform float fade_start = 2.0;
uniform float fade_end = 8.0;
uniform vec3 origin_world = vec3(3.0, 0.0, -1.0);
uniform vec3 inward_dir = vec3(0.0, 0.0, 1.0);
uniform vec3 side_dir = vec3(1.0, 0.0, 0.0);
uniform vec3 glow_color : source_color = vec3(0.78, 0.16, 0.17);
uniform float glow_strength = 0.55;

// House doorway, porch deck, and stairs layout in SporeOrigin local space.
uniform float door_center_x = -1.08;
uniform float door_half_width = 0.30;
uniform float door_inner_z = -1.48;
uniform float door_wall_z = -1.14;
uniform float deck_height = 0.71;
uniform float deck_front_z = 0.15;
uniform float deck_spread_half_width = 1.38;
uniform float stair_min_x = -1.62;
uniform float stair_max_x = -0.35;
uniform float stair_end_z = 1.30;

varying float puff_seed;
varying vec3 world_pos;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float stair_surface_y(float z) {
	// Follows the porch deck (0.71) and glides smoothly over all 4 stair nosings down to ground (0.0).
	if (z <= deck_front_z) return deck_height;
	if (z <= 0.36) return mix(deck_height, 0.58, smoothstep(deck_front_z, 0.36, z));
	if (z <= 0.57) return mix(0.58, 0.43, smoothstep(0.36, 0.57, z));
	if (z <= 0.77) return mix(0.43, 0.29, smoothstep(0.57, 0.77, z));
	if (z <= 1.14) return mix(0.29, 0.16, smoothstep(0.77, 1.14, z));
	if (z <= 1.26) return mix(0.16, 0.00, smoothstep(1.14, 1.26, z));
	return 0.0;
}

void vertex() {
	puff_seed = INSTANCE_CUSTOM.x;

	// Particle base_pos.y is its offset above the local surface (deck or stair tread).
	vec3 base_pos = MODEL_MATRIX[3].xyz;
	vec3 rel = base_pos - origin_world;
	float along = dot(rel, inward_dir);
	float across = dot(rel, side_dir);

	float t = TIME;
	float sway_side = sin(t * 0.22 + puff_seed * 6.283 + along * 0.95) * 0.09;
	float bob_y = sin(t * 0.28 + puff_seed * 11.3) * 0.012;

	// Puffs inside the stair opening drop smoothly down the steps; puffs on the porch deck
	// beside the stairs stay low at porch deck height.
	float in_stairs = smoothstep(stair_min_x - 0.10, stair_min_x + 0.08, across + sway_side)
		* (1.0 - smoothstep(stair_max_x - 0.08, stair_max_x + 0.10, across + sway_side));
	float stair_y = stair_surface_y(along);
	float surf_y = mix(deck_height, stair_y, in_stairs);

	// Inside the dark doorway, allow a slight low swell right at the threshold before hugging the deck.
	float door_billow = (1.0 - smoothstep(door_wall_z - 0.05, door_wall_z + 0.35, along))
		* fract(puff_seed * 3.71) * 0.06;

	vec3 offset_pos = base_pos + side_dir * sway_side + vec3(0.0, surf_y + bob_y + door_billow, 0.0);
	offset_pos.y = max(offset_pos.y, surf_y + 0.02);

	vec3 scale = vec3(
		length(MODEL_MATRIX[0].xyz),
		length(MODEL_MATRIX[1].xyz),
		length(MODEL_MATRIX[2].xyz)
	);
	mat4 billboard = mat4(
		vec4(INV_VIEW_MATRIX[0].xyz * scale.x, 0.0),
		vec4(INV_VIEW_MATRIX[1].xyz * scale.y, 0.0),
		vec4(INV_VIEW_MATRIX[2].xyz * scale.z, 0.0),
		vec4(offset_pos, 1.0)
	);
	MODELVIEW_MATRIX = VIEW_MATRIX * billboard;

	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	world_pos = (billboard * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 centered = (UV - 0.5) * 2.0;
	float r2 = dot(centered, centered);
	if (r2 > 1.0) {
		discard;
	}

	vec2 seed_offset = vec2(puff_seed * 17.3, puff_seed * 31.7);
	vec2 n_uv = centered * 2.1 + seed_offset + vec2(TIME * 0.020, -TIME * 0.014);
	float billow = 0.6 * value_noise(n_uv) + 0.4 * value_noise(n_uv * 2.4 + vec2(5.2, 11.8));
	float grain = value_noise(centered * 10.5 + seed_offset * 2.1);

	float radial = smoothstep(1.0, 0.08, sqrt(r2));
	float shape = radial * smoothstep(0.18, 0.74, billow + (1.0 - r2) * 0.36);
	shape *= mix(0.40, 1.50, grain);

	// Softly blend where the puff touches the doorframe, balusters, stair risers, or floor.
	float depth_raw = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth_raw * 2.0 - 1.0);
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth_raw);
#endif
	vec4 scene_view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	scene_view.xyz /= scene_view.w;
	float depth_diff = VERTEX.z - scene_view.z;
	float soft = smoothstep(0.0, max(soft_depth, 0.005), depth_diff);

	vec3 rel = world_pos - origin_world;
	float along = dot(rel, inward_dir);
	float across = dot(rel, side_dir);

	// Keep puffs inside the doorway when behind the front house wall, fanning out organically on the deck.
	float back_fade = smoothstep(door_inner_z - 0.06, door_inner_z + 0.14, along);
	float out_of_door = smoothstep(door_wall_z - 0.04, door_wall_z + 0.38, along);
	float side_sign = step(door_center_x, across);
	float deck_wave = value_noise(vec2(along * 1.45 + side_sign * 4.1, TIME * 0.015));
	float side_bias = mix(0.86, 1.06, side_sign);
	float deck_half = deck_spread_half_width * side_bias * (0.76 + 0.38 * deck_wave);
	float allowed_half = mix(door_half_width + 0.04, deck_half, out_of_door);
	float deck_side_fade = 1.0 - smoothstep(allowed_half - 0.42, allowed_half + 0.08, abs(across - door_center_x));

	// Once approaching the front porch railing (along > deck_front_z - 0.14), keep puffs strictly
	// inside the stair rails so nothing floats in midair outside the stairs.
	float past_deck = smoothstep(deck_front_z - 0.14, deck_front_z + 0.02, along);
	float in_stairs = smoothstep(stair_min_x + 0.01, stair_min_x + 0.14, across)
		* (1.0 - smoothstep(stair_max_x - 0.14, stair_max_x - 0.01, across));
	float stair_contain = mix(1.0, in_stairs, past_deck);

	// Taper off smoothly once puffs have rolled out onto the yard floor into the main ground blanket.
	float end_fade = 1.0 - smoothstep(stair_end_z - 0.10, stair_end_z + 0.65, along);

	// Stay strictly out of the solid wall beside the doorway.
	float wall_clear = smoothstep(door_wall_z - 0.03, door_wall_z + 0.08, along);
	float in_door = 1.0 - smoothstep(door_half_width - 0.02, door_half_width + 0.06, abs(across - door_center_x));
	float wall_mask = max(wall_clear, in_door);

	float dist = length(VERTEX);
	float near_fade = smoothstep(0.22, 0.58, dist);
	float dist_fade = 1.0 - smoothstep(fade_start, fade_end, dist);

	float alpha = shape * COLOR.a * opacity * soft * back_fade * deck_side_fade * stair_contain * end_fade * wall_mask * near_fade * dist_fade;
	if (alpha < 0.004) {
		discard;
	}

	float tint = clamp((1.0 - radial) * 0.45 + (grain - 0.5) * 0.35, 0.0, 1.0);
	vec3 col = mix(color_core, color_edge, tint);
	ALBEDO = col;
	BACKLIGHT = col * 0.35;
	float glow_pulse = 0.88 + 0.12 * sin(TIME * 0.24 + puff_seed * 6.283185);
	float glow_mask = mix(0.62, 1.18, radial) * glow_pulse * dist_fade;
	EMISSION = glow_color * glow_strength * glow_mask;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = clamp(alpha, 0.0, 0.85);
}
