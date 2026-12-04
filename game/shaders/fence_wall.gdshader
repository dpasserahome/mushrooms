shader_type spatial;
render_mode cull_disabled;

// Primary fence model textures (copied from the imported GLB material at load time).
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D metallic_roughness_tex : filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;

// Rotted fence model textures, used as individual planks are consumed by rot.
uniform sampler2D rot_albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D rot_mr_tex : filter_linear_mipmap_anisotropic;
uniform sampler2D rot_normal_tex : hint_normal, filter_linear_mipmap_anisotropic;

uniform float roughness_factor = 1.0;
uniform float metallic_factor = 1.0;
uniform float normal_scale = 1.0;
uniform float rot_roughness_factor = 1.0;
uniform float rot_metallic_factor = 1.0;
uniform float rot_normal_scale = 1.0;

uniform vec3 bounds_min = vec3(-0.95, -0.65, -0.04);
uniform vec3 bounds_size = vec3(1.90, 1.30, 0.08);
uniform float plank_count = 12.0;

// World-space weathering settings.
uniform float macro_scale = 2.9;
uniform float shade_strength = 0.26;
uniform float patina_strength = 0.28;
uniform float moss_strength = 0.30;
uniform float streak_strength = 0.12;
uniform float ground_damp_height = 0.36;
uniform float ground_damp_strength = 0.32;
uniform float clean_brightness = 0.80;
uniform float rot_brightness = 1.24;

// Natural outdoor weathering on clean planks (variation per board, sun-silvering, ground dirt).
uniform float clean_plank_tone_var = 0.16;
uniform float clean_weather_strength = 0.36;
uniform float clean_dirt_strength = 0.42;

// 1.0 for fence_01_clean.glb (clean + transition sections), 0.0 for fence_01.glb (deeply rotted near house).
uniform float is_clean_model = 0.0;

// Shared rotated, crooked dividing line matching floor.gdshader (0.0 = house edge, 1.0 = south fence).
uniform vec2 rot_center_xz = vec2(3.0, 3.0);
uniform vec2 rot_inward_xz = vec2(0.0, 1.0);
uniform vec2 rot_perp_xz = vec2(-1.0, 0.0);
uniform float rot_span = 8.0;
uniform float rot_tex_full_fraction = 0.65;
uniform float rot_tex_end_fraction = 0.90;
uniform float rot_wiggle_scale = 3.0;
uniform float rot_wiggle_amount = 0.16;
uniform float rot_line_seed = 1.0;

uniform float plank_rot_jump = 0.13;
uniform float tendril_strength = 0.82;
uniform float rot_age_strength = 0.72;
uniform float rot_stain_strength = 0.55;
uniform float rot_spore_strength = 0.45;
uniform vec3 spore_color : source_color = vec3(0.42, 0.11, 0.075);

// Distance fade matching panels, mushrooms and floor.
uniform float fade_start = 2.0;
uniform float fade_end = 8.0;
uniform float seed = 1.0;

varying vec3 world_pos;
varying vec2 local_uv_norm;
varying vec2 section_origin_xz;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float value_noise_2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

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
	return smoothstep(0.22, 0.78, 0.65 * a + 0.35 * b);
}

// Fine, crisp, branching mycelium tendrils & dark root-like rhizomorphs that snake across planks.
// Returns vec2(dark_root_tendril, fine_mycelium_web) so both dark veins and pale cobweb threads can render sharply.
vec2 branching_tendrils(vec3 p) {
	// Organic domain warp so filaments bend and fork naturally rather than forming geometric rings.
	vec3 warp = vec3(
		value_noise_3d(p * 1.8 + vec3(4.2, 9.7, 13.1)) - 0.5,
		value_noise_3d(p * 1.8 + vec3(17.4, 2.3, 6.8)) - 0.5,
		value_noise_3d(p * 1.8 + vec3(8.9, 15.1, 1.7)) - 0.5
	) * 0.55;
	vec3 fine_warp = vec3(
		value_noise_3d(p * 7.5 + vec3(1.3, 6.4, 19.2)) - 0.5,
		value_noise_3d(p * 7.5 + vec3(12.1, 3.8, 8.5)) - 0.5,
		value_noise_3d(p * 7.5 + vec3(23.7, 14.2, 2.9)) - 0.5
	) * 0.14;
	vec3 q = p + warp + fine_warp;

	// Primary thin creeping dark rhizomorph / root-like filament (~4-10 mm wide, crisp and gnarled).
	float r1 = 1.0 - abs(value_noise_3d(q * 4.4) * 2.0 - 1.0);
	float root_strand = pow(clamp(r1, 0.0, 1.0), 26.0);

	// Secondary finer forked branches radiating off the main strand (~2-5 mm wide).
	float r2 = 1.0 - abs(value_noise_3d(q * 9.8 + vec3(21.3, 11.7, 5.9)) * 2.0 - 1.0);
	float branch_strand = pow(clamp(r2, 0.0, 1.0), 18.0) * smoothstep(0.56, 0.92, r1);

	// Hairline cobwebby mycelium threads & tiny gritty fungal flecks clustered near strands.
	float r3 = 1.0 - abs(value_noise_3d(q * 20.0 + vec3(7.1, 29.4, 15.3)) * 2.0 - 1.0);
	float web_strand = pow(clamp(r3, 0.0, 1.0), 12.0) * smoothstep(0.64, 0.95, max(r1, r2));

	float dark_vein = clamp(root_strand * 1.45 + branch_strand * 1.15, 0.0, 1.0);
	float pale_web = clamp(web_strand * 1.35 + branch_strand * 0.55, 0.0, 1.0);
	return vec2(dark_vein, pale_web);
}

