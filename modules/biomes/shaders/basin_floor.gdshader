shader_type spatial;
render_mode cull_back, diffuse_burley;

varying vec3 world_p;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float grain(vec2 p) {
	vec2 c = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(c), hash21(c + vec2(1,0)), f.x),
		mix(hash21(c + vec2(0,1)), hash21(c + vec2(1)), f.x), f.y);
}

void vertex() {
	world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_p.xz;
	float beds = grain(p * 0.28) + 0.32 * grain(p * 0.95);
	float ripples = sin(17.0 * p.y + 3.6 * sin(p.x * 0.76) + 1.3 * grain(p * 2.0));
	vec3 rock = mix(vec3(0.043,0.082,0.089), vec3(0.13,0.21,0.20), grain(p * 3.1));
	vec3 silt = mix(vec3(0.19,0.25,0.22), vec3(0.34,0.36,0.27), 0.5 + 0.5 * ripples);
	float fine = grain(p * 88.0);
	vec3 col = mix(rock, silt, smoothstep(0.38, 0.84, beds)) * (0.77 + 0.40 * fine);
	float vein = abs(sin(p.x * 2.2 + 2.8 * grain(p * 0.45) + 0.9 * sin(p.y * 1.7)));
	col += vec3(0.19,0.19,0.14) * (1.0 - smoothstep(0.015,0.055,vein)) * (1.0 - smoothstep(0.32,0.67,beds));
	float lightnet = abs(sin(p.x * 1.2 + TIME * 0.25 + sin(p.y * 1.08)) + cos(p.y * 1.32 - TIME * 0.21 + sin(p.x)));
	col += vec3(0.026,0.082,0.067) * (1.0 - smoothstep(0.0,0.12,lightnet));
	ALBEDO = col;
	ROUGHNESS = 0.84;
	SPECULAR = 0.23;
}
