shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// 0 = Mucous, 1 = Overlapping Scales, 2 = Segmented Chitin, 3 = Bioluminescent Pores, 4 = Plumed Feathers
uniform int skin_mode = 1;
uniform vec3 base_color : source_color = vec3(0.08, 0.42, 0.40);
uniform vec3 scale_highlight : source_color = vec3(0.32, 0.72, 0.66);
uniform vec3 biolum_color : source_color = vec3(0.17, 0.96, 0.85);
uniform float scale_density = 30.0;
uniform float biolum_strength : hint_range(0.0, 2.5) = 0.25;
uniform float roughness_val : hint_range(0.05, 1.0) = 0.34;
uniform float normal_depth : hint_range(0.0, 2.0) = 1.15;

uniform sampler2D albedo_noise_tex : source_color, repeat_enable;
uniform sampler2D normal_noise_tex : hint_normal, repeat_enable;
uniform sampler2D roughness_noise_tex : repeat_enable;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// Fine imbricate (overlapping shingle) fish/reptile scale height
float scale_height(vec2 p) {
	float row = floor(p.y);
	vec2 f = vec2(fract(p.x + mod(row, 2.0) * 0.5) - 0.5, fract(p.y));
	float d = length(vec2(f.x * 1.18, (f.y - 0.18) * 0.95));
	float mask = smoothstep(0.54, 0.40, d);
	float dome = sqrt(max(0.0, 1.0 - clamp(d * 1.35, 0.0, 1.0)));
	float overlap_ramp = smoothstep(0.0, 0.75, f.y);
	return mask * (0.45 + 0.55 * dome) * (0.60 + 0.40 * overlap_ramp);
}

// Directional plumed feathers with central rachis and fine barbs
float feather_height(vec2 p, out float barb_pattern, out float shaft_mask) {
	float row = floor(p.y);
	vec2 f = vec2(fract(p.x + mod(row, 2.0) * 0.5) - 0.5, fract(p.y));
	float width_profile = mix(0.46, 0.14, pow(max(f.y, 0.0001), 1.3));
	float dx = abs(f.x) / max(width_profile, 0.05);
	float plume_mask = smoothstep(1.05, 0.72, dx) * smoothstep(0.0, 0.12, f.y) * smoothstep(1.0, 0.82, f.y);
	shaft_mask = smoothstep(0.06, 0.015, abs(f.x)) * plume_mask;
	float barbs = 0.5 + 0.5 * sin((abs(f.x) * 46.0 - f.y * 24.0) * 3.14159);
	barb_pattern = barbs * plume_mask;
	return plume_mask * (0.45 + 0.35 * (1.0 - dx) + 0.18 * barbs) + shaft_mask * 0.22;
}

// Segmented chitin carapace plates with beveled seams
float chitin_height(vec2 p, out float seam_mask) {
	vec2 f = fract(p);
	float seam_y = min(f.y, 1.0 - f.y);
	float seam_x = min(f.x, 1.0 - f.x);
	seam_mask = 1.0 - smoothstep(0.025, 0.095, seam_y) * smoothstep(0.015, 0.065, seam_x);
	float bevel = smoothstep(0.02, 0.16, seam_y) * smoothstep(0.015, 0.12, seam_x);
	float ridge = 0.86 + 0.14 * sin(f.y * 3.14159);
	return bevel * ridge;
}

vec3 normal_from_height_scales(vec2 p) {
	float eps = 0.015;
	float h0 = scale_height(p);
	float hx = scale_height(p + vec2(eps, 0.0));
	float hy = scale_height(p + vec2(0.0, eps));
	vec3 n = normalize(vec3((h0 - hx) * 2.6, (h0 - hy) * 2.6, 1.0));
	return n * 0.5 + 0.5;
}

vec3 normal_from_height_feathers(vec2 p) {
	float eps = 0.015;
	float b0, s0, bx, sx, by, sy;
	float h0 = feather_height(p, b0, s0);
	float hx = feather_height(p + vec2(eps, 0.0), bx, sx);
	float hy = feather_height(p + vec2(0.0, eps), by, sy);
	vec3 n = normalize(vec3((h0 - hx) * 2.2, (h0 - hy) * 2.2, 1.0));
	return n * 0.5 + 0.5;
}

