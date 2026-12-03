shader_type spatial;
render_mode cull_disabled;

// Fence model textures (copied from the imported GLB material at load time).
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D metallic_roughness_tex : filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;

uniform float roughness_factor = 1.0;
uniform float metallic_factor = 1.0;
uniform float normal_scale = 1.0;

// World-space anti-repetition weathering settings that span seamlessly across all sections on a side.
uniform float macro_scale = 2.9;
uniform float shade_strength = 0.30;
uniform float patina_strength = 0.32;
uniform float moss_strength = 0.36;
uniform float streak_strength = 0.14;
uniform float ground_damp_height = 0.36;
uniform float ground_damp_strength = 0.36;
uniform float brightness = 1.22;

// Distance fade matching panels, mushrooms and floor.
uniform float fade_start = 2.0;
uniform float fade_end = 8.0;
uniform float seed = 1.0;

varying vec3 world_pos;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

// Smooth 3D value noise so weathering flows cleanly across N/S/E/W walls and around corners.
float value_noise_3d(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);

	float n000 = hash13(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash13(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash13(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash13(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash13(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash13(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash13(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash13(i + vec3(1.0, 1.0, 1.0));

	float nx00 = mix(n000, n100, u.x);
	float nx10 = mix(n010, n110, u.x);
	float nx01 = mix(n001, n101, u.x);
	float nx11 = mix(n011, n111, u.x);

	float nxy0 = mix(nx00, nx10, u.y);
	float nxy1 = mix(nx01, nx11, u.y);

	return mix(nxy0, nxy1, u.z);
}

float fbm3(vec3 p) {
	float a = value_noise_3d(p);
	float b = value_noise_3d(p * 2.07 + vec3(11.3, 5.7, 19.1));
	// Stretch the bell-shaped two-octave average back across [0, 1] so broad patches read clearly.
	return smoothstep(0.22, 0.78, 0.65 * a + 0.35 * b);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 col = texture(albedo_tex, UV).rgb;
	vec4 mr = texture(metallic_roughness_tex, UV);
	vec3 seed_off = vec3(seed * 4.3, seed * 2.1, seed * 6.7);

	float inv_scale = 1.0 / max(macro_scale, 0.2);

	// 1. Broad diagonal dappled canopy shade sweeping smoothly across all sections on a side.
	vec3 canopy_p = vec3(
		world_pos.x + world_pos.y * 0.55,
		world_pos.y * 0.85,
		world_pos.z + world_pos.y * 0.55
	) * inv_scale + seed_off;
	float canopy_n = fbm3(canopy_p);
	float shade = mix(1.0 - shade_strength, 1.0 + shade_strength * 0.55, canopy_n);

	// 2. Dry silvered-wood vs wet dark-wood patina across the side.
	// Softening dark spots in dry patches and deepening them in wet patches hides repeating stains.
	float patina_n = fbm3(world_pos * inv_scale * 0.92 + seed_off + vec3(23.4, 7.1, 31.8));
	float dry_mask = smoothstep(0.45, 0.82, patina_n) * patina_strength;
	float wet_mask = smoothstep(0.55, 0.18, patina_n) * patina_strength;
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	vec3 dry_wood = mix(vec3(lum), col, 0.58) * vec3(1.06, 1.05, 1.00) + vec3(0.032, 0.030, 0.026);
	vec3 wet_wood = pow(max(col, vec3(0.0001)), vec3(1.18)) * vec3(0.95, 0.90, 0.82);
	col = mix(col, dry_wood, dry_mask);
	col = mix(col, wet_wood, wet_mask);

	// 3. Continuous mossy / lichen weathering veil crossing section joints.
	float moss_broad = fbm3(world_pos * inv_scale * 1.45 + seed_off + vec3(41.2, 13.5, 9.8));
	float moss_detail = value_noise_3d(world_pos * 2.6 + seed_off + vec3(3.1, 9.4, 15.7));
	float moss_n = moss_broad * 0.72 + moss_detail * 0.28;
	float moss_mask = smoothstep(0.44, 0.76, moss_n) * moss_strength;
	vec3 moss_tint = vec3(0.19, 0.25, 0.11);
	col = mix(col, col * vec3(0.76, 0.94, 0.64) * 0.68 + moss_tint * 0.32, moss_mask);

	// 4. Subtle vertical rain-stain streaks in world space (breaks up repeating plank tone).
	float streak_n = fbm3(world_pos * vec3(2.8, 0.42, 2.8) + seed_off + vec3(5.2, 17.9, 27.3));
	float streak = mix(1.0 - streak_strength, 1.0 + streak_strength * 0.45, streak_n);

	// 5. Wavy rising damp band near the floor so the fence feels rooted in the forest ground.
	float damp_wave = fbm3(vec3(world_pos.x, 0.0, world_pos.z) * 0.75 + seed_off + vec3(14.1, 0.0, 8.6));
	float local_damp_h = ground_damp_height * mix(0.45, 1.55, damp_wave);
	float damp = 1.0 - smoothstep(0.0, max(local_damp_h, 0.02), world_pos.y);
	float damp_darken = 1.0 - damp * ground_damp_strength;
	vec3 damp_tint = mix(vec3(1.0), vec3(0.84, 0.90, 0.80), damp * ground_damp_strength);

	col = col * shade * streak * damp_darken * damp_tint * brightness;

	// Fade smoothly into the black background over the same distances as panels, mushrooms and floor.
	float dist = length(VERTEX);
	float fade = 1.0 - smoothstep(fade_start, fade_end, dist);

	float rough = clamp(mr.g * roughness_factor + moss_mask * 0.25 - wet_mask * 0.12, 0.04, 1.0);
	float metal = mr.b * metallic_factor;

	ALBEDO = col * fade;
	ROUGHNESS = mix(1.0, rough, fade);
	METALLIC = metal * fade;
	SPECULAR = 0.25 * fade;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = normal_scale * fade;
}
