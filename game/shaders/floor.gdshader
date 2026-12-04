shader_type spatial;
render_mode cull_back;

// Four square rot/decay floor photos and a normal grass photo.
// Edges do not need to be seamless because every patch stays inside the photo
// and blends smoothly into its neighbours.
uniform sampler2D tex_0 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D tex_1 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D tex_2 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D tex_3 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

uniform float patch_size = 0.7;
uniform float uv_radius_0 = 0.44;
uniform float uv_radius_rest = 0.35;
uniform float grass_patch_size = 0.62;
uniform float grass_uv_radius = 0.38;
uniform float grass_brightness = 0.72;
uniform float height_contrast = 0.9;
uniform float blend_depth = 0.24;
uniform float macro_scale = 3.5;
uniform float macro_strength = 0.14;
uniform float brightness = 1.2;
uniform float fade_start = 2.0;
uniform float fade_end = 8.0;
uniform float seed = 1.0;

// Cross-fade controls shared with the fence shader: rot sits toward the house (0.0)
// and transitions into normal grass along a rotated, crooked line toward the south fence (1.0).
uniform vec2 rot_center_xz = vec2(3.0, 3.0);
uniform vec2 rot_inward_xz = vec2(0.0, 1.0);
uniform vec2 rot_perp_xz = vec2(-1.0, 0.0);
uniform float rot_span = 8.0;
uniform float rot_full_fraction = 0.65;
uniform float rot_end_fraction = 0.90;
uniform float rot_wiggle_scale = 3.0;
uniform float rot_wiggle_amount = 0.16;
uniform float rot_detail_strength = 0.26;
uniform float rot_blight_strength = 0.55;

varying vec2 world_xz;

// Fixed rotations so hex patch grids never line up with N/S/E/W walls or with each other.
const mat2 GLOBAL_ROT = mat2(vec2(0.9455186, 0.3255682), vec2(-0.3255682, 0.9455186));
const mat2 GRASS_ROT = mat2(vec2(0.7986355, -0.6018150), vec2(0.6018150, 0.7986355));

// Maps between an equilateral triangle lattice (edge length 1) and a unit square grid.
const mat2 GRID_TO_SKEW = mat2(vec2(1.0, 0.0), vec2(-0.57735027, 1.15470054));
const mat2 SKEW_TO_GRID = mat2(vec2(1.0, 0.0), vec2(0.5, 0.86602540));

vec4 hash42(vec2 p) {
	vec4 p4 = fract(vec4(p.xyxy) * vec4(0.1031, 0.1030, 0.0973, 0.1099));
	p4 += dot(p4, p4.wzxy + 33.33);
	return fract((p4.xxyz + p4.yzzw) * p4.zywx);
}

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

// Irregular crooked dividing-line offset (shared identically with fence_wall.gdshader).
float decay_line_warp(vec2 xz) {
	float across = dot(xz - rot_center_xz, rot_perp_xz);
	float curve_a = sin(across * (TAU / max(rot_wiggle_scale * 2.2, 0.5)) + seed * 2.1 + 0.7);
	float curve_b = sin(across * (TAU / max(rot_wiggle_scale * 1.15, 0.5)) + seed * 5.3 + 2.4);
	float meander = curve_a * 0.62 + curve_b * 0.38;

	vec2 wp = xz / max(rot_wiggle_scale, 0.2) + vec2(seed * 9.3 + 4.1, seed * 6.1 + 11.7);
	float lobe_broad = value_noise(wp) * 2.0 - 1.0;
	float lobe_med = value_noise(wp * 2.35 + vec2(19.3, 7.1)) * 2.0 - 1.0;
	float lobes = lobe_broad * 0.62 + lobe_med * 0.38;

	return (meander * 0.48 + lobes * 0.68) * rot_wiggle_amount;
}

vec3 sample_rot_tex(int id, vec2 uv, vec2 duvdx, vec2 duvdy) {
	if (id == 0) {
		return textureGrad(tex_0, uv, duvdx, duvdy).rgb;
	} else if (id == 1) {
		return textureGrad(tex_1, uv, duvdx, duvdy).rgb;
	} else if (id == 2) {
		return textureGrad(tex_2, uv, duvdx, duvdy).rgb;
	}
	return textureGrad(tex_3, uv, duvdx, duvdy).rgb;
}

