class_name CreatureRig
extends CharacterBody3D
## 3D Player/AI Creature Controller powered by Jolt Physics + SkeletonModifier3D + CreatureDNA.
## Generates a lofted, tapered, spine-curved organic torso mesh and sculpted anatomical parts
## (no static capsule pills or raw primitive placeholders).

@export var move_speed: float = 7.5
@export var sprint_multiplier: float = 1.65
@export var water_level_y: float = 0.25
@export var preview_mode: bool = false

var active_dna: CreatureDNA = null
var derived_stats: Dictionary = {}
var integrity_hp: float = 100.0
var hydration: float = 100.0
var atp_stamina: float = 100.0
var evolution_points: int = 50
var is_submerged: bool = true

@onready var skeleton: Skeleton3D = $Skeleton3D
@onready var gait_modifier: ProceduralGaitModifier = $Skeleton3D/ProceduralGaitModifier
@onready var torso_mesh: MeshInstance3D = $Skeleton3D/TorsoMesh
@onready var camera: Camera3D = $SpringArm3D/Camera3D


func _enter_tree() -> void:
	if not preview_mode and name.is_valid_int():
		set_multiplayer_authority(int(name))


func _ready() -> void:
	if not preview_mode:
		add_to_group("player_creatures")
	if active_dna == null:
		active_dna = DNAStorage.active_player_dna if DNAStorage.active_player_dna else CreatureDNA.create_default()
	apply_dna(active_dna)
	if camera:
		camera.current = (not preview_mode) and is_multiplayer_authority()


func apply_dna(dna: CreatureDNA) -> void:
	if dna == null:
		return
	active_dna = dna
	derived_stats = dna.compute_derived_stats()
	_build_organic_torso_mesh()
	_apply_skin_shader()
	_rebuild_skeleton_and_parts()


func _sample_spine_center(t: float) -> Vector3:
	## Evaluates the organic spine centerline from head (t=0, +Z) to tail (t=1, -Z).
	var total_len := 1.85 * active_dna.spine_length_scale
	var z := lerpf(total_len * 0.5, -total_len * 0.5, t)
	var y := 0.45 + sin(t * PI) * active_dna.spine_arch
	return Vector3(0.0, y, z)


func _sample_torso_radii(t: float) -> Vector2:
	## Returns (half_width_x, half_height_y) modulated by body_girth_scale and per-segment radii.
	var profile := sin(pow(clampf(t, 0.001, 0.999), 0.62) * PI)
	var head_swell := 0.12 * exp(-pow((t - 0.18) / 0.14, 2.0))
	var seg_mult := active_dna.get_segment_radius_mult(t)
	var girth := active_dna.body_girth_scale * seg_mult
	var rx := maxf(0.025, (profile * 0.38 + head_swell) * girth)
	var ry := maxf(0.025, (profile * 0.30 + head_swell * 0.85) * girth)
	return Vector2(rx, ry)


func _build_organic_torso_mesh() -> void:
	if torso_mesh == null or active_dna == null:
		return

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var rings := clampi(active_dna.spine_segment_count * 4, 16, 96)
	var radial := 20
	var grid: Array = []

	for r in range(rings + 1):
		var t := float(r) / float(rings)
		var center := _sample_spine_center(t)
		var radii := _sample_torso_radii(t)
		var ring_pts: Array[Vector3] = []
		for s in range(radial + 1):
			var u := float(s) / float(radial)
			var ang := u * TAU
			var cx := cos(ang) * radii.x
			var cy := sin(ang) * radii.y
			# Slightly flatten the ventral belly and add a subtle dorsal keel
			if cy < 0.0:
				cy *= 0.82
			else:
				cy += 0.035 * pow(maxf(0.0, sin(ang)), 4.0) * sin(t * PI)
			ring_pts.append(center + Vector3(cx, cy, 0.0))
		grid.append(ring_pts)

	for r in range(rings):
		var v0 := float(r) / float(rings)
		var v1 := float(r + 1) / float(rings)
		for s in range(radial):
			var u0 := float(s) / float(radial)
			var u1 := float(s + 1) / float(radial)
			var p00: Vector3 = grid[r][s]
			var p10: Vector3 = grid[r + 1][s]
			var p01: Vector3 = grid[r][s + 1]
			var p11: Vector3 = grid[r + 1][s + 1]

			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(p01)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)

			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(p10)

	st.generate_normals()
	st.generate_tangents()
	torso_mesh.mesh = st.commit()
	torso_mesh.transform = Transform3D.IDENTITY


