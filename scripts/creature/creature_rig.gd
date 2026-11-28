class_name CreatureRig
extends CharacterBody3D
## 3D Player/AI Creature Controller powered by Jolt Physics + SkeletonModifier3D + CreatureDNA.
## Uses real NoiseTexture2D PBR normal/roughness maps across torso and sculpted anatomical parts.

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
	_apply_skin_shader()
	_rebuild_skeleton_and_parts()


func _apply_skin_shader() -> void:
	if torso_mesh == null or active_dna == null:
		return
	var mat := torso_mesh.get_active_material(0)
	if mat is ShaderMaterial:
		var sm := mat.duplicate() as ShaderMaterial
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

	var seg_count := clampi(active_dna.spine_segment_count, 3, 6)
	var step_z := 0.45 * active_dna.spine_length_scale
	var parent_idx := -1
	for i in range(seg_count):
		var idx := skeleton.add_bone("spine_%d" % i)
		if parent_idx >= 0:
			skeleton.set_bone_parent(idx, parent_idx)
		var t := float(i) / maxf(1.0, float(seg_count - 1))
		var arch_y := sin(t * PI) * active_dna.spine_arch
		var z_off := -step_z if i > 0 else (step_z * float(seg_count - 1) * 0.5)
		skeleton.set_bone_rest(idx, Transform3D(Basis.IDENTITY, Vector3(0.0, arch_y, z_off)))
		parent_idx = idx

	if torso_mesh:
		torso_mesh.scale = Vector3(1.0, active_dna.spine_length_scale, 1.0)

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

		var part_node := _build_part_mesh(p, skin_mat)
		var off: Array = p.get("offset", [0.0, 0.0, 0.0])
		var rot: Array = p.get("rot_deg", [0.0, 0.0, 0.0])
		var scl := clampf(float(p.get("scale", 1.0)), 0.4, 2.2)
		part_node.position = Vector3(float(off[0]), float(off[1]), float(off[2]))
		part_node.rotation_degrees = Vector3(float(rot[0]), float(rot[1]), float(rot[2]))
		part_node.scale = Vector3.ONE * scl
		attachment.add_child(part_node)


func _build_part_mesh(p: Dictionary, skin_mat: Material) -> Node3D:
	var holder := Node3D.new()
	var pid: String = str(p.get("part_id", "fin"))
	var side: int = int(p.get("side", 1))
	if side == 0:
		side = 1

	var mi := MeshInstance3D.new()
	if pid == "fin":
		var prism := PrismMesh.new()
		prism.size = Vector3(0.55, 0.12, 0.42)
		mi.mesh = prism
		mi.rotation_degrees = Vector3(0.0, 20.0 * side, 0.0)
		mi.material_override = skin_mat
	elif pid == "limb":
		var cap := CapsuleMesh.new()
		cap.radius = 0.08
		cap.height = 0.72
		mi.mesh = cap
		mi.position = Vector3(0.12 * side, -0.26, 0.0)
		mi.rotation_degrees = Vector3(0.0, 0.0, -24.0 * side)
		mi.material_override = PBRTextureFactory.make_pbr_standard_material(
			"bone_limb", Color("#b89c68"), Color("#f5e1b5"), 0.07, 0.45, 0.72, 6.0
		)
	elif pid == "mandible":
		var cone := CylinderMesh.new()
		cone.top_radius = 0.01
		cone.bottom_radius = 0.11
		cone.height = 0.48
		mi.mesh = cone
		mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		mi.position = Vector3(0.0, 0.0, 0.22)
		mi.material_override = PBRTextureFactory.make_pbr_standard_material(
			"mandible_chitin", Color("#7f1d1d"), Color("#e11d48"), 0.08, 0.25, 0.55, 7.0, FastNoiseLite.TYPE_CELLULAR
		)
	elif pid == "siphon":
		var torus := TorusMesh.new()
		torus.inner_radius = 0.06
		torus.outer_radius = 0.14
		mi.mesh = torus
		mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		var mat := PBRTextureFactory.make_pbr_standard_material(
			"siphon_org", Color("#6b21a8"), Color("#c084fc"), 0.09, 0.2, 0.45, 5.0
		)
		mat.emission_enabled = true
		mat.emission = Color("#a855f7")
		mat.emission_energy_multiplier = 0.9
		mi.material_override = mat
	elif pid == "eye":
		var sph := SphereMesh.new()
		sph.radius = 0.12
		sph.height = 0.24
		mi.mesh = sph
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("#f8fafc")
		mat.roughness = 0.06
		mat.clearcoat_enabled = true
		mi.material_override = mat
		var pupil := MeshInstance3D.new()
		var p_sph := SphereMesh.new()
		p_sph.radius = 0.06
		p_sph.height = 0.12
		pupil.mesh = p_sph
		pupil.position = Vector3(0.0, 0.0, 0.085)
		var p_mat := StandardMaterial3D.new()
		p_mat.albedo_color = Color("#020617")
		p_mat.roughness = 0.05
		pupil.material_override = p_mat
		holder.add_child(pupil)
	elif pid == "plate":
		var ridge := PrismMesh.new()
		ridge.size = Vector3(0.18, 0.44, 0.36)
		mi.mesh = ridge
		mi.position = Vector3(0.0, 0.18, 0.0)
		mi.material_override = PBRTextureFactory.make_pbr_standard_material(
			"dorsal_plate", Color("#78350f"), Color("#f59e0b"), 0.06, 0.4, 0.7, 9.0, FastNoiseLite.TYPE_CELLULAR
		)

	holder.add_child(mi)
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
