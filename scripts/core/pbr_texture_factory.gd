class_name PBRTextureFactory
extends RefCounted
## Generates seamless procedural NoiseTexture2D albedo, roughness, and normal maps
## backed by Godot 4.7's native C++ FastNoiseLite so no surface looks like flat plastic.

static var _cache: Dictionary = {}


static func get_noise_normal_map(key: String, noise_type: FastNoiseLite.NoiseType, freq: float, bump_strength: float = 6.0, size: int = 256) -> NoiseTexture2D:
	var cache_key := "norm_%s_%s_%.3f_%.1f_%d" % [key, str(noise_type), freq, bump_strength, size]
	if _cache.has(cache_key):
		return _cache[cache_key]
	var noise := FastNoiseLite.new()
	noise.noise_type = noise_type
	noise.frequency = freq
	noise.fractal_octaves = 4
	noise.seed = hash(cache_key)

	var tex := NoiseTexture2D.new()
	tex.width = size
	tex.height = size
	tex.seamless = true
	tex.as_normal_map = true
	tex.bump_strength = bump_strength
	tex.noise = noise
	_cache[cache_key] = tex
	return tex


static func get_noise_albedo_map(key: String, noise_type: FastNoiseLite.NoiseType, freq: float, col_a: Color, col_b: Color, size: int = 256) -> NoiseTexture2D:
	var cache_key := "alb_%s_%s_%.3f_%s_%s_%d" % [key, str(noise_type), freq, col_a.to_html(), col_b.to_html(), size]
	if _cache.has(cache_key):
		return _cache[cache_key]
	var noise := FastNoiseLite.new()
	noise.noise_type = noise_type
	noise.frequency = freq
	noise.fractal_octaves = 4
	noise.seed = hash(cache_key)

	var grad := Gradient.new()
	grad.set_color(0, col_a)
	grad.set_color(1, col_b)

	var tex := NoiseTexture2D.new()
	tex.width = size
	tex.height = size
	tex.seamless = true
	tex.color_ramp = grad
	tex.noise = noise
	_cache[cache_key] = tex
	return tex


static func get_noise_roughness_map(key: String, noise_type: FastNoiseLite.NoiseType, freq: float, min_r: float, max_r: float, size: int = 256) -> NoiseTexture2D:
	var cache_key := "rough_%s_%s_%.3f_%.2f_%.2f_%d" % [key, str(noise_type), freq, min_r, max_r, size]
	if _cache.has(cache_key):
		return _cache[cache_key]
	var noise := FastNoiseLite.new()
	noise.noise_type = noise_type
	noise.frequency = freq
	noise.fractal_octaves = 3
	noise.seed = hash(cache_key)

	var grad := Gradient.new()
	grad.set_color(0, Color(min_r, min_r, min_r, 1.0))
	grad.set_color(1, Color(max_r, max_r, max_r, 1.0))

	var tex := NoiseTexture2D.new()
	tex.width = size
	tex.height = size
	tex.seamless = true
	tex.color_ramp = grad
	tex.noise = noise
	_cache[cache_key] = tex
	return tex


static func make_pbr_standard_material(key: String, col_a: Color, col_b: Color, freq: float = 0.04, min_rough: float = 0.35, max_rough: float = 0.85, bump: float = 6.0, noise_type: FastNoiseLite.NoiseType = FastNoiseLite.TYPE_SIMPLEX_SMOOTH) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = get_noise_albedo_map(key, noise_type, freq, col_a, col_b)
	mat.roughness_texture = get_noise_roughness_map(key, noise_type, freq * 1.2, min_rough, max_rough)
	mat.normal_enabled = true
	mat.normal_texture = get_noise_normal_map(key, noise_type, freq, bump)
	mat.normal_scale = 1.0
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	return mat
