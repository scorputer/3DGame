class_name HydrothermalGeyser
extends Area3D
## Track 3 (Game Interactions): Slingshot Hydrothermal Geyser Toy.
## Cycles DORMANT -> TELEGRAPHING -> ERUPTING -> COOLDOWN, launching creatures
## upward & forward toward the shoreline while recharging ATP stamina.
## Uses a sculpted craggy volcanic chimney and an animated volumetric plume shader + GPU bubbles.

signal animal_launched(animal: AICreatureAgent)

enum Phase { DORMANT, TELEGRAPHING, ERUPTING, COOLDOWN }

@export var telegraph_sec: float = 2.0
@export var erupt_sec: float = 3.2
@export var cooldown_sec: float = 3.5
@export var launch_impulse: Vector3 = Vector3(11.0, 13.5, 0.0)
@export var phase_offset: float = 0.0

@export var vent_id := "vent"
var _warned: Dictionary = {}
var _witnesses: Dictionary = {}
var _launched_this_cycle: Dictionary = {}
var _last_phase := Phase.DORMANT
var _warning_sound: AudioStreamPlayer3D

var _timer: float = 0.0
var _vent_light: OmniLight3D
var _plume_mesh: MeshInstance3D = null
var _plume_mat: ShaderMaterial = null
var _bubbles: GPUParticles3D = null
var _launch_cooldowns: Dictionary = {}


func _ready() -> void:
	_timer = phase_offset
	_build_visuals_and_collider()
	_vent_light = OmniLight3D.new()
	_vent_light.position.y = 1.75
	_vent_light.omni_range = 6.5
	add_child(_vent_light)
	_warning_sound = AudioStreamPlayer3D.new()
	_warning_sound.stream = _make_warning_sound()
	_warning_sound.max_distance = 14.0
	_warning_sound.unit_size = 3.0
	_warning_sound.volume_db = -10.0
	add_child(_warning_sound)


func _make_warning_sound() -> AudioStreamWAV:
	# A rising, pulsing rumble. Bake it once so pitch follows the plume timer.
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 11025
	var samples := maxi(1, roundi(stream.mix_rate * telegraph_sec))
	var data := PackedByteArray()
	data.resize(samples * 2)
	var phase := 0.0
	for i in range(samples):
		var t := float(i) / samples
		phase += TAU * lerpf(95.0, 260.0, t) / stream.mix_rate
		var pulse := 0.6 + 0.4 * sin(TAU * (3.0 * t + 4.0 * t * t))
		var envelope := smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.95, 1.0, t))
		data.encode_s16(i * 2, roundi(12000.0 * envelope * pulse * sin(phase)))
	stream.data = data
	return stream


func _build_chimney_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var rings := 10
	var radial := 18
	var grid: Array = []

	for r in range(rings):
		var v := float(r) / float(rings - 1)
		var y := v * 1.65 - 0.15
		var base_rad := lerpf(1.32, 0.50, pow(v, 0.72))
		var ring: Array[Vector3] = []
		for s in range(radial + 1):
			var ang := float(s) / float(radial) * TAU
			var ridge := 1.0 + 0.18 * sin(ang * 5.0 + v * 2.2) + 0.10 * cos(ang * 3.0 - v * 3.1)
			var rim_jag := 0.12 * sin(ang * 7.0) * pow(v, 3.0)
			var rad := base_rad * ridge
			ring.append(Vector3(cos(ang) * rad, y + rim_jag, sin(ang) * rad))
		grid.append(ring)

	for r in range(rings - 1):
		var v0 := float(r) / float(rings - 1)
		var v1 := float(r + 1) / float(rings - 1)
		var c0 := Color(0.18, 0.16, 0.15).lerp(Color(0.32, 0.24, 0.19), v0)
		var c1 := Color(0.18, 0.16, 0.15).lerp(Color(0.36, 0.26, 0.20), v1)
		for s in range(radial):
			var u0 := float(s) / float(radial)
			var u1 := float(s + 1) / float(radial)
			st.set_color(c0); st.set_uv(Vector2(u0, v0)); st.add_vertex(grid[r][s])
			st.set_color(c0); st.set_uv(Vector2(u1, v0)); st.add_vertex(grid[r][s + 1])
			st.set_color(c1); st.set_uv(Vector2(u1, v1)); st.add_vertex(grid[r + 1][s + 1])

			st.set_color(c0); st.set_uv(Vector2(u0, v0)); st.add_vertex(grid[r][s])
			st.set_color(c1); st.set_uv(Vector2(u1, v1)); st.add_vertex(grid[r + 1][s + 1])
			st.set_color(c1); st.set_uv(Vector2(u0, v1)); st.add_vertex(grid[r + 1][s])

	# Inner sunken glowing magma/vent throat
	var throat_center := Vector3(0.0, 1.05, 0.0)
	var glow_col := Color(0.95, 0.42, 0.08)
	for s in range(radial):
		st.set_color(glow_col); st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(grid[rings - 1][s])
		st.set_color(glow_col); st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(grid[rings - 1][s + 1])
		st.set_color(glow_col); st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(throat_center)

	st.generate_normals()
	st.generate_tangents()
	return st.commit()