vec3 sample_rot_patch(vec2 vertex_id, vec2 p, vec2 dpdx, vec2 dpdy) {
	vec2 key = vertex_id + vec2(seed * 17.13 + 12.7, seed * 31.71 + 47.3);
	vec4 h = hash42(key);
	float h5 = hash12(key + vec2(91.1, 23.7));

	int tex_id = clamp(int(floor(h.x * 4.0)), 0, 3);
	float angle = h.y * TAU;
	float flip_x = (h.z < 0.5) ? 1.0 : -1.0;

	// Keep radius + shift under 0.48 so sampled coordinates stay strictly inside [0.02, 0.98]
	// and never touch the hard border of a non-seamless photo.
	float uv_radius = (tex_id == 0) ? uv_radius_0 : uv_radius_rest;
	float max_shift = max(0.0, 0.48 - uv_radius);
	vec2 center_shift = (vec2(h.w, h5) - 0.5) * 2.0 * max_shift;

	vec2 local = p - (SKEW_TO_GRID * vertex_id);
	float ca = cos(angle);
	float sa = sin(angle);
	mat2 rot = mat2(vec2(ca, sa), vec2(-sa, ca));
	mat2 xform = rot * mat2(vec2(flip_x * uv_radius, 0.0), vec2(0.0, uv_radius));

	vec2 uv = vec2(0.5) + center_shift + xform * local;
	return sample_rot_tex(tex_id, uv, xform * dpdx, xform * dpdy);
}

vec3 sample_grass_patch(vec2 vertex_id, vec2 p, vec2 dpdx, vec2 dpdy) {
	vec2 key = vertex_id + vec2(seed * 23.41 + 61.3, seed * 13.87 + 29.9);
	vec4 h = hash42(key);
	float h5 = hash12(key + vec2(43.7, 81.3));

	float angle = h.y * TAU;
	float flip_x = (h.z < 0.5) ? 1.0 : -1.0;

	float uv_radius = clamp(grass_uv_radius, 0.1, 0.46);
	float max_shift = max(0.0, 0.48 - uv_radius);
	vec2 center_shift = (vec2(h.w, h5) - 0.5) * 2.0 * max_shift;

	vec2 local = p - (SKEW_TO_GRID * vertex_id);
	float ca = cos(angle);
	float sa = sin(angle);
	mat2 rot = mat2(vec2(ca, sa), vec2(-sa, ca));
	mat2 xform = rot * mat2(vec2(flip_x * uv_radius, 0.0), vec2(0.0, uv_radius));

	vec2 uv = vec2(0.5) + center_shift + xform * local;
	return textureGrad(grass_tex, uv, xform * dpdx, xform * dpdy).rgb;
}

// Estimates raised detail (leaves, twigs, moss, grass blades) vs dark recessed soil.
float patch_height(vec3 col) {
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	return clamp((lum - 0.03) * 2.8, 0.0, 1.0);
}

vec3 sample_rot_floor(vec2 p, vec2 dpdx, vec2 dpdy) {
	vec2 s = GRID_TO_SKEW * p;
	vec2 base = floor(s);
	vec2 f = fract(s);

	vec2 v1;
	vec2 v2 = base + vec2(1.0, 0.0);
	vec2 v3 = base + vec2(0.0, 1.0);
	float w1;
	float w2;
	float w3;

	if (f.x + f.y < 1.0) {
		v1 = base;
		w1 = 1.0 - f.x - f.y;
		w2 = f.x;
		w3 = f.y;
	} else {
		v1 = base + vec2(1.0, 1.0);
		w1 = f.x + f.y - 1.0;
		w2 = 1.0 - f.y;
		w3 = 1.0 - f.x;
	}

	vec3 c1 = sample_rot_patch(v1, p, dpdx, dpdy);
	vec3 c2 = sample_rot_patch(v2, p, dpdx, dpdy);
	vec3 c3 = sample_rot_patch(v3, p, dpdx, dpdy);

	// Detail-aware height blend: raised leaves and moss win cleanly over dark soil at seams.
	// Keeping depth <= 0.45 guarantees each patch fades to zero before its triangle border.
	float s1 = w1 * (1.0 + patch_height(c1) * height_contrast);
	float s2 = w2 * (1.0 + patch_height(c2) * height_contrast);
	float s3 = w3 * (1.0 + patch_height(c3) * height_contrast);
	float depth = clamp(blend_depth, 0.02, 0.45);
	float cutoff = max(s1, max(s2, s3)) - depth;

	float b1 = max(s1 - cutoff, 0.0);
	float b2 = max(s2 - cutoff, 0.0);
	float b3 = max(s3 - cutoff, 0.0);
	return (c1 * b1 + c2 * b2 + c3 * b3) / max(b1 + b2 + b3, 0.0001);
}

