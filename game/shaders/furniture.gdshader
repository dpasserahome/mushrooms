shader_type spatial;
render_mode cull_disabled;

// Model textures copied from the imported GLB material at load time.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D metallic_roughness_tex : filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;

uniform vec3 albedo_color = vec3(1.0);
uniform float roughness_factor = 1.0;
uniform float metallic_factor = 0.0;
uniform float normal_scale = 1.0;
uniform float brightness = 1.0;

uniform bool has_albedo_tex = false;
uniform bool has_mr_tex = false;
uniform bool has_normal_tex = false;

// Distance fade matching panels, mushrooms, floor and fence walls.
uniform float fade_start = 2.0;
uniform float fade_end = 8.0;

// Darkens inward-facing interior surfaces (inner walls, window reveals, backfaces).
uniform vec3 model_center = vec3(0.0);
uniform vec3 model_half_extents = vec3(1.0);
uniform float interior_darkness = 0.0;

varying vec3 local_pos;
varying vec3 local_normal;

void vertex() {
	local_pos = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	vec3 col = albedo_color;
	if (has_albedo_tex) {
		col *= texture(albedo_tex, UV).rgb;
	}
	col *= brightness;

	float rough = roughness_factor;
	float metal = metallic_factor;
	if (has_mr_tex) {
		vec4 mr = texture(metallic_roughness_tex, UV);
		rough *= mr.g;
		metal *= mr.b;
	}

	float interior_mask = 0.0;
	if (interior_darkness > 0.001) {
		vec3 rel = (local_pos - model_center) / max(model_half_extents, vec3(0.001));
		float radial = max(abs(rel.x), abs(rel.z));
		vec2 xz_dir = normalize(rel.xz + vec2(0.0001));
		float inward = -dot(xz_dir, normalize(local_normal.xz + vec2(0.0001)));
		float inner_shell = (1.0 - smoothstep(0.84, 0.94, radial)) * (1.0 - smoothstep(0.35, 0.55, rel.y));
		float inward_face = smoothstep(0.10, 0.45, inward) * inner_shell;
		float backface = FRONT_FACING ? 0.0 : inner_shell;
		interior_mask = max(inward_face, backface) * interior_darkness;
	}
	float shade_mult = 1.0 - interior_mask;

	float dist = length(VERTEX);
	float fade = 1.0 - smoothstep(fade_start, fade_end, dist);

	ALBEDO = col * shade_mult * fade;
	ROUGHNESS = mix(1.0, clamp(rough, 0.04, 1.0), fade * shade_mult);
	METALLIC = metal * fade * shade_mult;
	SPECULAR = 0.25 * fade * shade_mult;
	AO = mix(1.0, 0.05, interior_mask);

	if (has_normal_tex) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_scale * fade * shade_mult;
	}
}