func _build_plume_shader_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;
uniform vec4 plume_color : source_color = vec4(0.95, 0.50, 0.16, 0.30);
void fragment() {
	float v_fade = smoothstep(0.0, 0.22, UV.y) * smoothstep(1.0, 0.25, UV.y);
	float fres = pow(abs(dot(NORMAL, VIEW)), 3.2);
	float turb = sin(UV.x * 25.13 + TIME * 4.5 + UV.y * 8.0) * cos(UV.y * 16.0 - TIME * 7.5);
	float streaks = smoothstep(-0.25, 0.70, turb * 0.5 + 0.45);
	ALBEDO = plume_color.rgb * (0.75 + streaks * 0.50);
	ALPHA = plume_color.a * v_fade * fres * (0.35 + 0.65 * streaks);
}"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("plume_color", Color(0.95, 0.50, 0.16, 0.30))
	return sm


func _build_visuals_and_collider() -> void:
	var chimney := MeshInstance3D.new()
	chimney.mesh = _build_chimney_mesh()
	var cmat := PBRTextureFactory.make_pbr_standard_material(
		"geyser_basalt", Color("#4a423b"), Color("#8a7868"), 0.07, 0.62, 0.94, 12.0, FastNoiseLite.TYPE_CELLULAR
	)
	cmat.vertex_color_use_as_albedo = true
	chimney.material_override = cmat
	add_child(chimney)

	# Softly dissolved thermal shimmer column inside the water column
	_plume_mesh = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.85
	cyl.bottom_radius = 0.28
	cyl.height = 2.6
	cyl.cap_top = false
	cyl.cap_bottom = false
	_plume_mesh.mesh = cyl
	_plume_mesh.position.y = 2.15
	_plume_mat = _build_plume_shader_material()
	_plume_mesh.material_override = _plume_mat
	add_child(_plume_mesh)

	# Rising hydrothermal bubble particles
	_bubbles = GPUParticles3D.new()
	_bubbles.amount = 36
	_bubbles.lifetime = 1.6
	_bubbles.position.y = 1.15
	var pmat := ParticleProcessMaterial.new()
	pmat.direction = Vector3(0.0, 1.0, 0.0)
	pmat.spread = 18.0
	pmat.initial_velocity_min = 2.6
	pmat.initial_velocity_max = 4.4
	pmat.gravity = Vector3(0.0, 0.4, 0.0)
	pmat.scale_min = 0.10
	pmat.scale_max = 0.24
	_bubbles.process_material = pmat
	var b_mesh := SphereMesh.new()
	b_mesh.radius = 0.25
	b_mesh.height = 0.50
	var b_mat := StandardMaterial3D.new()
	b_mat.albedo_color = Color(0.65, 0.95, 1.0, 0.7)
	b_mat.emission_enabled = true
	b_mat.emission = Color(0.25, 0.88, 0.95)
	b_mat.emission_energy_multiplier = 0.8
	b_mesh.material = b_mat
	_bubbles.draw_pass_1 = b_mesh
	add_child(_bubbles)

	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 1.75
	shape.height = 7.5
	col.shape = shape
	col.position.y = 4.0
	add_child(col)


func current_phase() -> Phase:
	var total := telegraph_sec + erupt_sec + cooldown_sec
	var t := fmod(_timer, total)
	if t < telegraph_sec:
		return Phase.TELEGRAPHING
	elif t < telegraph_sec + erupt_sec:
		return Phase.ERUPTING
	return Phase.COOLDOWN


