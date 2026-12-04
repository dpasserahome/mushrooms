shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_lambert_wrap;

// Powdery ground-hugging spore blanket layered between the floor and ~0.1 m.
// Local space has the open edge along z = 0, inward growing along +z, and x spanning the grid width.
uniform vec3 color_core : source_color = vec3(0.56, 0.19, 0.11);
uniform vec3 color_edge : source_color = vec3(0.80, 0.35, 0.19);
uniform float opacity = 0.42;
uniform float reach = 4.32;
uniform float z_offset = 0.0;
uniform float half_width = 4.0;
uniform float layer_fraction = 0.0;
uniform float drift_speed = 0.22;
uniform float fade_start = 2.0;
uniform float fade_end = 8.0;
uniform float seed = 1.0;
uniform vec3 glow_color : source_color = vec3(0.78, 0.16, 0.17);
uniform float glow_strength = 0.42;

varying vec3 local_pos;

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

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.55;
	mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	for (int i = 0; i < 3; i++) {
		v += amp * value_noise(p);
		p = rot * p * 2.07 + vec2(13.7, 9.2);
		amp *= 0.48;
	}
	return v;
}

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec2 p = vec2(local_pos.x, local_pos.z + z_offset);
	float t = TIME;

	// Wavy, irregular leading edge creeping very slowly inward.
	float wave_a = fbm(vec2(p.x * 0.42 + seed * 3.1, t * 0.011 + layer_fraction * 1.4));
	float wave_b = value_noise(vec2(p.x * 1.15 + seed * 7.3, p.y * 0.35 - t * 0.014));
	float local_reach = reach * (0.68 + 0.62 * wave_a + 0.22 * (wave_b - 0.5));

	// Stay thick right near the open edge (y = 0) and taper smoothly down to zero around halfway across.
	float inward_t = clamp((p.y - 0.25) / max(local_reach - 0.25, 0.2), 0.0, 1.0);
	float inward_fade = pow(1.0 - smoothstep(0.0, 1.0, inward_t), 1.3);

	// Softly feather with an irregular edge past the open outer side and along the side fences.
	float open_wave = (wave_a - 0.5) * 0.22;
	float open_edge_fade = smoothstep(-0.38 + open_wave, -0.02 + open_wave, p.y);
	float side_fade = 1.0 - smoothstep(half_width - 0.25, half_width + 0.08, abs(p.x));

	// Slow, hypnotic inward drift with heavy sideways undulation.
	vec2 flow = vec2(sin(p.y * 0.55 + t * 0.055 + layer_fraction * 2.4) * 0.24, -t * drift_speed);
	vec2 base_uv = p * 0.92 + flow + vec2(seed * 11.3 + layer_fraction * 4.3, layer_fraction * 2.7);
	vec2 warp = vec2(
		fbm(base_uv * 0.95 + vec2(4.1, 1.7)),
		fbm(base_uv * 0.95 + vec2(17.3, 9.4))
	) - 0.5;

	float cloud = fbm(base_uv + warp * 1.25);
	// Strong powdery grain so the layer reads as dusty spores rather than a smooth sheet.
	float grain_coarse = value_noise(p * 6.5 + flow * 1.15 + vec2(layer_fraction * 19.3, seed * 5.1));
	float grain_fine = value_noise(p * 19.0 + flow * 1.35 + vec2(seed * 23.7, layer_fraction * 31.1));
	float powder = mix(0.32, 1.48, 0.52 * grain_coarse + 0.48 * grain_fine);

	// Break the blanket into clumpy, dusty patches with a slow, faint breathing swell.
	float breathe = 0.92 + 0.08 * sin(t * 0.24 + p.x * 0.45 + layer_fraction * 1.9);
	float threshold = mix(0.28, 0.50, layer_fraction);
	float density = smoothstep(threshold, 0.74, cloud) * powder * breathe;
	float height_weight = mix(1.0, 0.52, layer_fraction);

	// Match the scene's 2 m - 8 m distance fade.
	float dist = length(VERTEX);
	float dist_fade = 1.0 - smoothstep(fade_start, fade_end, dist);

	float alpha = clamp(density * inward_fade * open_edge_fade * side_fade * height_weight * opacity * dist_fade, 0.0, 0.88);

	// Deep earthy rust in thicker patches, dusty terracotta along thinner upper wisps.
	float edge_mix = clamp((1.0 - density) * 0.45 + layer_fraction * 0.35 + (grain_fine - 0.5) * 0.35, 0.0, 1.0);
	vec3 col = mix(color_core, color_edge, edge_mix);
	ALBEDO = col;
	BACKLIGHT = col * 0.35;
	float glow_pulse = 0.88 + 0.12 * sin(t * 0.21 + p.x * 0.55 - p.y * 0.35 + layer_fraction * 1.7);
	float glow_mask = mix(0.55, 1.15, clamp(density, 0.0, 1.0)) * glow_pulse * dist_fade;
	EMISSION = glow_color * glow_strength * glow_mask;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = alpha;
}
