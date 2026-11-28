shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

uniform vec3 shallow_color : source_color = vec3(0.06, 0.56, 0.72);
uniform vec3 deep_color : source_color = vec3(0.02, 0.16, 0.28);
uniform vec3 foam_color : source_color = vec3(0.82, 0.96, 1.0);
uniform float wave_speed = 1.25;
uniform float wave_height = 0.08;

varying float v_wave;
varying vec3 v_world_pos;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w1 = sin(wp.x * 0.45 + TIME * wave_speed) * cos(wp.z * 0.38 + TIME * wave_speed * 0.8);
	float w2 = sin((wp.x + wp.z) * 0.85 - TIME * wave_speed * 1.3) * 0.5;
	v_wave = (w1 + w2) * wave_height;
	VERTEX.y += v_wave;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float shore_factor = smoothstep(-14.0, 2.5, v_world_pos.x);
	vec3 water_col = mix(deep_color, shallow_color, shore_factor);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float foam = smoothstep(0.82, 1.0, shore_factor + sin(v_world_pos.z * 1.4 + TIME * 2.0) * 0.08);
	ALBEDO = mix(water_col, foam_color, clamp(foam * 0.65 + fresnel * 0.35, 0.0, 1.0));
	ROUGHNESS = mix(0.08, 0.35, foam);
	METALLIC = 0.12;
	ALPHA = mix(0.78, 0.48, shore_factor);
}
