shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_lambert_wrap;

// Low, wide, powdery spore puffs emitted near the open edge and drifting inward.
// Depth-softened so puffs curl around mushrooms and the floor without hard intersections.
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;

uniform vec3 color_core : source_color = vec3(0.56, 0.19, 0.11);
uniform vec3 color_edge : source_color = vec3(0.80, 0.35, 0.19);
uniform float opacity = 0.58;
uniform float soft_depth = 0.045;
uniform float reach = 4.32;
uniform float half_width = 4.0;
uniform float max_height = 0.13;
uniform float fade_start = 2.0;
uniform float fade_end = 8.0;
uniform vec3 origin_world = vec3(3.0, 0.0, -1.0);
uniform vec3 inward_dir = vec3(0.0, 0.0, 1.0);
uniform vec3 side_dir = vec3(1.0, 0.0, 0.0);
uniform vec3 glow_color : source_color = vec3(0.78, 0.16, 0.17);
uniform float glow_strength = 0.50;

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

void vertex() {
	puff_seed = INSTANCE_CUSTOM.x;

	// Slow, dreamy bounded sway and bob so puffs linger inside the ~0.1 m layer.
	vec3 base_pos = MODEL_MATRIX[3].xyz;
	float t = TIME;
	float sway_side = sin(t * 0.17 + puff_seed * 6.283 + base_pos.z * 0.65) * 0.11;
	float bob_y = sin(t * 0.22 + puff_seed * 11.3) * 0.017;
	vec3 offset_pos = base_pos + side_dir * sway_side + vec3(0.0, bob_y, 0.0);
	offset_pos.y = max(offset_pos.y, 0.025);

	// Camera-facing billboard that preserves the particle's world scale.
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

	// Light puffs from above so brightness stays steady as the player turns 90 degrees.
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	world_pos = (billboard * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 centered = (UV - 0.5) * 2.0;
	float r2 = dot(centered, centered);
	if (r2 > 1.0) {
		discard;
	}

	// Organic billowy silhouette + dusty spore grain churning very slowly.
	vec2 seed_offset = vec2(puff_seed * 17.3, puff_seed * 31.7);
	vec2 n_uv = centered * 2.1 + seed_offset + vec2(TIME * 0.018, -TIME * 0.011);
	float billow = 0.6 * value_noise(n_uv) + 0.4 * value_noise(n_uv * 2.4 + vec2(5.2, 11.8));
	float grain = value_noise(centered * 10.5 + seed_offset * 2.1);

	float radial = smoothstep(1.0, 0.08, sqrt(r2));
	float shape = radial * smoothstep(0.18, 0.74, billow + (1.0 - r2) * 0.36);
	shape *= mix(0.38, 1.50, grain);

	// Softly blend where the puff touches the floor, mushrooms, or walls.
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

	// Stay thick near the open edge (y = 0) and taper organically down to zero halfway across.
	vec3 rel = world_pos - origin_world;
	float along = dot(rel, inward_dir);
	float across = dot(rel, side_dir);
	float wave = value_noise(vec2(across * 0.50 + 3.1, TIME * 0.012));
	float local_reach = reach * (0.74 + 0.50 * wave);
	float inward_t = clamp((along - 0.35) / max(local_reach - 0.35, 0.2), 0.0, 1.0);
	float inward_fade = pow(1.0 - smoothstep(0.0, 1.0, inward_t), 1.25);
	float side_fade = 1.0 - smoothstep(half_width - 0.25, half_width + 0.15, abs(across));
	float top_fade = 1.0 - smoothstep(max_height * 0.80, max_height * 1.35, world_pos.y);

	// Avoid a puff filling the screen right on the camera lens, and match scene distance fade.
	float dist = length(VERTEX);
	float near_fade = smoothstep(0.22, 0.58, dist);
	float dist_fade = 1.0 - smoothstep(fade_start, fade_end, dist);

	float alpha = shape * COLOR.a * opacity * soft * inward_fade * side_fade * top_fade * near_fade * dist_fade;
	if (alpha < 0.004) {
		discard;
	}

	float tint = clamp((1.0 - radial) * 0.45 + (grain - 0.5) * 0.35 + (world_pos.y / max(max_height, 0.01)) * 0.28, 0.0, 1.0);
	vec3 col = mix(color_core, color_edge, tint);
	ALBEDO = col;
	BACKLIGHT = col * 0.35;
	float glow_pulse = 0.88 + 0.12 * sin(TIME * 0.24 + puff_seed * 6.283185);
	float glow_mask = mix(0.60, 1.15, radial) * glow_pulse * dist_fade;
	EMISSION = glow_color * glow_strength * glow_mask;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = clamp(alpha, 0.0, 0.85);
}