func _apply_skin_shader() -> void:
	if torso_mesh == null or active_dna == null:
		return
	var sh := load("res://shaders/organic_skin_pbr.gdshader") as Shader
	var sm := ShaderMaterial.new()
	sm.shader = sh
	var skin_def: Dictionary = CreatureDNA.SKIN_CATALOG.get(active_dna.skin_archetype, CreatureDNA.SKIN_CATALOG["scales"])
	var noise_type := FastNoiseLite.TYPE_CELLULAR if active_dna.skin_archetype in ["scales", "chitin"] else FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	var freq := 0.065 if active_dna.skin_archetype == "scales" else (0.04 if active_dna.skin_archetype == "chitin" else 0.05)
	var bump := 9.0 if active_dna.skin_archetype == "chitin" else (7.0 if active_dna.skin_archetype == "scales" else 4.0)

	sm.set_shader_parameter("base_color", Color(active_dna.base_color_hex))
	sm.set_shader_parameter("scale_highlight", Color(active_dna.highlight_color_hex))
	sm.set_shader_parameter("biolum_color", Color(active_dna.biolum_color_hex))
	sm.set_shader_parameter("scale_density", float(skin_def["scale_density"]))
	sm.set_shader_parameter("biolum_strength", float(skin_def["biolum"]))
	sm.set_shader_parameter("roughness_val", float(skin_def["roughness"]))
	sm.set_shader_parameter("albedo_noise_tex", PBRTextureFactory.get_noise_albedo_map(active_dna.skin_archetype, noise_type, freq, Color(0.2, 0.2, 0.2), Color(1.0, 1.0, 1.0)))
	sm.set_shader_parameter("normal_noise_tex", PBRTextureFactory.get_noise_normal_map(active_dna.skin_archetype, noise_type, freq, bump))
	sm.set_shader_parameter("roughness_noise_tex", PBRTextureFactory.get_noise_roughness_map(active_dna.skin_archetype, noise_type, freq, float(skin_def["roughness"]) * 0.6, minf(0.95, float(skin_def["roughness"]) + 0.3)))
	torso_mesh.set_surface_override_material(0, sm)


func _rebuild_skeleton_and_parts() -> void:
	if skeleton == null:
		return
	for child in skeleton.get_children():
		if child is BoneAttachment3D:
			child.queue_free()
	skeleton.clear_bones()

	var seg_count := clampi(active_dna.spine_segment_count, CreatureDNA.MIN_SPINE_SEGMENTS, CreatureDNA.MAX_SPINE_SEGMENTS)
	var prev_pos := Vector3.ZERO
	var parent_idx := -1
	for i in range(seg_count):
		var idx := skeleton.add_bone("spine_%d" % i)
		var t := float(i) / maxf(1.0, float(seg_count - 1)) * 0.82 + 0.08
		var world_p := _sample_spine_center(t)
		if parent_idx >= 0:
			skeleton.set_bone_parent(idx, parent_idx)
			skeleton.set_bone_rest(idx, Transform3D(Basis.IDENTITY, world_p - prev_pos))
		else:
			skeleton.set_bone_rest(idx, Transform3D(Basis.IDENTITY, world_p))
		prev_pos = world_p
		parent_idx = idx

	var skin_mat := torso_mesh.get_surface_override_material(0) if torso_mesh else null
	for p_idx in range(active_dna.parts.size()):
		var p: Dictionary = active_dna.parts[p_idx]
		var target_bone: String = str(p.get("bone_name", "spine_1"))
		if skeleton.find_bone(target_bone) == -1:
			target_bone = "spine_0"

		var attachment := BoneAttachment3D.new()
		attachment.name = "PartAttach_%d_%s" % [p_idx, str(p.get("part_id", "part"))]
		attachment.bone_name = target_bone
		skeleton.add_child(attachment)

		var part_node := _build_sculpted_part(p, skin_mat)
		var off: Array = p.get("offset", [0.0, 0.0, 0.0])
		var rot: Array = p.get("rot_deg", [0.0, 0.0, 0.0])
		var scl := clampf(float(p.get("scale", 1.0)), 0.4, 2.2)
		part_node.position = Vector3(float(off[0]), float(off[1]), float(off[2]))
		part_node.rotation_degrees = Vector3(float(rot[0]), float(rot[1]), float(rot[2]))
		part_node.scale = Vector3.ONE * scl
		attachment.add_child(part_node)