vec3 sample_grass_floor(vec2 p, vec2 dpdx, vec2 dpdy) {
	vec2 s = GRID_TO_SKEW * p;
	vec2 base = floor(s);
	vec2 f = fract(s);

	vec2 v1;
	vec2 v2 = base + vec2(1.0, 0.0);
	vec2 v3 = base + vec2(0.0, 1.0);
	float w1;
	float w2;
	float w3;

	if (f.x + f.y < 1.0) {
		v1 = base;
		w1 = 1.0 - f.x - f.y;
		w2 = f.x;
		w3 = f.y;
	} else {
		v1 = base + vec2(1.0, 1.0);
		w1 = f.x + f.y - 1.0;
		w2 = 1.0 - f.y;
		w3 = 1.0 - f.x;
	}

	vec3 c1 = sample_grass_patch(v1, p, dpdx, dpdy);
	vec3 c2 = sample_grass_patch(v2, p, dpdx, dpdy);
	vec3 c3 = sample_grass_patch(v3, p, dpdx, dpdy);

	float s1 = w1 * (1.0 + patch_height(c1) * height_contrast * 0.5);
	float s2 = w2 * (1.0 + patch_height(c2) * height_contrast * 0.5);
	float s3 = w3 * (1.0 + patch_height(c3) * height_contrast * 0.5);
	float depth = clamp(blend_depth * 1.15, 0.02, 0.45);
	float cutoff = max(s1, max(s2, s3)) - depth;

	float b1 = max(s1 - cutoff, 0.0);
	float b2 = max(s2 - cutoff, 0.0);
	float b3 = max(s3 - cutoff, 0.0);
	return (c1 * b1 + c2 * b2 + c3 * b3) / max(b1 + b2 + b3, 0.0001);
}

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	// Precompute continuous derivatives before branching so mipmaps stay clean everywhere.
	vec2 p_rot = (GLOBAL_ROT * world_xz) / max(patch_size, 0.05);
	vec2 dpdx_rot = dFdx(p_rot);
	vec2 dpdy_rot = dFdy(p_rot);

	vec2 p_grass = (GRASS_ROT * world_xz) / max(grass_patch_size, 0.05);
	vec2 dpdx_grass = dFdx(p_grass);
	vec2 dpdy_grass = dFdy(p_grass);

	// Rotated progress across the grid (0.0 at house edge, 1.0 at south fence), warped into an organic curve.
	float progress = 0.5 + dot(world_xz - rot_center_xz, rot_inward_xz) / max(rot_span, 0.001);
	float warped_progress = progress + decay_line_warp(world_xz);

	float base_rot = 1.0 - smoothstep(rot_full_fraction, rot_end_fraction, warped_progress);

	vec3 col;
	float rot_weight = base_rot;

	if (base_rot >= 0.999) {
		col = sample_rot_floor(p_rot, dpdx_rot, dpdy_rot) * brightness;
		rot_weight = 1.0;
	} else if (base_rot <= 0.001) {
		col = sample_grass_floor(p_grass, dpdx_grass, dpdy_grass) * grass_brightness;
		rot_weight = 0.0;
	} else {
		vec3 rot_raw = sample_rot_floor(p_rot, dpdx_rot, dpdy_rot);
		vec3 grass_raw = sample_grass_floor(p_grass, dpdx_grass, dpdy_grass);

		vec3 rot_col = rot_raw * brightness;
		vec3 grass_col = grass_raw * grass_brightness;

		// Fine patchy detail breaks up the fade gently without sharpening the middle into a hard cliff.
		float fine_noise = value_noise(world_xz * 2.6 + vec2(seed * 13.7, seed * 4.9));
		float detail_bias = (fine_noise - 0.5) * 0.85 + (patch_height(rot_raw) - patch_height(grass_raw)) * 0.40;
		float edge_envelope = 4.0 * base_rot * (1.0 - base_rot);
		rot_weight = clamp(base_rot + detail_bias * rot_detail_strength * edge_envelope, 0.0, 1.0);

		// Grass wilts and browns gently along the creeping rot edge before rot covers it.
		float blight = smoothstep(0.05, 0.78, base_rot) * rot_blight_strength;
		float grass_lum = dot(grass_col, vec3(0.299, 0.587, 0.114));
		vec3 dead_grass = vec3(grass_lum * 0.92, grass_lum * 0.80, grass_lum * 0.48) * 0.74;
		vec3 blighted_grass = mix(grass_col, dead_grass, blight);

		col = mix(blighted_grass, rot_col, rot_weight);
	}

	// Large-scale shading across multiple cells to tie grass and rot together and hide repeats.
	vec2 mp = world_xz / max(macro_scale, 0.1) + vec2(seed * 3.7, seed * 5.3);
	float macro = 0.65 * value_noise(mp) + 0.35 * value_noise(mp * 2.13 + vec2(7.4, 13.1));
	float shade = mix(1.0 - macro_strength, 1.0 + macro_strength, macro);
	vec3 tint = mix(vec3(0.95, 0.98, 1.0), vec3(1.03, 1.0, 0.95), macro);
	col *= shade * tint;

	// Fade smoothly into the black background over the same distances as panels and mushrooms.
	float dist = length(VERTEX);
	float fade = 1.0 - smoothstep(fade_start, fade_end, dist);

	ALBEDO = col * fade;
	float base_roughness = mix(0.95, 0.88, rot_weight);
	float base_specular = mix(0.12, 0.22, rot_weight);
	ROUGHNESS = mix(1.0, base_roughness, fade);
	SPECULAR = base_specular * fade;
}
