shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_lambert_wrap;

// Tiny glowing rust-red spore specks drifting out of the open house door,
// lingering across the porch deck, and tumbling gently down the front stairs.
uniform vec3 color_core : source_color = vec3(0.42, 0.11, 0.075);
uniform vec3 color_edge : source_color = vec3(0.72, 0.26, 0.14);
uniform float opacity = 0.88;
uniform float bob_amplitude = 0.025;
uniform float sway_amplitude = 0.10;
uniform float fade_start = 2.0;
uniform float fade_end = 8.0;
uniform vec3 origin_world = vec3(3.0, 0.0, -1.0);
uniform vec3 inward_dir = vec3(0.0, 0.0, 1.0);
uniform vec3 side_dir = vec3(1.0, 0.0, 0.0);
uniform vec3 glow_color : source_color = vec3(0.78, 0.16, 0.17);
uniform float glow_strength = 0.65;

uniform float door_center_x = -1.08;
uniform float door_half_width = 0.30;
uniform float door_inner_z = -1.48;
uniform float door_wall_z = -1.14;
uniform float deck_height = 0.71;
uniform float deck_front_z = 0.15;
uniform float deck_spread_half_width = 1.42;
uniform float stair_min_x = -1.62;
uniform float stair_max_x = -0.35;
uniform float stair_end_z = 1.35;

varying float speck_seed;
varying vec3 world_pos;

float stair_surface_y(float z) {
	if (z <= deck_front_z) return deck_height;
	if (z <= 0.36) return mix(deck_height, 0.58, smoothstep(deck_front_z, 0.36, z));
	if (z <= 0.57) return mix(0.58, 0.43, smoothstep(0.36, 0.57, z));
	if (z <= 0.77) return mix(0.43, 0.29, smoothstep(0.57, 0.77, z));
	if (z <= 1.14) return mix(0.29, 0.16, smoothstep(0.77, 1.14, z));
	if (z <= 1.26) return mix(0.16, 0.00, smoothstep(1.14, 1.26, z));
	return 0.0;
}

void vertex() {
	speck_seed = INSTANCE_CUSTOM.x;

	vec3 base_pos = MODEL_MATRIX[3].xyz;
	vec3 rel = base_pos - origin_world;
	float along = dot(rel, inward_dir);
	float across = dot(rel, side_dir);

	float t = TIME;
	float phase = speck_seed * 6.283185;
	float sway_side = sin(t * 0.22 + phase) * sway_amplitude + cos(t * 0.13 + phase * 1.7) * sway_amplitude * 0.45;
	float bob_y = sin(t * 0.28 + phase * 1.3) * bob_amplitude + cos(t * 0.16 + phase * 0.7) * bob_amplitude * 0.4;

	float in_stairs = smoothstep(stair_min_x - 0.10, stair_min_x + 0.08, across + sway_side)
		* (1.0 - smoothstep(stair_max_x - 0.08, stair_max_x + 0.10, across + sway_side));
	float surf_y = mix(deck_height, stair_surface_y(along), in_stairs);

	// Inside and right outside the open doorway, let a few stray specks float modestly above the low mist.
	float door_lift = (1.0 - smoothstep(door_wall_z - 0.05, door_wall_z + 0.55, along))
		* pow(fract(speck_seed * 5.13), 1.8) * 0.32;

	vec3 offset_pos = base_pos + side_dir * sway_side + vec3(0.0, surf_y + bob_y + door_lift, 0.0);
	offset_pos.y = max(offset_pos.y, surf_y + 0.015);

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
	vec2 p = (UV - 0.5) * 2.0;
	float angle = speck_seed;
	float ca = cos(angle);
	float sa = sin(angle);
	vec2 rot_p = mat2(vec2(ca, sa), vec2(-sa, ca)) * p;
	rot_p.x *= 1.22;
	float r = length(rot_p);
	float dot_mask = smoothstep(1.0, 0.18, r);
	if (dot_mask < 0.01) {
		discard;
	}

	vec3 rel = world_pos - origin_world;
	float along = dot(rel, inward_dir);
	float across = dot(rel, side_dir);

	float back_fade = smoothstep(door_inner_z - 0.04, door_inner_z + 0.12, along);
	float out_of_door = smoothstep(door_wall_z - 0.04, door_wall_z + 0.50, along);
	float allowed_half = mix(door_half_width + 0.04, deck_spread_half_width, out_of_door);
	float deck_side_fade = 1.0 - smoothstep(allowed_half - 0.25, allowed_half + 0.12, abs(across - door_center_x));

	float past_deck = smoothstep(deck_front_z - 0.08, deck_front_z + 0.06, along);
	float in_stairs = smoothstep(stair_min_x + 0.01, stair_min_x + 0.10, across)
		* (1.0 - smoothstep(stair_max_x - 0.10, stair_max_x - 0.01, across));
	float stair_contain = mix(1.0, in_stairs, past_deck);

	float wall_clear = smoothstep(door_wall_z - 0.03, door_wall_z + 0.08, along);
	float in_door = 1.0 - smoothstep(door_half_width - 0.02, door_half_width + 0.05, abs(across - door_center_x));
	float wall_mask = max(wall_clear, in_door);

	float end_fade = 1.0 - smoothstep(stair_end_z - 0.05, stair_end_z + 0.65, along);

	float dist = length(VERTEX);
	float near_fade = smoothstep(0.18, 0.42, dist);
	float dist_fade = 1.0 - smoothstep(fade_start, fade_end, dist);

	float tumble = 0.76 + 0.24 * sin(TIME * (0.45 + fract(speck_seed * 0.73) * 0.55) + speck_seed * 6.283);
	float alpha = dot_mask * COLOR.a * opacity * back_fade * deck_side_fade * stair_contain * wall_mask * end_fade * near_fade * dist_fade * tumble;
	if (alpha < 0.01) {
		discard;
	}

	float tone = fract(speck_seed * 4.37);
	vec3 col = mix(color_core, color_edge, 0.35 + 0.65 * tone) * (1.05 + 0.25 * tumble);
	ALBEDO = col;
	BACKLIGHT = col * 0.45;
	float glow_mask = (0.70 + 0.45 * tumble) * dist_fade;
	EMISSION = glow_color * glow_strength * glow_mask;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = clamp(alpha, 0.0, 0.96);
}