func _physics_process(delta: float) -> void:
	_timer += delta
	for k in _launch_cooldowns.keys():
		_launch_cooldowns[k] = float(_launch_cooldowns[k]) - delta
		if _launch_cooldowns[k] <= 0.0:
			_launch_cooldowns.erase(k)

	var p := current_phase()
	var elapsed := fmod(_timer, telegraph_sec + erupt_sec + cooldown_sec)
	if p != _last_phase:
		if p == Phase.TELEGRAPHING:
			_warned.clear()
			_launched_this_cycle.clear()
			_witnesses.clear()
			_warning_sound.play(elapsed)
		elif p == Phase.ERUPTING:
			_finish_observations()
		_last_phase = p
	if p == Phase.TELEGRAPHING:
		_watch_warning()
	if _plume_mesh and _plume_mat:
		if p == Phase.TELEGRAPHING:
			_plume_mesh.visible = true
			var buildup := clampf(elapsed / telegraph_sec, 0.0, 1.0)
			_vent_light.light_color = Color("#72e7ea")
			_vent_light.light_energy = lerpf(0.25, 1.7, buildup)
			var width := lerpf(0.82, 0.42, buildup)
			_plume_mesh.scale = Vector3(width, 0.45 + 0.58 * buildup, width)
			(_bubbles.process_material as ParticleProcessMaterial).spread = lerpf(24.0, 3.0, buildup)
			_plume_mesh.position.y = 1.70
			_plume_mat.set_shader_parameter("plume_color", Color(0.20, 0.88, 0.85, 0.26))
			if _bubbles:
				_bubbles.emitting = true
		elif p == Phase.ERUPTING:
			_vent_light.light_color = Color("#ffb171")
			_vent_light.light_energy = 2.1
			_plume_mesh.visible = true
			_plume_mesh.scale = Vector3(1.0, 1.0 + sin(_timer * 20.0) * 0.08, 1.0)
			_plume_mesh.position.y = 2.15
			_plume_mat.set_shader_parameter("plume_color", Color(0.95, 0.50, 0.16, 0.34))
			if _bubbles:
				_bubbles.emitting = true
		else:
			_vent_light.light_energy = 0.0
			_plume_mesh.visible = false
			if _bubbles:
				_bubbles.emitting = false

	if p != Phase.ERUPTING:
		return

	# Once the warning ends, keep learned animals clear of the still-active
	# column. Otherwise their forage target leads them straight back into it.
	var throat := global_position + Vector3.UP * 1.5
	for animal: AICreatureAgent in get_tree().get_nodes_in_group("shore_animals"):
		if not _launched_this_cycle.has(animal.get_instance_id()) and animal.vent_memory.has(vent_id) and animal.perceives(throat, 4.5):
			animal.retreat_from = self
			animal.retreat_seconds = 0.45
	for body in get_overlapping_bodies():
		if body is AICreatureAgent and not _launched_this_cycle.has(body.get_instance_id()):
			body.velocity += launch_impulse
			body.launch_seconds = 0.8
			_launched_this_cycle[body.get_instance_id()] = true
			animal_launched.emit(body)
			if _warned.has(body.get_instance_id()):
				body.vent_memory[vent_id] = "experienced"
		elif body is CreatureRig and not body.driven_by_agent and not body.preview_mode:
			# Stationary planted legs can absorb the surge. Moving into the
			# column, or entering while swimming, still rides the slingshot.
			if body.braced:
				continue
			var bid := body.name
			if float(_launch_cooldowns.get(bid, 0.0)) <= 0.0:
				_launch_cooldowns[bid] = 1.2
				body.velocity += launch_impulse
				body.atp_stamina = minf(100.0, body.atp_stamina + 35.0)
				GameEventBus.geyser_launched.emit(bid, global_position, launch_impulse)

func _watch_warning() -> void:
	var throat := global_position + Vector3.UP * 1.5
	var observers: Array[AICreatureAgent] = []
	var demonstrators: Array[AICreatureAgent] = []
	for animal: AICreatureAgent in get_tree().get_nodes_in_group("shore_animals"):
		if not animal.perceives(throat, 7.5):
			continue
		_warned[animal.get_instance_id()] = true
		if animal.vent_memory.has(vent_id) and animal.global_position.distance_to(throat) < 4.5:
			animal.retreat_from = self
			animal.retreat_seconds = 0.45
			var away := animal.global_position - global_position
			away.y = 0.0
			if animal.state == AICreatureAgent.AIState.AVOID_VENT and animal.get_real_velocity().dot(away.normalized()) > 0.5:
				demonstrators.append(animal)
		elif not animal.vent_memory.has(vent_id):
			observers.append(animal)
	for observer in observers:
		for model in demonstrators:
			if observer.perceives(model.global_position + Vector3.UP * 0.75, 5.5, model):
				_witnesses[observer.get_instance_id()] = true
				break


func _finish_observations() -> void:
	var throat := global_position + Vector3.UP * 1.5
	for animal: AICreatureAgent in get_tree().get_nodes_in_group("shore_animals"):
		if _witnesses.has(animal.get_instance_id()) and animal.perceives(throat, 7.5):
			animal.vent_memory[vent_id] = "observed"

func _exit_tree() -> void:
	if _warning_sound:
		_warning_sound.stop()
		_warning_sound.stream = null
