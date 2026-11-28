shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform float water_level_y = 0.25;
uniform float triplanar_scale = 0.22;

uniform sampler2D reef_albedo : source_color, repeat_enable;
uniform sampler2D reef_normal : hint_normal, repeat_enable;
uniform sampler2D silt_albedo : source_color, repeat_enable;
uniform sampler2D silt_normal : hint_normal, repeat_enable;
uniform sampler2D land_albedo : source_color, repeat_enable;
uniform sampler2D land_normal : hint_normal, repeat_enable;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

vec3 sample_triplanar(sampler2D tex, vec3 p, vec3 n, float scl) {
	vec3 blend = abs(n);
	blend = pow(blend, vec3(4.0));
	blend /= max(blend.x + blend.y + blend.z, 0.0001);
	vec3 cx = texture(tex, p.zy * scl).rgb;
	vec3 cy = texture(tex, p.xz * scl).rgb;
	vec3 cz = texture(tex, p.xy * scl).rgb;
	return cx * blend.x + cy * blend.y + cz * blend.z;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float h = v_world_pos.y - water_level_y;
	float silt_band = smoothstep(-0.75, -0.05, h) * (1.0 - smoothstep(0.18, 0.85, h));
	float land_weight = smoothstep(0.18, 0.88, h);
	float reef_weight = clamp(1.0 - silt_band - land_weight, 0.0, 1.0);

	// Dual-scale triplanar sampling eliminates blurry low-freq tiling up close
	vec3 c_reef = mix(
		sample_triplanar(reef_albedo, v_world_pos, v_world_normal, triplanar_scale),
		sample_triplanar(reef_albedo, v_world_pos, v_world_normal, triplanar_scale * 3.1),
		0.38
	);
	vec3 c_silt = mix(
		sample_triplanar(silt_albedo, v_world_pos, v_world_normal, triplanar_scale * 1.1),
		sample_triplanar(silt_albedo, v_world_pos, v_world_normal, triplanar_scale * 3.6),
		0.42
	);
	vec3 c_land = mix(
		sample_triplanar(land_albedo, v_world_pos, v_world_normal, triplanar_scale * 0.9),
		sample_triplanar(land_albedo, v_world_pos, v_world_normal, triplanar_scale * 3.4),
		0.45
	);

	vec3 n_reef = mix(
		sample_triplanar(reef_normal, v_world_pos, v_world_normal, triplanar_scale),
		sample_triplanar(reef_normal, v_world_pos, v_world_normal, triplanar_scale * 3.1),
		0.45
	);
	vec3 n_silt = mix(
		sample_triplanar(silt_normal, v_world_pos, v_world_normal, triplanar_scale * 1.1),
		sample_triplanar(silt_normal, v_world_pos, v_world_normal, triplanar_scale * 3.6),
		0.45
	);
	vec3 n_land = mix(
		sample_triplanar(land_normal, v_world_pos, v_world_normal, triplanar_scale * 0.9),
		sample_triplanar(land_normal, v_world_pos, v_world_normal, triplanar_scale * 3.4),
		0.50
	);

	// Subtle microbial-mat moss patches on damp mid-shore
	float moss_patch = smoothstep(0.35, 0.75, c_land.g) * smoothstep(0.1, 1.2, h) * 0.35;
	vec3 land_tinted = mix(c_land, vec3(0.24, 0.38, 0.14), moss_patch);

	ALBEDO = c_reef * reef_weight + c_silt * silt_band + land_tinted * land_weight;
	NORMAL_MAP = normalize(n_reef * reef_weight + n_silt * silt_band + n_land * land_weight);
	NORMAL_MAP_DEPTH = 1.45;
	// Wet tidal silt glistens, dry mudflat stays matte
	ROUGHNESS = clamp(reef_weight * 0.70 + silt_band * 0.18 + land_weight * 0.88, 0.10, 0.94);
	SPECULAR = mix(0.42, 0.78, silt_band);
}
