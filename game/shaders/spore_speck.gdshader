shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_lambert_wrap;

// Tiny drifting spore specks suspended inside the blanket and stray motes rising slightly higher.
uniform vec3 color_core : source_color = vec3(0.56, 0.19, 0.11);
uniform vec3 color_edge : source_color = vec3(0.80, 0.35, 0.19);
uniform float opacity = 0.92;
uniform float reach = 4.32;
uniform float half_width = 4.0;
uniform float max_height = 0.12;
uniform float bob_amplitude = 0.02;
uniform float sway_amplitude = 0.12;
uniform float fade_start = 2.0;
uniform float fade_end = 8.0;
uniform vec3 origin_world = vec3(3.0, 0.0, -1.0);
uniform vec3 inward_dir = vec3(0.0, 0.0, 1.0);
uniform vec3 side_dir = vec3(1.0, 0.0, 0.0);
uniform vec3 glow_color : source_color = vec3(0.78, 0.16, 0.17);
uniform float glow_strength = 0.65;

varying float speck_seed;
varying vec3 world_pos;

void vertex() {
	speck_seed = INSTANCE_CUSTOM.x;

	// Slow, suspended 3D drift so specks hang lazily in the night air without jitter.
	vec3 base_pos = MODEL_MATRIX[3].xyz;
	float t = TIME;
	float phase = speck_seed * 6.283185;
	float sway_side = sin(t * 0.20 + phase) * sway_amplitude + cos(t * 0.11 + phase * 1.7) * sway_amplitude * 0.45;
	float bob_y = sin(t * 0.26 + phase * 1.3) * bob_amplitude + cos(t * 0.15 + phase * 0.7) * bob_amplitude * 0.4;
	vec3 offset_pos = base_pos + side_dir * sway_side + vec3(0.0, bob_y, 0.0);
	offset_pos.y = clamp(offset_pos.y, 0.012, max_height);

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

	// Consistent overhead moonlight response regardless of camera heading.
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	world_pos = (billboard * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Slightly irregular tiny speck shape rather than a hard square.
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
	float inward_t = clamp((along - 0.20) / max(reach - 0.20, 0.2), 0.0, 1.0);
	float inward_fade = pow(1.0 - smoothstep(0.0, 1.0, inward_t), 1.1);
	float side_fade = 1.0 - smoothstep(half_width - 0.2, half_width + 0.15, abs(across));
	float floor_fade = smoothstep(0.005, 0.02, world_pos.y);

	float dist = length(VERTEX);
	float near_fade = smoothstep(0.18, 0.42, dist);
	float dist_fade = 1.0 - smoothstep(fade_start, fade_end, dist);

	// Slow, eerie glint as tiny specks turn lazily in the moonlight.
	float tumble = 0.76 + 0.24 * sin(TIME * (0.45 + fract(speck_seed * 0.73) * 0.55) + speck_seed * 6.283);
	float alpha = dot_mask * COLOR.a * opacity * inward_fade * side_fade * floor_fade * near_fade * dist_fade * tumble;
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