// Matches floor.gdshader's crooked dividing-line offset so fence and floor meet seamlessly.
float decay_line_warp(vec2 xz) {
	float across = dot(xz - rot_center_xz, rot_perp_xz);
	float curve_a = sin(across * (TAU / max(rot_wiggle_scale * 2.2, 0.5)) + rot_line_seed * 2.1 + 0.7);
	float curve_b = sin(across * (TAU / max(rot_wiggle_scale * 1.15, 0.5)) + rot_line_seed * 5.3 + 2.4);
	float meander = curve_a * 0.62 + curve_b * 0.38;

	vec2 wp = xz / max(rot_wiggle_scale, 0.2) + vec2(rot_line_seed * 9.3 + 4.1, rot_line_seed * 6.1 + 11.7);
	float lobe_broad = value_noise_2d(wp) * 2.0 - 1.0;
	float lobe_med = value_noise_2d(wp * 2.35 + vec2(19.3, 7.1)) * 2.0 - 1.0;
	float lobes = lobe_broad * 0.62 + lobe_med * 0.38;

	return (meander * 0.48 + lobes * 0.68) * rot_wiggle_amount;
}

// Maps normalized fence section coordinates onto the matching plank, rail, or post of fence_01.
vec2 map_rot_atlas_uv(vec2 norm_xy) {
	float u_n = clamp(norm_xy.x, 0.0, 1.0);
	float y_n = clamp(norm_xy.y, 0.0, 1.0);
	if (u_n < 0.046 || u_n > 0.954) {
		float post_u = (u_n < 0.046) ? (u_n / 0.046) : ((u_n - 0.954) / 0.046);
		return vec2(mix(0.695, 0.736, post_u), mix(0.93, 0.43, y_n));
	}
	if (y_n < 0.085 || y_n > 0.892) {
		float rail_v = (y_n < 0.085) ? (y_n / 0.085) : ((y_n - 0.892) / 0.108);
		return vec2(mix(0.03, 0.65, u_n), mix(0.535, 0.485, rail_v));
	}
	float plank_u = 1.0 - (u_n - 0.046) / 0.908;
	float plank_v = (y_n - 0.085) / 0.807;
	return vec2(mix(0.025, 0.650, plank_u), mix(0.945, 0.585, plank_v));
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	section_origin_xz = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xz;
	vec3 safe_size = max(bounds_size, vec3(0.001));
	local_uv_norm = (VERTEX.xy - bounds_min.xy) / safe_size.xy;
}

