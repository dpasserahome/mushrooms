shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_lambert_wrap;

// Draped powdery spore veil emerging from the open house door, spreading organically
// across the porch deck, and cascading down the front stairs into the ground mist.
// Mesh vertices are in SporeOrigin local space (+X along open edge, +Y up, +Z into yard).
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;

uniform vec3 color_core : source_color = vec3(0.42, 0.11, 0.075);
uniform vec3 color_edge : source_color = vec3(0.72, 0.26, 0.14);
uniform float opacity = 0.34;
uniform float soft_depth = 0.035;
uniform float layer_fraction = 0.0;
uniform float drift_speed = 0.14;
uniform float fade_start = 2.0;
uniform float fade_end = 8.0;
uniform float seed = 1.0;
uniform vec3 glow_color : source_color = vec3(0.78, 0.16, 0.17);
uniform float glow_strength = 0.45;

// Geometry bounds in SporeOrigin local space.
uniform float door_center_x = -1.08;
uniform float door_half_width = 0.30;
uniform float door_inner_z = -1.48;
uniform float door_wall_z = -1.14;
uniform float deck_front_z = 0.15;
uniform float deck_spread_half_width = 1.38;
uniform float stair_min_x = -1.62;
uniform float stair_max_x = -0.35;
uniform float stair_end_z = 1.30;
// 0.0 for the doorway/deck mesh, 1.0 for the sloped stair cascade mesh.
uniform float is_stair_mesh = 0.0;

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
	vec2 p = vec2(local_pos.x, local_pos.z);
	float t = TIME;

	// Softly blend where the draped veil touches stair risers, railings, or the doorframe.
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

	float mask = 1.0;

	if (is_stair_mesh < 0.5) {
		// Doorway & porch deck zone: narrow strictly inside the doorway behind the front wall,
		// then fan out into irregular, asymmetric organic lobes across the porch deck.
		float back_fade = smoothstep(door_inner_z - 0.02, door_inner_z + 0.16, p.y);

		// How far out onto the porch deck we have stepped past the doorway threshold.
		float out_of_door = smoothstep(door_wall_z - 0.04, door_wall_z + 0.58, p.y);
		float side_sign = step(door_center_x, p.x);

		// Asymmetric multi-scale lobes so the deck pool never looks geometric or straight-edged.
		float lobe_broad = fbm(vec2(p.y * 1.15 + seed * 2.9 + side_sign * 4.7, t * 0.014 + layer_fraction * 1.3));
		float lobe_fine = value_noise(vec2(p.y * 3.1 - t * 0.035 + side_sign * 7.1, p.x * 1.7 + seed * 5.3));
		float side_bias = mix(0.86, 1.06, side_sign);
		float deck_half = deck_spread_half_width * side_bias * (0.76 + 0.42 * lobe_broad + 0.18 * (lobe_fine - 0.5));
		// Gently taper the outermost deck spread as it approaches the front porch railing so it curls naturally.
		float rail_pinch = 1.0 - 0.14 * smoothstep(deck_front_z - 0.45, deck_front_z + 0.02, p.y);
		deck_half *= rail_pinch;
		// Upper layers stay slightly narrower than the floor-hugging bottom veil.
		deck_half *= mix(1.06, 0.80, layer_fraction);

		float allowed_half = mix(door_half_width + 0.03, deck_half, out_of_door);
		float dist_from_door_x = abs(p.x - door_center_x);
		float feather = mix(0.07, 0.52, out_of_door);
		float side_mask = 1.0 - smoothstep(allowed_half - feather, allowed_half + 0.08, dist_from_door_x);

		// Inside the stair opening, keep full strength up to deck_front_z and crossfade smoothly to the stair mesh.
		// Outside the stair opening, feather organically behind the front porch railing so nothing floats in air.
		float in_stairs = smoothstep(stair_min_x + 0.01, stair_min_x + 0.12, p.x)
			* (1.0 - smoothstep(stair_max_x - 0.12, stair_max_x - 0.01, p.x));
		float front_wave = (lobe_fine - 0.5) * 0.14 + (lobe_broad - 0.5) * 0.14;
		float railing_front_fade = 1.0 - smoothstep(deck_front_z - 0.24 + front_wave, deck_front_z - 0.05 + front_wave, p.y);
		float stair_handoff = 1.0 - smoothstep(deck_front_z - 0.02, deck_front_z + 0.08, p.y);
		float front_mask = mix(railing_front_fade, stair_handoff, in_stairs);

		// Keep mist strictly clear of the solid front wall outside the doorway opening.
		float wall_clear = smoothstep(door_wall_z - 0.02, door_wall_z + 0.10, p.y);
		float in_door = 1.0 - smoothstep(door_half_width - 0.03, door_half_width + 0.05, dist_from_door_x);
		float wall_mask = max(wall_clear, in_door);

		mask = back_fade * side_mask * front_mask * wall_mask * 0.76;
	} else {
		// Sloped stair cascade: seamless handoff at the top step, organic meandering plumes
		// down the stairs (not a uniform carpet), and smooth blend into the ground mist below.
		float top_handoff = smoothstep(deck_front_z - 0.04, deck_front_z + 0.06, p.y);
		float stair_prog = clamp((p.y - deck_front_z) / max(stair_end_z - deck_front_z, 0.2), 0.0, 1.0);
		float bottom_fade = 1.0 - smoothstep(0.68, 1.0, stair_prog);

		// Organic wavy edges inside the stair rails so stair wood peeks through irregularly.
		float stair_center = 0.5 * (stair_min_x + stair_max_x);
		float stair_half = 0.5 * (stair_max_x - stair_min_x);
		float edge_l = fbm(vec2(p.y * 2.1 - t * 0.04 + seed * 3.7, layer_fraction * 2.3));
		float edge_r = fbm(vec2(p.y * 2.1 - t * 0.04 + seed * 8.1 + 5.4, layer_fraction * 2.9));
		float min_edge = stair_min_x + 0.02 + edge_l * 0.16 * mix(0.4, 1.0, layer_fraction);
		float max_edge = stair_max_x - 0.02 - edge_r * 0.18 * mix(0.4, 1.0, layer_fraction);
		float rail_fade = smoothstep(min_edge - 0.06, min_edge + 0.16, p.x)
			* (1.0 - smoothstep(max_edge - 0.16, max_edge + 0.06, p.x));

		// Shift core slightly toward the open left side of the doorway near the top, widening as it spills down.
		float plume_center = mix(door_center_x, stair_center, smoothstep(0.0, 0.75, stair_prog))
			+ sin(p.y * 2.4 - t * 0.12 + layer_fraction * 2.0) * 0.11;
		float plume_dist = abs(p.x - plume_center) / max(stair_half, 0.1);
		float plume_bias = mix(1.0, 0.58, smoothstep(0.25, 1.05, plume_dist));

		mask = top_handoff * bottom_fade * rail_fade * plume_bias;
	}

	if (mask < 0.005) {
		discard;
	}

	// Slow outward/downward spore flow matching the ground-level spore blanket.
	vec2 flow = vec2(sin(p.y * 1.15 + t * 0.075 + layer_fraction * 2.4) * 0.16, -t * drift_speed);
	vec2 base_uv = p * 1.35 + flow + vec2(seed * 11.3 + layer_fraction * 4.3, layer_fraction * 2.7);
	vec2 warp = vec2(
		fbm(base_uv * 0.95 + vec2(4.1, 1.7)),
		fbm(base_uv * 0.95 + vec2(17.3, 9.4))
	) - 0.5;

	float cloud = fbm(base_uv + warp * 1.25);
	float grain_coarse = value_noise(p * 7.5 + flow * 1.15 + vec2(layer_fraction * 19.3, seed * 5.1));
	float grain_fine = value_noise(p * 21.0 + flow * 1.35 + vec2(seed * 23.7, layer_fraction * 31.1));
	float powder = mix(0.36, 1.48, 0.52 * grain_coarse + 0.48 * grain_fine);

	float breathe = 0.92 + 0.08 * sin(t * 0.24 + p.x * 0.65 - p.y * 0.45 + layer_fraction * 1.9);
	float threshold = mix(0.24, 0.46, layer_fraction);
	float density = smoothstep(threshold, 0.72, cloud) * powder * breathe;
	float height_weight = mix(1.0, 0.56, layer_fraction);

	// Match the scene's 2 m - 8 m distance fade.
	float dist = length(VERTEX);
	float dist_fade = 1.0 - smoothstep(fade_start, fade_end, dist);

	float alpha = clamp(density * mask * soft * height_weight * opacity * dist_fade, 0.0, 0.86);
	if (alpha < 0.004) {
		discard;
	}

	float edge_mix = clamp((1.0 - density) * 0.45 + layer_fraction * 0.35 + (grain_fine - 0.5) * 0.35, 0.0, 1.0);
	vec3 col = mix(color_core, color_edge, edge_mix);
	ALBEDO = col;
	BACKLIGHT = col * 0.35;
	float glow_pulse = 0.88 + 0.12 * sin(t * 0.21 + p.x * 0.65 - p.y * 0.45 + layer_fraction * 1.7);
	float glow_mask = mix(0.58, 1.18, clamp(density, 0.0, 1.0)) * glow_pulse * dist_fade;
	EMISSION = glow_color * glow_strength * glow_mask;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = alpha;
}
