shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

uniform bool open_ocean = false;
uniform float water_level_y = 0.25;
uniform vec3 shallow_color : source_color = vec3(0.08, 0.54, 0.66);
uniform vec3 deep_color : source_color = vec3(0.02, 0.14, 0.26);
uniform vec3 foam_color : source_color = vec3(0.84, 0.95, 0.98);
uniform float wave_speed = 1.25;
uniform float wave_height = 0.06;

varying float v_wave;
varying vec3 v_world_pos;

float sample_shore_height(vec2 xz) {
	float coastal_slope = clamp((xz.x + 1.5) * 0.16, -2.6, 2.8);
	float ripples = sin(xz.x * 0.18) * 0.32 + cos(xz.y * 0.22) * 0.38;
	float tidal_channel = -0.45 * exp(-pow(xz.y * 0.18, 2.0)) * clamp(1.0 - abs(xz.x) * 0.06, 0.0, 1.0);
	return coastal_slope + ripples + tidal_channel;
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w1 = sin(wp.x * 0.45 + TIME * wave_speed) * cos(wp.z * 0.38 + TIME * wave_speed * 0.8);
	float w2 = sin((wp.x + wp.z) * 0.85 - TIME * wave_speed * 1.3) * 0.5;
	v_wave = (w1 + w2) * wave_height;
	VERTEX.y += v_wave;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float terrain_h = sample_shore_height(v_world_pos.xz);
	float water_depth = open_ocean ? 8.0 : water_level_y - terrain_h;
	float shore_factor = 1.0 - clamp(water_depth / 2.2, 0.0, 1.0);

	// Dual-scrolling organic wave normals for shimmering surface glints
	float nx = cos(v_world_pos.x * 1.8 + TIME * 1.6) * 0.14 + cos((v_world_pos.x - v_world_pos.z) * 3.1 - TIME * 2.1) * 0.09;
	float nz = sin(v_world_pos.z * 2.0 - TIME * 1.4) * 0.14 + sin((v_world_pos.x + v_world_pos.z) * 2.7 + TIME * 1.9) * 0.09;
	vec3 wave_nrm = normalize(vec3(nx, 1.0, nz));
	NORMAL_MAP = wave_nrm * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.85;

	vec3 water_col = mix(deep_color, shallow_color, smoothstep(0.0, 0.85, shore_factor));
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.2);

	// Contour-hugging organic shoreline surf & cellular foam
	float surf_ripple = sin(water_depth * 14.0 - TIME * 2.8) * 0.5 + 0.5;
	float foam_noise = sin(v_world_pos.x * 4.5 + v_world_pos.z * 3.8 + TIME) * cos(v_world_pos.z * 5.2 - TIME * 1.3);
	float shore_foam = smoothstep(0.28, 0.01, water_depth) * smoothstep(-0.3, 0.4, foam_noise + 0.35);
	float surf_line = smoothstep(0.42, 0.18, water_depth) * smoothstep(0.10, 0.26, water_depth) * surf_ripple * 0.45;
	float foam = clamp(shore_foam + surf_line, 0.0, 1.0);

	ALBEDO = mix(water_col, foam_color, clamp(foam * 0.72 + fresnel * 0.28, 0.0, 1.0));
	ROUGHNESS = mix(0.05, 0.42, foam);
	SPECULAR = 0.85;
	METALLIC = 0.08;
	ALPHA = clamp(mix(0.84, 0.32, shore_factor) + foam * 0.35, 0.18, 0.94);
}