vec3 normal_from_height_chitin(vec2 p) {
	float eps = 0.012;
	float s0, sx, sy;
	float h0 = chitin_height(p, s0);
	float hx = chitin_height(p + vec2(eps, 0.0), sx);
	float hy = chitin_height(p + vec2(0.0, eps), sy);
	vec3 n = normalize(vec3((h0 - hx) * 3.2, (h0 - hy) * 3.2, 1.0));
	return n * 0.5 + 0.5;
}

// Dimensions are measured in the rest pose so scales stay on the moving skin.
uniform vec2 skin_uv_scale = vec2(1.0);
uniform vec2 skin_uv_origin = vec2(0.0);
uniform bool torso_surface = true;
uniform bool disc_skin = false;
varying vec2 disc_uv;

// Torso UV.y follows head (0) to tail (1).
uniform float tail_start = 1.0;
uniform float tail_phase = 0.0;
uniform float tail_amplitude = 0.0;

// Flexible attachments use their own arc parameter, independent of skin UVs.
uniform vec3 flex_motion = vec3(0.0);
uniform bool sucker_rows = false;
uniform bool light_threads = false;

void vertex() {
	disc_uv = VERTEX.xz * 0.34;
	if (flex_motion.y > 0.0) {
		float u = UV2.x;
		float phase = flex_motion.x - 5.1 * u + UV2.y * 4.5;
		float weight = u * u * (2.0 - u);
		VERTEX.x += weight * (flex_motion.y * sin(phase) + flex_motion.z);
		VERTEX.y += weight * flex_motion.y * 0.56 * cos(phase + 0.5);
	}

	if (torso_surface && tail_amplitude > 0.0 && UV.y > tail_start) {
		float span = max(0.001, 1.0 - tail_start);
		float u = clamp((UV.y - tail_start) / span, 0.0, 1.0);
		float wave = tail_phase - 3.455752 * u;
		float envelope = smoothstep(0.0, 1.0, u);
		VERTEX.x += tail_amplitude * envelope * sin(wave);
	}
}