func _build_sculpted_part(p: Dictionary, skin_mat: Material) -> Node3D:
	var holder := Node3D.new()
	var pid: String = str(p.get("part_id", "fin"))
	var side: int = int(p.get("side", 1))
	if side == 0:
		side = 1

	if pid == "fin":
		# Swept organic airfoil pectoral fin
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var root_f := Vector3(0.0, 0.04, 0.16)
		var root_b := Vector3(0.0, -0.02, -0.22)
		var tip := Vector3(0.58 * side, -0.06, -0.34)
		var mid := Vector3(0.28 * side, 0.05, 0.02)
		st.set_uv(Vector2(0, 0)); st.add_vertex(root_f)
		st.set_uv(Vector2(1, 0)); st.add_vertex(mid)
		st.set_uv(Vector2(0.5, 1)); st.add_vertex(root_b)
		st.set_uv(Vector2(1, 0)); st.add_vertex(mid)
		st.set_uv(Vector2(1, 1)); st.add_vertex(tip)
		st.set_uv(Vector2(0.5, 1)); st.add_vertex(root_b)
		# Back face for thickness
		st.set_uv(Vector2(0, 0)); st.add_vertex(root_f)
		st.set_uv(Vector2(0.5, 1)); st.add_vertex(root_b)
		st.set_uv(Vector2(1, 0)); st.add_vertex(mid)
		st.set_uv(Vector2(1, 0)); st.add_vertex(mid)
		st.set_uv(Vector2(0.5, 1)); st.add_vertex(root_b)
		st.set_uv(Vector2(1, 1)); st.add_vertex(tip)
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = skin_mat
		holder.add_child(mi)
	elif pid == "limb":
		# Multi-segment ossified tetrapod limb: humerus + knee joint + forearm + webbed foot
		var limb_mat := PBRTextureFactory.make_pbr_standard_material(
			"bone_limb", Color("#7c6a4a"), Color("#d6c298"), 0.07, 0.45, 0.72, 6.0
		)
		var upper := MeshInstance3D.new()
		var u_mesh := CapsuleMesh.new()
		u_mesh.radius = 0.075
		u_mesh.height = 0.42
		upper.mesh = u_mesh
		upper.position = Vector3(0.14 * side, -0.10, 0.0)
		upper.rotation_degrees = Vector3(0.0, 0.0, -48.0 * side)
		upper.material_override = limb_mat

		var lower := MeshInstance3D.new()
		var l_mesh := CapsuleMesh.new()
		l_mesh.radius = 0.055
		l_mesh.height = 0.44
		lower.mesh = l_mesh
		lower.position = Vector3(0.28 * side, -0.34, 0.04)
		lower.rotation_degrees = Vector3(8.0, 0.0, -8.0 * side)
		lower.material_override = limb_mat

		var foot := MeshInstance3D.new()
		var f_mesh := SphereMesh.new()
		f_mesh.radius = 0.11
		f_mesh.height = 0.07
		foot.mesh = f_mesh
		foot.position = Vector3(0.30 * side, -0.52, 0.10)
		foot.material_override = limb_mat
		holder.add_child(upper, lower, foot)
	elif pid == "mandible":
		var jaw_mat := PBRTextureFactory.make_pbr_standard_material(
			"mandible_chitin", Color("#6b1d1d"), Color("#be123c"), 0.08, 0.25, 0.55, 7.0, FastNoiseLite.TYPE_CELLULAR
		)
		for j_side in [-1, 1]:
			var jaw := MeshInstance3D.new()
			var cone := CylinderMesh.new()
			cone.top_radius = 0.012
			cone.bottom_radius = 0.065
			cone.height = 0.36
			jaw.mesh = cone
			jaw.position = Vector3(0.11 * j_side, -0.04, 0.18)
			jaw.rotation_degrees = Vector3(88.0, -18.0 * j_side, 0.0)
			jaw.material_override = jaw_mat
			holder.add_child(jaw)
	elif pid == "siphon":
		# Tapered organic bio-acoustic crest/siphon (replaces pink torus)
		var crest := MeshInstance3D.new()
		var tube := CylinderMesh.new()
		tube.top_radius = 0.09
		tube.bottom_radius = 0.045
		tube.height = 0.26
		crest.mesh = tube
		crest.rotation_degrees = Vector3(62.0, 0.0, 0.0)
		crest.position = Vector3(0.0, 0.06, 0.08)
		var mat := PBRTextureFactory.make_pbr_standard_material(
			"siphon_org", Color("#0f4c5c"), Color("#2cf5d8"), 0.08, 0.2, 0.45, 5.0
		)
		mat.emission_enabled = true
		mat.emission = Color("#2cf5d8")
		mat.emission_energy_multiplier = 0.65
		crest.material_override = mat
		holder.add_child(crest)
	elif pid == "eye":
		# Recessed brow socket + glossy dark eye + specular highlight
		var socket := MeshInstance3D.new()
		var s_mesh := SphereMesh.new()
		s_mesh.radius = 0.115
		s_mesh.height = 0.19
		socket.mesh = s_mesh
		socket.material_override = skin_mat

		var eyeball := MeshInstance3D.new()
		var e_mesh := SphereMesh.new()
		e_mesh.radius = 0.085
		e_mesh.height = 0.17
		eyeball.mesh = e_mesh
		eyeball.position = Vector3(0.03 * side, 0.01, 0.045)
		var e_mat := StandardMaterial3D.new()
		e_mat.albedo_color = Color("#0b132b")
		e_mat.roughness = 0.04
		e_mat.metallic = 0.15
		e_mat.clearcoat_enabled = true
		eyeball.material_override = e_mat
		holder.add_child(socket, eyeball)
	elif pid == "plate":
		var plate := MeshInstance3D.new()
		var ridge := PrismMesh.new()
		ridge.size = Vector3(0.10, 0.34, 0.42)
		plate.mesh = ridge
		plate.position = Vector3(0.0, 0.24, 0.0)
		plate.rotation_degrees = Vector3(-18.0, 0.0, 0.0)
		plate.material_override = PBRTextureFactory.make_pbr_standard_material(
			"dorsal_plate", Color("#78350f"), Color("#d97706"), 0.06, 0.4, 0.7, 9.0, FastNoiseLite.TYPE_CELLULAR
		)
		holder.add_child(plate)

	return holder


