shader_type spatial;
render_mode cull_back;

// Four square floor photos. Edges do not need to be seamless because every patch
// stays inside the photo and blends smoothly into its neighbours.
uniform sampler2D tex_0 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D tex_1 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D tex_2 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D tex_3 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

uniform float patch_size = 0.7;
uniform float uv_radius_0 = 0.44;
uniform float uv_radius_rest = 0.35;
uniform float height_contrast = 0.9;
uniform float blend_depth = 0.24;
uniform float macro_scale = 3.5;
uniform float macro_strength = 0.14;
uniform float brightness = 1.2;
uniform float fade_start = 2.0;
uniform float fade_end = 8.0;
uniform float seed = 1.0;

varying vec2 world_xz;

// Fixed rotation (about 19 degrees) so the hex patch grid never lines up with N/S/E/W walls.
const mat2 GLOBAL_ROT = mat2(vec2(0.9455186, 0.3255682), vec2(-0.3255682, 0.9455186));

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

vec3 sample_tex(int id, vec2 uv, vec2 duvdx, vec2 duvdy) {
	if (id == 0) {
		return textureGrad(tex_0, uv, duvdx, duvdy).rgb;
	} else if (id == 1) {
		return textureGrad(tex_1, uv, duvdx, duvdy).rgb;
	} else if (id == 2) {
		return textureGrad(tex_2, uv, duvdx, duvdy).rgb;
	}
	return textureGrad(tex_3, uv, duvdx, duvdy).rgb;
}

vec3 sample_patch(vec2 vertex_id, vec2 p, vec2 dpdx, vec2 dpdy) {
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
	return sample_tex(tex_id, uv, xform * dpdx, xform * dpdy);
}

// Estimates raised detail (leaves, twigs, moss) vs recessed dark soil for crisp seam blending.
float patch_height(vec3 col) {
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	return clamp((lum - 0.03) * 2.8, 0.0, 1.0);
}

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 p = (GLOBAL_ROT * world_xz) / max(patch_size, 0.05);
	// Continuous derivatives avoid blurry mipmap seams along triangle borders.
	vec2 dpdx = dFdx(p);
	vec2 dpdy = dFdy(p);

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

	vec3 c1 = sample_patch(v1, p, dpdx, dpdy);
	vec3 c2 = sample_patch(v2, p, dpdx, dpdy);
	vec3 c3 = sample_patch(v3, p, dpdx, dpdy);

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
	vec3 col = (c1 * b1 + c2 * b2 + c3 * b3) / max(b1 + b2 + b3, 0.0001);

	// Large-scale shading across multiple cells to hide any leftover repeating rhythm.
	vec2 mp = world_xz / max(macro_scale, 0.1) + vec2(seed * 3.7, seed * 5.3);
	float macro = 0.65 * value_noise(mp) + 0.35 * value_noise(mp * 2.13 + vec2(7.4, 13.1));
	float shade = mix(1.0 - macro_strength, 1.0 + macro_strength, macro);
	vec3 tint = mix(vec3(0.95, 0.98, 1.0), vec3(1.03, 1.0, 0.95), macro);
	col *= shade * tint * brightness;

	// Fade smoothly into the black background over the same distances as panels and mushrooms.
	float dist = length(VERTEX);
	float fade = 1.0 - smoothstep(fade_start, fade_end, dist);

	ALBEDO = col * fade;
	ROUGHNESS = mix(1.0, 0.92, fade);
	SPECULAR = 0.2 * fade;
}
