extends Node3D
## The actual offspring rig grows around its silhouette center. The animation
## never writes adult scale, nutrition, parts or mutation cost back to DNA.
const DURATION := 2.65
var rig: CreatureRig
var elapsed := 0.0
var _membrane := ShaderMaterial.new()
var _sphere: MeshInstance3D
var _cells: Array[MeshInstance3D] = []
var _motes: Array[MeshInstance3D] = []
var _heading := Label.new()
var _center := Vector3.ZERO
var _pose := Transform3D.IDENTITY
var _radius := 0.86
var progress := 0.0


func _orb(material: Material) -> MeshInstance3D:
	var orb := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 1
	mesh.height = 2
	mesh.radial_segments = 32
	mesh.rings = 16
	orb.mesh = mesh
	orb.material_override = material
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(orb)
	return orb


func start(body: CreatureRig) -> void:
	rig = body
	var points := rig.framing.samples
	var bounds := AABB(points[0], Vector3.ZERO)
	for point in points:
		bounds = bounds.expand(point)
	_center = bounds.get_center()
	_radius = clampf(bounds.size.length() * 0.37, 0.82, 1.18)
	position = _center
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never;
uniform float opacity = 1.0;
void fragment() {
	float edge = pow(1.0 - max(0.0, dot(NORMAL, VIEW)), 2.0);
	float light = pow(max(0.0, dot(NORMAL, normalize(vec3(-0.41, 0.64, 0.65)))), 54.0);
	ALBEDO = mix(vec3(0.06, 0.42, 0.58), vec3(0.6, 1.0, 0.84), edge) + light;
	ALPHA = opacity * min(1.0, 0.075 + edge * 1.1 + light * 0.6);
}"""
	_membrane.shader = shader
	_sphere = _orb(_membrane)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color("#ffdf8d")
	glow.emission_enabled = true
	glow.emission = Color("#ffb555")
	glow.emission_energy_multiplier = 1.7
	var tissue := StandardMaterial3D.new()
	tissue.albedo_color = Color(rig.active_dna.highlight_color_hex).lerp(Color("#ddfff2"), 0.36)
	tissue.roughness = 0.27
	for i in range(4):
		_cells.append(_orb(tissue))
	for i in range(24):
		_motes.append(_orb(glow))
	var layer := CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	for top in [true, false]:
		var label := _heading if top else Label.new()
		layer.add_child(label)
		label.set_anchors_preset(Control.PRESET_CENTER_TOP if top else Control.PRESET_CENTER_BOTTOM)
		label.offset_left = -390
		label.offset_right = 390
		label.offset_top = 36 if top else -75
		label.offset_bottom = 87 if top else -24
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_size_override("font_size", 32 if top else 19)
		label.add_theme_color_override("font_color", Color("#ffe6a4" if top else "#bce3ec"))
		label.text = "An offspring has arrived!" if top else "Tap to start editing"
	advance(0)


func advance(delta: float) -> bool:
	elapsed += delta
	progress = smoothstep(0.45, DURATION - 0.13, elapsed)
	var opening := smoothstep(1.2, 2.25, elapsed)
	_membrane.set_shader_parameter("opacity", 1.0 - opening)
	_sphere.scale = Vector3.ONE * _radius * (1.0 + 0.018 * sin(6.1 * elapsed) + opening * 0.35)
	var split := smoothstep(0.04,0.56,elapsed)
	for i in range(4):
		var cell := _cells[i]
		var a := i * PI/2.0 + elapsed * 1.3
		cell.position = Vector3(cos(a), sin(a), 0.2 * sin(a*2.0)) * split * 0.15
		cell.scale = Vector3.ONE * maxf(0.001, 0.21 * (1.0 - smoothstep(0.56,1.22,elapsed)))
		cell.visible = elapsed < 1.22
	for i in range(_motes.size()):
		var a := i * 2.4 + elapsed * 0.59
		var h := -0.9 + 1.8 * float(i) / _motes.size()
		var r := sqrt(1.0-h*h)
		_motes[i].position = Vector3(cos(a)*r,h,sin(a)*r) * _radius * (0.91 + opening * (0.98 + i%4*0.17))
		_motes[i].scale = Vector3.ONE * maxf(0.001,(0.012 + 0.004 * (i%4)) * (1.0 - opening))
	# Keep the animation pose independent from the reveal transform. Never
	# integrate the previous frame's scale or spin into the next swim stroke.
	rig.skeleton.transform = _pose
	if delta > 0.0:
		rig.animate_motion(delta, Vector3(0, 0, 0.72), false)
	_pose = rig.skeleton.transform
	var growth := Vector3(0.08 + progress * 0.92, 0.08 + progress * 0.92, 0.06 + 0.94 * pow(progress, 1.38))
	rig.skeleton.basis = Basis(Vector3.UP, (progress-1.0)*1.6) * _pose.basis * Basis.from_scale(growth)
	rig.skeleton.position = _center - rig.skeleton.basis * _center
	rig.skeleton.visible = elapsed > 0.45
	return elapsed >= DURATION