void fragment() {
	vec3 col = texture(albedo_tex, UV).rgb;
	vec4 mr = texture(metallic_roughness_tex, UV);
	vec3 nmap = texture(normal_tex, UV).rgb;
	float eff_rough_factor = roughness_factor;
	float eff_metal_factor = metallic_factor;
	float eff_normal_scale = normal_scale;
	vec3 seed_off = vec3(seed * 4.3, seed * 2.1, seed * 6.7);

	// Identify individual vertical planks (0..11) and distance to vertical plank seams.
	// Keep y_n strictly below the top rail's underside lip (0.885) so rail shading stays clean.
	float u_n = clamp(local_uv_norm.x, 0.0, 1.0);
	float y_n = clamp(local_uv_norm.y, 0.0, 1.0);
	bool is_plank_zone = (u_n >= 0.042 && u_n <= 0.958 && y_n >= 0.084 && y_n <= 0.885);
	float plank_coord = clamp((u_n - 0.042) / 0.916, 0.0, 0.9999) * max(plank_count, 1.0);
	float plank_id = is_plank_zone ? floor(plank_coord) : (u_n < 0.042 ? -1.0 : (u_n > 0.958 ? plank_count : -2.0));
	float plank_edge_dist = is_plank_zone ? min(fract(plank_coord), 1.0 - fract(plank_coord)) : 0.5;
	// High right along the dark vertical seams between boards (where water & rot collect).
	float seam_prox = is_plank_zone ? (1.0 - smoothstep(0.0, 0.20, plank_edge_dist)) : 0.0;

	// Stable random numbers per individual plank across the entire yard.
	vec2 sec_key = floor(section_origin_xz * 2.0 + 0.5);
	vec2 plank_key = vec2(plank_id * 7.13 + sec_key.x * 19.7, sec_key.y * 23.3 + seed * 5.9);
	float plank_h1 = hash12(plank_key);
	float plank_h2 = hash12(plank_key + vec2(31.7, 14.3));
	float plank_h3 = hash12(plank_key + vec2(67.1, 41.9));

	// Clean wooden planks always have red >= green; darken any green background sliver in plank seams.
	if (is_clean_model > 0.5) {
		float green_bleed = col.g - col.r;
		if (green_bleed > 0.0) {
			float seam_mask = smoothstep(0.0, 0.035, green_bleed);
			col = mix(col, vec3(0.030, 0.024, 0.018), seam_mask);
		}
	}

	float inv_scale = 1.0 / max(macro_scale, 0.2);
	float height_frac = clamp(world_pos.y / 1.25, 0.0, 1.0);

	// Natural lived-in weathering & dirt on the clean fence (even at the unaffected south end).
	if (is_clean_model > 0.5) {
		// 1. Per-plank lumber tone variation (some boards slightly silvered, warmer, or darker).
		float board_bright = mix(1.0 - clean_plank_tone_var, 1.0 + clean_plank_tone_var * 0.75, plank_h1);
		vec3 board_tint = mix(vec3(0.92, 0.95, 1.02), vec3(1.07, 0.98, 0.88), plank_h2);
		float board_silver = smoothstep(0.55, 0.98, plank_h3) * clean_weather_strength * 0.65;
		float lum_clean = dot(col, vec3(0.299, 0.587, 0.114));
		col = mix(col * board_tint, vec3(lum_clean) * vec3(0.95, 0.94, 0.90), board_silver) * board_bright;

		// 2. Subtle sun-bleaching toward the top of the fence + rainwater drip shadow under the top rail.
		float sun_bleach = smoothstep(0.45, 0.98, height_frac) * clean_weather_strength * 0.45;
		float lum_b = dot(col, vec3(0.299, 0.587, 0.114));
		col = mix(col, vec3(lum_b) * vec3(0.97, 0.96, 0.92), sun_bleach);
		float drip_noise = value_noise_3d(world_pos * vec3(4.5, 0.7, 4.5) + seed_off + vec3(6.2, 11.4, 2.8));
		float rail_drip = is_plank_zone
			? (smoothstep(0.74, 0.90, y_n) * mix(0.4, 1.0, drip_noise) * clean_weather_strength * 0.55)
			: 0.0;
		col *= (1.0 - rail_drip);

		// 3. Natural backyard soil splash & dark dirt along the lower boards meeting the grass.
		float dirt_wave = fbm3(world_pos * vec3(1.4, 2.2, 1.4) + seed_off + vec3(18.2, 4.1, 9.5));
		float dirt_h = (0.16 + plank_h2 * 0.14 + dirt_wave * 0.14);
		float dirt_band = (1.0 - smoothstep(0.0, dirt_h, world_pos.y)) * smoothstep(0.25, 0.78, dirt_wave + 0.25);
		float seam_dirt = seam_prox * (1.0 - smoothstep(0.0, 0.55, world_pos.y)) * 0.45;
		float dirt_mask = clamp((dirt_band + seam_dirt) * clean_dirt_strength, 0.0, 0.72);
		vec3 soil_col = vec3(0.11, 0.088, 0.064);
		col = mix(col, col * 0.48 + soil_col * 0.52, dirt_mask);
	}

	// Shared rotated progress across the yard (0.0 at house, 1.0 at south fence).
	float progress = 0.5 + dot(world_pos.xz - rot_center_xz, rot_inward_xz) / max(rot_span, 0.001);
	float fine_noise = value_noise_3d(world_pos * 3.6 + seed_off + vec3(13.7, 4.9, 21.3));
	// Wood-grain stretched vertical noise + fine splinter detail so rot shoots along wood fibres.
	float grain_streak = fbm3(world_pos * vec3(9.5, 1.25, 9.5) + seed_off + vec3(2.9, 14.1, 19.3));
	float splinter_grain = value_noise_3d(world_pos * vec3(28.0, 4.2, 28.0) + seed_off + vec3(11.4, 3.7, 8.9));

	// Per-plank infection jump: each board has its own resistance and upward climb rate.
	float plank_jump = is_plank_zone ? ((plank_h1 - 0.5) * 2.0 * plank_rot_jump) : 0.0;
	float plank_climb = is_plank_zone ? mix(0.06, 0.22, plank_h2) : 0.12;
	// Rot climbs upward from the rotting floor and leaks out from vertical plank seams.
	float board_crawl = height_frac * plank_climb
		- seam_prox * 0.075
		- (grain_streak - 0.5) * 0.105
		- (splinter_grain - 0.5) * 0.045;

	float warped_progress = progress + decay_line_warp(world_pos.xz) + plank_jump + board_crawl;
	float rot_drive = 1.0 - smoothstep(rot_tex_full_fraction, rot_tex_end_fraction, warped_progress);

	// Overall weathering intensity that keeps deepening all the way to the house.
	float deep_decay = 1.0 - smoothstep(0.08, rot_tex_end_fraction + 0.04, progress + decay_line_warp(world_pos.xz));
	float decay = max(rot_drive * 0.60, deep_decay);

	float rot_cover = 1.0;
	float tendril_mask = 0.0;
	float blight_halo = 0.0;

	if (is_clean_model > 0.5) {
		// Precompute continuous UV derivatives before branching so mipmaps stay clean at seams.
		vec2 plank_uv_cont = vec2(
			mix(0.025, 0.650, clamp((local_uv_norm.x - 0.046) / 0.908, 0.0, 1.0)),
			mix(0.945, 0.585, clamp((local_uv_norm.y - 0.085) / 0.807, 0.0, 1.0))
		);
		vec2 duvdx = dFdx(plank_uv_cont);
		vec2 duvdy = dFdy(plank_uv_cont);

		// Compute branching tendrils slightly ahead of the main rot mass (reaching across seams onto clean planks).
		float scout_progress = progress + decay_line_warp(world_pos.xz) + plank_jump * 0.45 + height_frac * 0.11;
		float tendril_reach = 1.0 - smoothstep(rot_tex_full_fraction, rot_tex_end_fraction + 0.10, scout_progress);

		if (tendril_reach <= 0.001 && rot_drive <= 0.001) {
			rot_cover = 0.0;
			col *= clean_brightness;
		} else {
			vec2 rot_uv = map_rot_atlas_uv(local_uv_norm);
			vec3 rot_col = textureGrad(rot_albedo_tex, rot_uv, duvdx, duvdy).rgb;
			vec4 rot_mr = textureGrad(rot_mr_tex, rot_uv, duvdx, duvdy);
			vec3 rot_nrm = textureGrad(rot_normal_tex, rot_uv, duvdx, duvdy).rgb;

			// Fine creeping rhizomorphs, hairline cobwebby mycelium, and gritty mold freckles
			// reaching ahead of the main rot mass and crossing plank seams.
			vec2 veins = branching_tendrils(world_pos * vec3(1.15, 1.05, 1.15) + seed_off);
			float dark_vein = veins.x;
			float pale_web = veins.y;
			float grit = value_noise_3d(world_pos * 24.0 + seed_off + vec3(5.3, 19.7, 11.1));
			float mold_specks = smoothstep(0.68, 0.88, grit) * smoothstep(0.18, 0.65, tendril_reach + seam_prox * 0.35);

			// Tendrils grow strongest near the advancing rot front, plank seams, and damp base.
			float tendril_zone = smoothstep(0.04, 0.52, tendril_reach + seam_prox * 0.18 + (1.0 - height_frac) * 0.12);
			float dark_tendril = smoothstep(0.22, 0.62, dark_vein * (0.65 + tendril_zone * 0.85)) * tendril_zone * tendril_strength;
			float web_tendril = smoothstep(0.24, 0.65, pale_web * (0.55 + tendril_zone * 0.90)) * tendril_zone * tendril_strength;
			tendril_mask = clamp(dark_tendril + web_tendril * 0.65 + mold_specks * 0.35, 0.0, 1.0);

			// Crisp, splintered grain-following edge where rot actually consumes the plank.
			float rot_lum = dot(rot_col, vec3(0.299, 0.587, 0.114));
			float rot_grime = clamp(1.0 - rot_lum * 2.2, 0.0, 1.0);
			float ragged = (grain_streak - 0.5) * 0.28
				+ (splinter_grain - 0.5) * 0.24
				+ (fine_noise - 0.5) * 0.14
				+ (rot_grime - 0.35) * 0.16
				+ dark_vein * 0.18;
			float consume_field = rot_drive + ragged * smoothstep(0.0, 0.22, rot_drive) * (1.0 - smoothstep(0.78, 1.0, rot_drive));
			rot_cover = smoothstep(0.42, 0.57, consume_field);

			// Narrow damp water-stain rim right ahead of the advancing rot edge (follows wood grain).
			blight_halo = smoothstep(0.26, 0.46, consume_field) * (1.0 - rot_cover);

			// Darken/dampen the clean wood slightly right at the advancing rot rim.
			float age_factor = clamp(blight_halo * 0.85 + mold_specks * 0.28, 0.0, 1.0) * rot_age_strength;
			float clean_lum = dot(col, vec3(0.299, 0.587, 0.114));
			vec3 wet_blight = mix(vec3(clean_lum), col, 0.42) * vec3(0.76, 0.73, 0.64);
			vec3 clean_blended = mix(col, wet_blight, age_factor) * clean_brightness;

			// Layer gritty mold freckles, textured dark root tendrils, and pale cobwebby mycelium on top of clean wood.
			vec3 mold_col = vec3(0.10, 0.12, 0.065);
			vec3 dark_root_col = mix(vec3(0.055, 0.045, 0.030), rot_col * rot_brightness * 0.65, 0.50);
			vec3 pale_mycelium_col = vec3(0.38, 0.39, 0.31);
			float tendril_grit = mix(0.65, 1.0, grit);
			clean_blended = mix(clean_blended, clean_blended * 0.55 + mold_col * 0.45, mold_specks * 0.55 * (1.0 - rot_cover));
			clean_blended = mix(clean_blended, dark_root_col, dark_tendril * 0.80 * tendril_grit * (1.0 - rot_cover));
			clean_blended = mix(clean_blended, pale_mycelium_col, web_tendril * 0.60 * (1.0 - rot_cover));

			col = mix(clean_blended, rot_col * rot_brightness, rot_cover);
			mr = mix(mr, rot_mr, rot_cover);
			nmap = mix(nmap, rot_nrm, rot_cover);
			eff_rough_factor = mix(roughness_factor, rot_roughness_factor, rot_cover);
			eff_metal_factor = mix(metallic_factor, rot_metallic_factor, rot_cover);
			eff_normal_scale = mix(normal_scale, rot_normal_scale, rot_cover);
		}
	} else {
		col *= rot_brightness;
	}

	// 1. Broad diagonal dappled canopy shade (present naturally on clean fence, deeper near house).
	vec3 canopy_p = vec3(
		world_pos.x + world_pos.y * 0.55,
		world_pos.y * 0.85,
		world_pos.z + world_pos.y * 0.55
	) * inv_scale + seed_off;
	float canopy_n = fbm3(canopy_p);
	float local_shade = shade_strength * mix(0.60, 1.05, decay);
	float shade = mix(1.0 - local_shade, 1.0 + local_shade * 0.55, canopy_n);

	// 2. Dry silvered-wood vs wet dark-wood patina across the side.
	float patina_n = fbm3(world_pos * inv_scale * 0.92 + seed_off + vec3(23.4, 7.1, 31.8));
	float local_patina = patina_strength * mix(0.35, 1.15, decay);
	float dry_mask = smoothstep(0.45, 0.82, patina_n) * local_patina;
	float wet_mask = smoothstep(0.55, 0.18, patina_n) * local_patina * mix(0.28, 1.25, decay);
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	vec3 dry_wood = mix(vec3(lum), col, 0.58) * vec3(1.06, 1.05, 1.00) + vec3(0.022, 0.020, 0.017);
	vec3 wet_wood = pow(max(col, vec3(0.0001)), vec3(1.16)) * vec3(0.95, 0.90, 0.82);
	col = mix(col, dry_wood, dry_mask);
	col = mix(col, wet_wood, wet_mask);

	// 3. Creeping dark rot & mold blotches that intensify on consumed planks approaching the house.
	float stain_broad = fbm3(world_pos * vec3(1.35, 1.15, 1.35) + seed_off + vec3(31.7, 5.4, 17.2));
	float stain_n = stain_broad * 0.68 + fine_noise * 0.32;
	float stain_reach = clamp(decay * 1.18 + (1.0 - height_frac) * 0.20 * decay, 0.0, 1.0);
	float stain_mask = smoothstep(0.74 - stain_reach * 0.42, 0.96 - stain_reach * 0.32, stain_n)
		* smoothstep(0.10, 0.90, decay)
		* mix(0.25, 1.0, rot_cover)
		* rot_stain_strength;
	vec3 rot_stain_col = vec3(0.075, 0.065, 0.045);
	col = mix(col, col * 0.42 + rot_stain_col * 0.58, stain_mask);

	// 4. Continuous mossy / lichen veil crossing joints on rotted planks.
	float moss_broad = fbm3(world_pos * inv_scale * 1.45 + seed_off + vec3(41.2, 13.5, 9.8));
	float moss_detail = value_noise_3d(world_pos * 2.6 + seed_off + vec3(3.1, 9.4, 15.7));
	float moss_n = moss_broad * 0.72 + moss_detail * 0.28;
	float moss_mask = smoothstep(0.45, 0.75, moss_n)
		* moss_strength
		* smoothstep(0.08, 0.75, decay)
		* mix(0.20, 1.0, max(rot_cover, tendril_mask * 0.6));
	vec3 moss_tint = vec3(0.17, 0.23, 0.10);
	col = mix(col, col * vec3(0.74, 0.92, 0.60) * 0.66 + moss_tint * 0.34, moss_mask);

	// 5. Subtle vertical rain-stain streaks in world space.
	float streak_n = fbm3(world_pos * vec3(2.8, 0.42, 2.8) + seed_off + vec3(5.2, 17.9, 27.3));
	float local_streak = streak_strength * mix(0.55, 1.25, decay);
	float streak = mix(1.0 - local_streak, 1.0 + local_streak * 0.45, streak_n);

	// 6. Wavy rising damp band near the floor (subtle lawn moisture on clean wood, tall & dark in rot).
	float damp_wave = fbm3(vec3(world_pos.x, 0.0, world_pos.z) * 0.75 + seed_off + vec3(14.1, 0.0, 8.6));
	float local_damp_h = ground_damp_height * mix(0.32, 1.38, decay) * mix(0.45, 1.55, damp_wave);
	float damp = 1.0 - smoothstep(0.0, max(local_damp_h, 0.02), world_pos.y);
	float local_damp_str = ground_damp_strength * mix(0.32, 1.30, decay);
	float damp_darken = 1.0 - damp * local_damp_str;
	vec3 damp_tint = mix(vec3(1.0), vec3(0.84, 0.90, 0.80), damp * local_damp_str);

	// 7. Subtle rust-red spore dusting along the lower fence near the house.
	float spore_h = 1.0 - smoothstep(0.0, 0.44, world_pos.y + (damp_wave - 0.5) * 0.16);
	float spore_zone = smoothstep(0.58, 0.98, deep_decay);
	float spore_n = value_noise_3d(world_pos * 3.4 + seed_off + vec3(2.4, 8.9, 13.3));
	float spore_mask = spore_h * spore_zone * smoothstep(0.32, 0.78, spore_n) * rot_spore_strength;
	col = mix(col, col * 0.52 + spore_color * 0.68, spore_mask);

	col = col * shade * streak * damp_darken * damp_tint;

	// Fade smoothly into the black background over the same distances as panels, mushrooms and floor.
	float dist = length(VERTEX);
	float fade = 1.0 - smoothstep(fade_start, fade_end, dist);

	float rough = clamp(
		mr.g * eff_rough_factor + moss_mask * 0.25 - wet_mask * 0.14 - stain_mask * 0.12 - blight_halo * 0.16,
		0.04,
		1.0
	);
	float metal = mr.b * eff_metal_factor;

	ALBEDO = col * fade;
	ROUGHNESS = mix(1.0, rough, fade);
	METALLIC = metal * fade;
	SPECULAR = mix(0.18, 0.28, max(decay, blight_halo * 0.6)) * fade;
	NORMAL_MAP = nmap;
	NORMAL_MAP_DEPTH = eff_normal_scale * fade;
}