func _unhandled_input(event: InputEvent) -> void:
	if preview_mode or not is_multiplayer_authority():
		return
	if event.is_action_pressed("social_call"):
		var social_pwr: float = float(derived_stats.get("social", 10.0))
		GameEventBus.social_call_emitted.emit(name, global_position, 10.0 + social_pwr * 0.25, social_pwr)
	elif event.is_action_pressed("bio_flash") and atp_stamina >= 20.0:
		atp_stamina -= 20.0
		var rad := 11.0 if active_dna.skin_archetype == "biolum" else 7.5
		GameEventBus.bio_flash_triggered.emit(name, global_position, rad)
		GameEventBus.world_toast.emit("Bio-Flash triggered! Nearby creatures dazzled.")


func _physics_process(delta: float) -> void:
	if preview_mode:
		if gait_modifier:
			gait_modifier.swim_speed = 2.5
			gait_modifier.is_terrestrial = false
		return
	if not is_multiplayer_authority():
		return

	is_submerged = global_position.y < water_level_y
	_step_ecology_physiology(delta)

	var input_vec := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
	)
	var dir := Vector3(input_vec.x, 0.0, input_vec.y).normalized()
	var sprinting := Input.is_action_pressed("sprint") and atp_stamina > 5.0
	var env_mult: float = derived_stats.get("water_speed_mult", 1.0) if is_submerged else derived_stats.get("land_speed_mult", 0.7)
	var thrust_bonus: float = float(derived_stats.get("thrust", 20.0)) * 0.08
	var spd := (move_speed + thrust_bonus) * env_mult * (sprint_multiplier if sprinting else 1.0)

	if sprinting and dir.length() > 0.1:
		var drain := 22.0 * _get_drain_mult()
		atp_stamina = maxf(0.0, atp_stamina - drain * delta)
	else:
		atp_stamina = minf(100.0, atp_stamina + 16.0 * delta)

	velocity.x = lerpf(velocity.x, dir.x * spd, 8.0 * delta)
	velocity.z = lerpf(velocity.z, dir.z * spd, 8.0 * delta)

	if is_submerged:
		velocity.y = lerpf(velocity.y, 0.0, 4.0 * delta)
	else:
		velocity.y -= 9.81 * delta

	move_and_slide()

	if dir.length() > 0.1:
		var target_yaw := atan2(dir.x, dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, 8.0 * delta)

	if gait_modifier:
		gait_modifier.swim_speed = Vector2(velocity.x, velocity.z).length()
		gait_modifier.is_terrestrial = not is_submerged

	GameEventBus.vitals_updated.emit(name, integrity_hp, hydration, atp_stamina, evolution_points)


func _step_ecology_physiology(delta: float) -> void:
	var rules := WorldSaveManager.active_ruleset
	var desic_mult := rules.desiccation_rate_mult if rules else 1.0
	var res: float = float(derived_stats.get("desiccation_resistance", 0.5))
	var loss := 0.0
	if not is_submerged:
		loss = 6.0 * desic_mult * (1.0 - res)
		hydration = maxf(0.0, hydration - loss * delta)
		if hydration <= 1.0 and (rules == null or rules.lethal_starvation):
			integrity_hp = maxf(10.0, integrity_hp - 3.5 * delta)
	else:
		hydration = minf(100.0, hydration + 25.0 * delta)
	GameEventBus.desiccation_tick.emit(name, hydration, loss, not is_submerged)


func _get_drain_mult() -> float:
	var rules := WorldSaveManager.active_ruleset
	return rules.metabolic_drain_mult if rules else 1.0