void fragment() {
	vec2 skin_uv = skin_uv_origin + UV * skin_uv_scale;
	// Pole-safe fade eliminates starburst UV pinching at snout (UV.y~0) and tail tip (UV.y~1)
	float pole_mask = torso_surface ? smoothstep(0.01, 0.09, UV.y) * smoothstep(0.99, 0.91, UV.y) : 1.0;

	// Project in the resting disc plane so the scales keep their size
	// along every ray, including where two arms meet at the disc.
	if (disc_skin && torso_surface) {
		skin_uv = disc_uv;
		pole_mask = 1.0;
	}
	vec2 uv_noise = skin_uv * 2.5;
	float micro_noise = texture(albedo_noise_tex, uv_noise).r;
	float r_noise = texture(roughness_noise_tex, uv_noise).r;
	vec3 n_micro = texture(normal_noise_tex, uv_noise).rgb;

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.8);
	float pulse = 0.78 + 0.22 * sin(TIME * 2.4 + skin_uv.y * 8.0);

	vec3 col = base_color;
	vec3 n_map = vec3(0.5, 0.5, 1.0);
	float rough = roughness_val;
	vec3 emis = vec3(0.0);

	if (skin_mode == 1) {
		// OVERLAPPING SCALES: fine shingle pattern with subtle realistic contrast
		vec2 p = skin_uv * vec2(scale_density, scale_density * 1.45);
		float h = scale_height(p);
		float ao = mix(1.0, smoothstep(0.08, 0.58, h), pole_mask);
		vec3 scale_col = mix(base_color * 0.62, mix(base_color, scale_highlight, smoothstep(0.55, 0.98, h) * 0.55), ao);
		col = mix(base_color, scale_col, pole_mask) * (0.92 + 0.14 * micro_noise);
		n_map = mix(vec3(0.5, 0.5, 1.0), normal_from_height_scales(p), pole_mask);
		rough = mix(0.48, roughness_val, smoothstep(0.3, 0.85, h) * pole_mask);
		emis = biolum_color * (fresnel * biolum_strength * 0.22 * pulse);
	} else if (skin_mode == 4) {
		// PLUMED FEATHERS
		vec2 p = skin_uv * vec2(scale_density * 0.85, scale_density * 0.65);
		float barbs = 0.0;
		float shaft = 0.0;
		float h = feather_height(p, barbs, shaft);
		vec3 f_col = mix(base_color * 0.58, scale_highlight, clamp(barbs * 0.55 + h * 0.30, 0.0, 1.0));
		f_col = mix(f_col, scale_highlight * 1.12, shaft * 0.5);
		col = mix(base_color, f_col, pole_mask);
		n_map = mix(vec3(0.5, 0.5, 1.0), normal_from_height_feathers(p), pole_mask);
		rough = mix(0.76, 0.44, barbs * 0.55 + fresnel * 0.35);
		emis = biolum_color * (fresnel * biolum_strength * 0.15 * pulse);
	} else if (skin_mode == 2) {
		// SEGMENTED CHITIN
		vec2 p = skin_uv * vec2(scale_density * 0.45, scale_density * 0.80);
		float seam = 0.0;
		float h = chitin_height(p, seam);
		vec3 c_col = mix(base_color, scale_highlight, clamp(h * 0.45 + micro_noise * 0.18, 0.0, 1.0));
		c_col = mix(c_col, base_color * 0.25, seam * 0.82 * pole_mask);
		col = mix(base_color, c_col, pole_mask);
		n_map = mix(vec3(0.5, 0.5, 1.0), normal_from_height_chitin(p), pole_mask);
		rough = mix(0.24, 0.72, seam * pole_mask);
		emis = biolum_color * (fresnel * biolum_strength * 0.18 * pulse);
	} else if (skin_mode == 3) {
		// BIOLUMINESCENT PORES: deep abyssal dermis + small varied photophores along lateral line
		vec2 p = skin_uv * vec2(scale_density * 1.2, scale_density * 1.2);
		vec2 id = floor(p);
		vec2 f = fract(p) - 0.5;
		float rnd = hash21(id);
		float lateral = pow(abs(sin(skin_uv.x * 6.28318)), 1.6);
		float radius = mix(0.06, 0.14, rnd);
		float pore = smoothstep(radius, radius * 0.25, length(f)) * step(0.45, rnd) * lateral * pole_mask;
		col = mix(base_color, scale_highlight, micro_noise * 0.25);
		n_map = mix(vec3(0.5, 0.5, 1.0), n_micro, 0.28 * pole_mask);
		rough = clamp(mix(roughness_val, r_noise, 0.25), 0.14, 0.60);
		emis = biolum_color * (pore * 1.65 + fresnel * 0.35) * biolum_strength * pulse;
	} else {
		// MUCOUS MEMBRANE
		col = mix(base_color, scale_highlight, clamp(micro_noise * 0.28 + fresnel * 0.30, 0.0, 1.0));
		n_map = mix(vec3(0.5, 0.5, 1.0), n_micro, 0.18 * pole_mask);
		rough = clamp(roughness_val * 0.55 + r_noise * 0.10, 0.06, 0.26);
		emis = biolum_color * (fresnel * biolum_strength * 0.30 * pulse);
	}

	if (sucker_rows) {
		vec2 c = vec2((abs(UV.x - 0.25) - 0.09) * 12.0, fract(UV.y * 12.0) - 0.5);
		float lip = 1.0 - smoothstep(0.055, 0.14, abs(length(c) - 0.25));
		col = mix(col, vec3(1.0, 0.72, 0.46), lip);
	}
	if (light_threads) {
		float bead = pow(0.5 + 0.5 * sin(62.0 * UV.y), 6.0);
		emis += biolum_color * (0.45 + 1.6 * bead);
	}
	ALBEDO = col;
	NORMAL_MAP = n_map;
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = clamp(rough, 0.05, 0.96);
	SPECULAR = (skin_mode == 0 || skin_mode == 2) ? 0.68 : 0.48;
	EMISSION = emis;
}
