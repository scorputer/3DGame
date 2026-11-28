shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 base_color : source_color = vec3(0.09, 0.56, 0.68);
uniform vec3 scale_highlight : source_color = vec3(0.45, 0.88, 0.96);
uniform vec3 biolum_color : source_color = vec3(0.17, 0.96, 0.85);
uniform float scale_density = 12.0;
uniform float biolum_strength : hint_range(0.0, 2.5) = 0.45;
uniform float roughness_val : hint_range(0.05, 1.0) = 0.32;
uniform float normal_depth : hint_range(0.0, 2.0) = 1.15;

uniform sampler2D albedo_noise_tex : source_color, repeat_enable;
uniform sampler2D normal_noise_tex : hint_normal, repeat_enable;
uniform sampler2D roughness_noise_tex : repeat_enable;

void fragment() {
	vec2 uv_tiled = UV * (scale_density * 0.25);
	vec3 noise_col = texture(albedo_noise_tex, uv_tiled).rgb;
	vec3 n_map = texture(normal_noise_tex, uv_tiled).rgb;
	float r_map = texture(roughness_noise_tex, uv_tiled).r;

	vec2 cell = fract(UV * scale_density) - 0.5;
	float ridge = smoothstep(0.48, 0.16, length(cell));
	vec3 col = mix(base_color, scale_highlight, clamp(ridge * 0.45 + noise_col.r * 0.35, 0.0, 1.0));

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6);
	float pulse = 0.78 + 0.22 * sin(TIME * 2.4 + UV.x * 8.0);

	ALBEDO = col;
	NORMAL_MAP = n_map;
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = clamp(mix(roughness_val, r_map, 0.55), 0.06, 0.96);
	SPECULAR = 0.55;
	EMISSION = biolum_color * (fresnel * biolum_strength * pulse);
}
