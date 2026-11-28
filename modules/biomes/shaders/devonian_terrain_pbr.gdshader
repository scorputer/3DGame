shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform float water_level_y = 0.25;
uniform float triplanar_scale = 0.18;

uniform sampler2D reef_albedo : source_color, repeat_enable;
uniform sampler2D reef_normal : hint_normal, repeat_enable;
uniform sampler2D silt_albedo : source_color, repeat_enable;
uniform sampler2D silt_normal : hint_normal, repeat_enable;
uniform sampler2D land_albedo : source_color, repeat_enable;
uniform sampler2D land_normal : hint_normal, repeat_enable;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

vec3 sample_triplanar(sampler2D tex, vec3 p, vec3 n) {
	vec3 blend = abs(n);
	blend = pow(blend, vec3(4.0));
	blend /= max(blend.x + blend.y + blend.z, 0.0001);
	vec3 cx = texture(tex, p.zy * triplanar_scale).rgb;
	vec3 cy = texture(tex, p.xz * triplanar_scale).rgb;
	vec3 cz = texture(tex, p.xy * triplanar_scale).rgb;
	return cx * blend.x + cy * blend.y + cz * blend.z;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float h = v_world_pos.y - water_level_y;
	float silt_band = smoothstep(-0.85, -0.1, h) * (1.0 - smoothstep(0.15, 0.85, h));
	float land_weight = smoothstep(0.15, 0.9, h);
	float reef_weight = clamp(1.0 - silt_band - land_weight, 0.0, 1.0);

	vec3 c_reef = sample_triplanar(reef_albedo, v_world_pos, v_world_normal);
	vec3 c_silt = sample_triplanar(silt_albedo, v_world_pos, v_world_normal);
	vec3 c_land = sample_triplanar(land_albedo, v_world_pos, v_world_normal);

	vec3 n_reef = sample_triplanar(reef_normal, v_world_pos, v_world_normal);
	vec3 n_silt = sample_triplanar(silt_normal, v_world_pos, v_world_normal);
	vec3 n_land = sample_triplanar(land_normal, v_world_pos, v_world_normal);

	ALBEDO = c_reef * reef_weight + c_silt * silt_band + c_land * land_weight;
	NORMAL_MAP = normalize(n_reef * reef_weight + n_silt * silt_band + n_land * land_weight);
	NORMAL_MAP_DEPTH = 1.25;
	// Wet tidal silt glistens (low roughness), dry land is matte
	ROUGHNESS = reef_weight * 0.72 + silt_band * 0.22 + land_weight * 0.86;
	SPECULAR = mix(0.45, 0.75, silt_band);
}
