class_name PBRTextureFactory
extends RefCounted
## Procedural PBR texture and material factory with deterministic caching.

static var _tex_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}


static func _make_noise(noise_type: int, freq: float, seed_val: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.noise_type = noise_type
	n.frequency = clampf(freq * 0.015, 0.005, 0.35)
	n.seed = seed_val
	return n


static func get_noise_albedo_map(key: String, noise_type: int, freq: float, c_a: Color, c_b: Color) -> Texture2D:
	var ck := "alb_%s_%d_%.2f_%s_%s" % [key, noise_type, freq, c_a.to_html(), c_b.to_html()]
	if _tex_cache.has(ck):
		return _tex_cache[ck]
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	nt.noise = _make_noise(noise_type, freq, hash(key) & 0x7fffffff)
	var grad := Gradient.new()
	grad.colors = PackedColorArray([c_a, c_b])
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	nt.color_ramp = grad
	_tex_cache[ck] = nt
	return nt


static func get_noise_normal_map(key: String, noise_type: int, freq: float, bump: float) -> Texture2D:
	var ck := "nrm_%s_%d_%.2f_%.2f" % [key, noise_type, freq, bump]
	if _tex_cache.has(ck):
		return _tex_cache[ck]
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	nt.as_normal_map = true
	nt.bump_strength = bump
	nt.noise = _make_noise(noise_type, freq, (hash(key) + 17) & 0x7fffffff)
	_tex_cache[ck] = nt
	return nt


static func get_noise_roughness_map(key: String, noise_type: int, freq: float, r_min: float, r_max: float) -> Texture2D:
	var ck := "rgh_%s_%d_%.2f_%.2f_%.2f" % [key, noise_type, freq, r_min, r_max]
	if _tex_cache.has(ck):
		return _tex_cache[ck]
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	nt.noise = _make_noise(noise_type, freq, (hash(key) + 31) & 0x7fffffff)
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(r_min, r_min, r_min), Color(r_max, r_max, r_max)])
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	nt.color_ramp = grad
	_tex_cache[ck] = nt
	return nt


static func make_pbr_standard_material(
	key: String,
	c_a: Color,
	c_b: Color,
	metallic: float = 0.05,
	r_min: float = 0.35,
	r_max: float = 0.70,
	freq: float = 6.0,
	noise_type: int = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
) -> StandardMaterial3D:
	var ck := "mat_%s_%s_%s_%.2f_%.2f_%.2f_%.2f_%d" % [key, c_a.to_html(), c_b.to_html(), metallic, r_min, r_max, freq, noise_type]
	if _mat_cache.has(ck):
		return _mat_cache[ck]
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = get_noise_albedo_map(key, noise_type, freq, c_a, c_b)
	mat.normal_enabled = true
	mat.normal_texture = get_noise_normal_map(key, noise_type, freq, 4.0)
	mat.roughness_texture = get_noise_roughness_map(key, noise_type, freq, r_min, r_max)
	mat.metallic = metallic
	mat.roughness = 1.0
	_mat_cache[ck] = mat
	return mat
