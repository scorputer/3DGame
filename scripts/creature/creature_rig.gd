class_name CreatureRig
extends CharacterBody3D
## 3D Player/AI Creature Controller powered by Jolt Physics + SkeletonModifier3D + CreatureDNA.
## Generates a lofted, tapered, spine-curved organic torso mesh and sculpted anatomical parts
## (no static capsule pills or raw primitive placeholders).

signal powered_swim(seconds: float)

@export var move_speed: float = 7.5
@export var sprint_multiplier: float = 1.65
@export var water_level_y: float = 0.25
@export var preview_mode: bool = false
var preview_swim := false
## AI owners provide physics and input. Their limbs use this same visual rig.
var driven_by_agent := false
var braced := false
var previous_yaw := 0.0
var water_stroke := 0.0

const TouchNavigation := preload("res://scripts/core/touch_navigation.gd")
var touch_navigation: TouchNavigation
const WorldPointer := preload("res://scripts/creature/world_pointer.gd")
var pointer: WorldPointer
var _mouse_forward := false
const MOUSE_STEER_SENSITIVITY := 0.006
var mouse_steering := false
var _mouse_heading := 0.0
var _previous_mouse_mode := Input.MOUSE_MODE_VISIBLE
var _previous_arm_yaw := 0.0

const Sculpt := preload("res://scripts/creature/part_shapes.gd")
const Radial := preload("res://scripts/creature/radial_body.gd")
var _flexible: Array[Dictionary] = []
var _bend_lag := 0.0

const Framing := preload("res://scripts/creature/creature_framing.gd")
var framing := Framing.new()
var senses_heat := false
var remembered_vents := {}

var moving_parts: Array[Dictionary] = []
var belly_clearance := 0.0
var has_legs := false
var stride_scale := 1.0
var gait_phase := 0.0
# Without legs, the taper behind the torso is the tail.
const LEGLESS_TAIL_START := 0.68
const TAIL_MAX_SWAY := 0.20
const TAIL_PHASE_SPAN := 3.455752 # Match the skin shader.
var _tail_start := 1.0
var _tail_amplitude := 0.0
var _tail_span := 0.0
var _tail_mounts: Array[Dictionary] = []
var remote_previous := Vector3.ZERO

var active_dna: CreatureDNA = null
var derived_stats: Dictionary = {}
var integrity_hp: float = 100.0
var hydration: float = 100.0
var atp_stamina: float = 100.0
var evolution_points: int = 50
# Size is an individual's feeding history in the ocean. Sculpting never changes it.
const ADULT_NUTRITION := 72.0
var ocean_life := false
var nutrition := 0.0
var body_size := 1.0
var swim_height := 0.40
var depth_control := 0.0
var water_motion := Vector3.ZERO
var swimming_intent := Vector3.ZERO

var is_submerged: bool = true

@onready var skeleton: Skeleton3D = $Skeleton3D
@onready var torso_mesh: MeshInstance3D = $Skeleton3D/TorsoMesh
@onready var camera: Camera3D = $SpringArm3D/Camera3D


func _enter_tree() -> void:
	if not preview_mode and not driven_by_agent and name.is_valid_int():
		set_multiplayer_authority(int(name))


func _ready() -> void:
	if not preview_mode and not driven_by_agent:
		add_to_group("player_creatures")
	if active_dna == null:
		active_dna = DNAStorage.active_player_dna if DNAStorage.active_player_dna else CreatureDNA.create_default()
	apply_dna(active_dna)
	if ocean_life:
		_apply_ocean_size(_growth_scale())
	remote_previous = global_position
	previous_yaw = global_rotation.y
	if camera:
		camera.current = (not preview_mode and not driven_by_agent) and is_multiplayer_authority()
		if not preview_mode and not driven_by_agent and is_multiplayer_authority():
			pointer = WorldPointer.new()
			add_child(pointer)
			touch_navigation = TouchNavigation.new()
			touch_navigation.walking = true
			camera.add_child(touch_navigation)
			$SpringArm3D.add_excluded_object(get_rid())
			# A passing swimmer must not shove the camera through our own
			# torso. Only the camera ignores actors. Terrain still blocks it.
			for actor in get_tree().get_nodes_in_group("shore_animals") + get_tree().get_nodes_in_group("player_creatures"):
				_exclude_from_camera(actor)
			get_tree().node_added.connect(_exclude_from_camera)
			_frame_player()


func _exclude_from_camera(actor: Node) -> void:
	if actor == self or actor is not CharacterBody3D or actor.collision_layer == 0:
		return
	var arm := $SpringArm3D as SpringArm3D
	arm.add_excluded_object(actor.get_rid())
	actor.tree_exiting.connect(arm.remove_excluded_object.bind(actor.get_rid()), CONNECT_ONE_SHOT)


func consume_nutrients(amount: int) -> void:
	evolution_points += amount
	if ocean_life:
		nutrition = clampf(nutrition + amount, 0.0, ADULT_NUTRITION)


func _growth_scale() -> float:
	return lerpf(0.08, 0.48, clampf(nutrition / ADULT_NUTRITION, 0.0, 1.0))


func _apply_ocean_size(new_size: float) -> void:
	body_size = new_size
	skeleton.scale = Vector3.ONE * body_size
	var collider := $CollisionShape3D as CollisionShape3D
	collider.scale = Vector3.ONE * body_size
	collider.position.y = 0.45 * body_size
	camera.near = 0.015
	safe_margin = 0.0015


func _frame_player() -> void:
	var arm := $SpringArm3D as SpringArm3D
	var basis := arm.basis.orthonormalized()
	var wide := (2.8 + 4.0 * body_size) / body_size if ocean_life else 6.5
	var distance := lerpf(2.4, wide, smoothstep(20.0, 60.0, camera.fov))
	var slopes := Framing.slopes_for(camera, Vector2(0.84, 0.67))
	var eye := framing.camera_position(basis, slopes, distance) * body_size
	arm.spring_length = maxf(camera.near * 2.0, eye.dot(basis.z))
	arm.position = eye - basis.z * arm.spring_length


func apply_dna(dna: CreatureDNA) -> void:
	if dna == null:
		return
	active_dna = dna
	skeleton.scale = Vector3.ONE * body_size
	derived_stats = dna.compute_derived_stats()
	_build_organic_torso_mesh()
	_apply_skin_shader()
	_rebuild_skeleton_and_parts()
	senses_heat = dna.parts.any(func(p: Dictionary): return p.part_id == "thermal_pit")
	if not driven_by_agent and (preview_mode or is_multiplayer_authority()):
		framing.rebuild(self)
	var legs := moving_parts.filter(func(part: Dictionary) -> bool: return part.kind == "limb")
	has_legs = not legs.is_empty()
	stride_scale = 1.0
	if has_legs:
		var total := 0.0
		for leg in legs:
			total += sqrt((leg.node as Node3D).scale.y)
		stride_scale = total / legs.size()
	if dna.body_plan != "spine":
		belly_clearance = surface_point(1.0, 0.0).y
		return
	belly_clearance = INF
	for ring in range(33):
		belly_clearance = minf(belly_clearance, surface_point(ring / 32.0, -PI * 0.5).y)


func _sample_spine_center(t: float) -> Vector3:
	if active_dna.body_plan != "spine":
		return Radial.point(active_dna, 0.0, 0.0).lerp(Radial.point(active_dna, 1.0, 0.0), t)
	## Evaluates the organic spine centerline from head (t=0, +Z) to tail (t=1, -Z).
	var total_len := 1.85 * active_dna.spine_length_scale
	var z := lerpf(total_len * 0.5, -total_len * 0.5, t)
	var base_clearance: float = maxf(0.72, 0.42 + active_dna.body_girth_scale * 0.34)
	var y: float = maxf(0.28, base_clearance + sin(t * PI) * active_dna.spine_arch)
	var offset := active_dna.spine_offset(t)
	return Vector3(offset.x, y + offset.y, z + offset.z * total_len)


func _sample_torso_radii(t: float) -> Vector2:
	## Returns (half_width_x, half_height_y) modulated by body_girth_scale and per-segment radii.
	var profile := sin(pow(clampf(t, 0.001, 0.999), 0.62) * PI)
	var head_swell := 0.12 * exp(-pow((t - 0.18) / 0.14, 2.0))
	var seg_mult := active_dna.get_segment_radius_mult(t)
	var girth := active_dna.body_girth_scale * seg_mult
	var end_cap := sin(clampf(t, 0.0, 1.0) * PI)
	var rx := maxf(0.008, (profile * 0.38 + head_swell) * girth * maxf(0.15, end_cap))
	var ry := maxf(0.008, (profile * 0.30 + head_swell * 0.85) * girth * maxf(0.15, end_cap))
	return Vector2(rx, ry)


func surface_point(t: float, angle: float) -> Vector3:
	if active_dna.body_plan != "spine":
		return Radial.point(active_dna, t, angle)
	var radii := _sample_torso_radii(t)
	var height := sin(angle) * radii.y
	if height < 0.0:
		height *= 0.82
	else:
		height += 0.035 * pow(maxf(0.0, sin(angle)), 4.0) * sin(t * PI)
	return _sample_spine_center(t) + Vector3(cos(angle) * radii.x, height, 0)


func surface_coordinates(point: Vector3) -> Vector2:
	if active_dna.body_plan != "spine":
		return Radial.coordinates(active_dna, point)
	var length := 1.85 * active_dna.spine_length_scale
	var t := clampf(0.5 - point.z / length, 0.0, 1.0)
	if not active_dna.segment_offsets.is_empty():
		# Invert the same ordered longitudinal stations used to loft the mesh.
		var last := active_dna.spine_segment_count - 1
		var target := 0.5 - point.z / length
		var prior := -active_dna.segment_offset(0).z
		for i in range(1, last + 1):
			var next := float(i) / last - active_dna.segment_offset(i).z
			if target <= next or i == last:
				t = (i - 1 + clampf(inverse_lerp(prior, next, target), 0.0, 1.0)) / last
				break
			prior = next
	var delta := point - _sample_spine_center(t)
	var radii := _sample_torso_radii(t)
	var y := delta.y / (0.82 if delta.y < 0.0 else 1.0)
	var angle := atan2(y / radii.y, delta.x / radii.x)
	return Vector2(t, angle)


func _build_organic_torso_mesh() -> void:
	if torso_mesh == null or active_dna == null:
		return

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var rings := clampi(active_dna.spine_segment_count * 4, 16, 96)
	var radial := 20
	if active_dna.body_plan != "spine":
		rings = 24
		radial = active_dna.arm_count * 24 if active_dna.body_plan == "star" else 96
	var grid: Array = []

	for r in range(rings + 1):
		var t := float(r) / float(rings)
		var ring_pts: Array[Vector3] = []
		for sector in range(radial + 1):
			ring_pts.append(surface_point(t, TAU * sector / radial))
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
	if preview_mode:
		var old_rc := torso_mesh.get_node_or_null("SculptRaycastBody")
		if old_rc:
			torso_mesh.remove_child(old_rc)
			old_rc.queue_free()
		if preview_swim:
			return
		var rc_body := StaticBody3D.new()
		rc_body.name = "SculptRaycastBody"
		rc_body.collision_layer = 32768 # Layer 16 reserved for 3D Sculpting Lab raycast
		rc_body.collision_mask = 0
		var rc_col := CollisionShape3D.new()
		rc_col.shape = torso_mesh.mesh.create_trimesh_shape()
		rc_body.add_child(rc_col)
		torso_mesh.add_child(rc_body)


func _apply_skin_shader() -> void:
	if torso_mesh == null or active_dna == null:
		return
	torso_mesh.set_surface_override_material(0, skin_material(active_dna))


static func skin_material(dna: CreatureDNA) -> ShaderMaterial:
	var sh := load("res://shaders/organic_skin_pbr.gdshader") as Shader
	var sm := ShaderMaterial.new()
	sm.shader = sh
	var skin_def: Dictionary = CreatureDNA.SKIN_CATALOG.get(dna.skin_archetype, CreatureDNA.SKIN_CATALOG["scales"])
	var noise_type := FastNoiseLite.TYPE_CELLULAR if dna.skin_archetype in ["scales", "chitin"] else FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	var freq := 0.065 if dna.skin_archetype == "scales" else (0.04 if dna.skin_archetype == "chitin" else 0.05)
	var bump := 9.0 if dna.skin_archetype == "chitin" else (7.0 if dna.skin_archetype == "scales" else 4.0)

	sm.set_shader_parameter("disc_skin", dna.body_plan == "star")
	sm.set_shader_parameter("skin_mode", int(skin_def.get("skin_mode", 1)))
	sm.set_shader_parameter("base_color", Color(dna.base_color_hex))
	sm.set_shader_parameter("scale_highlight", Color(dna.highlight_color_hex))
	sm.set_shader_parameter("biolum_color", Color(dna.biolum_color_hex))
	sm.set_shader_parameter("scale_density", float(float(skin_def.get("scale_density", 16.0))))
	sm.set_shader_parameter("biolum_strength", float(float(skin_def.get("biolum", 0.3))))
	sm.set_shader_parameter("roughness_val", float(float(skin_def.get("roughness", 0.35))))
	sm.set_shader_parameter("albedo_noise_tex", PBRTextureFactory.get_noise_albedo_map(dna.skin_archetype, noise_type, freq, Color(0.2, 0.2, 0.2), Color(1.0, 1.0, 1.0)))
	sm.set_shader_parameter("normal_noise_tex", PBRTextureFactory.get_noise_normal_map(dna.skin_archetype, noise_type, freq, bump))
	sm.set_shader_parameter("roughness_noise_tex", PBRTextureFactory.get_noise_roughness_map(dna.skin_archetype, noise_type, freq, float(float(skin_def.get("roughness", 0.35))) * 0.6, minf(0.95, float(float(skin_def.get("roughness", 0.35))) + 0.3)))
	return sm


func _snap_to_torso_surface(b_t: float, raw_off: Vector3, pid: String, p_side: int) -> Dictionary:
	var eff_t := b_t
	if pid == "mandible":
		eff_t = maxf(b_t, 0.10)
	var surf_r := _sample_torso_radii(eff_t)
	var rx := maxf(0.03, surf_r.x)
	var ry := maxf(0.03, surf_r.y)
	var side_f := float(p_side if p_side != 0 else 1)

	var has_custom_xy := (absf(raw_off.x) > 0.015 or absf(raw_off.y) > 0.015)
	var theta := 0.0
	var embed_depth := 0.03
	var z_val := raw_off.z

	if pid == "limb":
		embed_depth = 0.04
		if has_custom_xy:
			theta = atan2(raw_off.y / ry, raw_off.x / rx)
		else:
			theta = deg_to_rad(-30.0) if side_f >= 0.0 else deg_to_rad(-150.0)
	elif pid == "fin":
		embed_depth = 0.035
		if has_custom_xy:
			theta = atan2(raw_off.y / ry, raw_off.x / rx)
		else:
			theta = deg_to_rad(-6.0) if side_f >= 0.0 else deg_to_rad(-174.0)
	elif pid == "eye":
		embed_depth = 0.03
		if has_custom_xy:
			theta = atan2(raw_off.y / ry, raw_off.x / rx)
		else:
			theta = deg_to_rad(32.0) if side_f >= 0.0 else deg_to_rad(148.0)
		z_val = clampf(raw_off.z, -0.10, 0.04)
	elif pid == "plate":
		embed_depth = 0.035
		theta = PI * 0.5
	elif pid == "siphon":
		embed_depth = 0.035
		theta = PI * 0.5
		z_val = clampf(raw_off.z, -0.18, 0.02)
	elif pid == "mandible":
		# Anchor jaw pair centered on the lower snout where head volume is solid
		var spine_delta_z := _sample_spine_center(eff_t).z - _sample_spine_center(b_t).z
		return {
			"pos": Vector3(0.0, -ry * 0.22, spine_delta_z + 0.04),
			"normal": Vector3(0.0, -0.25, 0.96).normalized(),
			"surf_r": surf_r,
		}
	else:
		theta = atan2(raw_off.y / ry, raw_off.x / rx) if has_custom_xy else (0.0 if side_f >= 0.0 else PI)

	var sx := rx * cos(theta)
	var sy := ry * sin(theta)
	var n2 := Vector2(cos(theta) / rx, sin(theta) / ry).normalized()
	var snapped := Vector3(sx - n2.x * embed_depth, sy - n2.y * embed_depth, z_val)
	return {
		"pos": snapped,
		"normal": Vector3(n2.x, n2.y, 0.0),
		"surf_r": surf_r,
	}


func _rebuild_skeleton_and_parts() -> void:
	if skeleton == null:
		return
	for child in skeleton.get_children():
		if child is BoneAttachment3D or child.has_meta("surface_part"):
			skeleton.remove_child(child)
			child.queue_free()
	moving_parts.clear()
	_flexible.clear()
	_tail_mounts.clear()
	_tail_amplitude = 0.0
	var last_leg := -1.0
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
	skeleton.reset_bone_poses()

	var skin_mat := torso_mesh.get_surface_override_material(0) if torso_mesh else null
	for p_idx in range(active_dna.parts.size()):
		var p: Dictionary = active_dna.parts[p_idx]
		var target_bone: String = str(p.get("bone_name", "spine_1"))
		if skeleton.find_bone(target_bone) == -1:
			target_bone = "spine_0"

		var attachment: Node3D
		if p.has("surface_t"):
			attachment = Node3D.new()
			attachment.set_meta("surface_part", true)
		else:
			var legacy_attachment := BoneAttachment3D.new()
			legacy_attachment.bone_name = target_bone
			attachment = legacy_attachment
		attachment.name = "PartAttach_%d_%s" % [p_idx, str(p.get("part_id", "part"))]
		skeleton.add_child(attachment)

		var off: Array = p.get("offset", [0.0, 0.0, 0.0])
		var rot: Array = p.get("rot_deg", [0.0, 0.0, 0.0])
		var scl: float = clampf(float(p.get("scale", 1.0)), 0.4, 2.2)
		var b_idx := skeleton.find_bone(target_bone)
		var b_t := float(maxi(0, b_idx)) / maxf(1.0, float(seg_count - 1)) * 0.82 + 0.08
		var raw_pos := Vector3(float(off[0]), float(off[1]), float(off[2]))
		var pid_str: String = str(p.get("part_id", "fin"))
		pid_str = CreatureDNA.rig_kind(pid_str)
		var p_side: int = int(p.get("side", 1))
		if p_side == 0:
			p_side = 1

		var snap := _snap_to_torso_surface(b_t, raw_pos, pid_str, p_side)
		var snapped_pos: Vector3 = snap["pos"]
		var uv := Vector2.ZERO
		if p.has("surface_t"):
			uv = Vector2(clampf(float(p.surface_t), 0.0, 1.0), float(p.get("surface_angle", 0.0)))
			snapped_pos = surface_point(uv.x, uv.y)
		elif pid_str == "eye":
			# Old saves describe a bone offset. Put their eyes on the same skin
			# as new parts, retaining the original bone-relative transform.
			var center := _sample_spine_center(b_t)
			uv = surface_coordinates(center + snapped_pos)
			snapped_pos = surface_point(uv.x, uv.y) - center
		var bone_center_y := _sample_spine_center(b_t).y
		var hip_height := maxf(0.18, snapped_pos.y if p.has("surface_t") else bone_center_y + snapped_pos.y)

		var part_node := _build_sculpted_part(p, skin_mat, hip_height, scl)
		part_node.position = snapped_pos
		part_node.rotation_degrees = Vector3(float(rot[0]), float(rot[1]), float(rot[2]))
		if p.has("surface_t") and pid_str in ["guard", "shell", "mouth", "sensor", "tentacle", "tail"]:
			var radial := Vector3(cos(uv.y), sin(uv.y), 0)
			var aim := radial
			if active_dna.body_plan != "spine":
				radial = Vector3(cos(uv.y), 0, -sin(uv.y))
				aim = radial * sin(PI * uv.x) + Vector3.UP * cos(PI * uv.x)
				if pid_str == "tentacle":
					aim = Vector3.DOWN + radial * 0.32
			elif pid_str == "tentacle":
				aim = radial * 0.78 + Vector3.FORWARD
			elif pid_str == "tail":
				aim = radial * 0.18 + Vector3.FORWARD
			elif pid_str == "mouth":
				aim = radial * 0.36 + Vector3.BACK
			elif uv.x < 0.25:
				aim += Vector3.BACK * (1.0 - 4.0 * uv.x)
			var reference := Vector3.FORWARD if absf(aim.normalized().y) > 0.92 else Vector3.UP
			part_node.basis = Basis.looking_at(aim, reference, true) * part_node.basis
		part_node.scale = CreatureDNA.part_stretch(p) * scl
		attachment.add_child(part_node)
		# Primitive UVs span 0..1 on every mesh. Size them in body units so
		# a small ankle doesn't squeeze a whole torso's worth of scales onto it.
		var mount_uv := uv if p.has("surface_t") else surface_coordinates(_sample_spine_center(b_t) + snapped_pos)
		if not preview_mode or preview_swim:
			if pid_str == "limb":
				last_leg = maxf(last_leg, mount_uv.x)
			else:
				_tail_mounts.append({"node": part_node, "station": mount_uv.x, "rest": snapped_pos})
		var girth := maxf(0.1, TAU * _sample_torso_radii(0.45).x)
		for child in part_node.get_children():
			var mesh_part := child as MeshInstance3D
			if not mesh_part or not mesh_part.material_override is ShaderMaterial:
				continue
			var skin := mesh_part.material_override.duplicate() as ShaderMaterial
			var size := mesh_part.mesh.get_aabb().size * part_node.scale * mesh_part.scale.abs()
			var span := Vector2(PI * size.x, size.y)
			if pid_str == "fin":
				span = Vector2(size.x, size.z)
			if mesh_part.has_meta("flexible"):
				span = Vector2(0.42 * part_node.scale.x, size.z)
				skin.set_shader_parameter("sucker_rows", p.part_id == "octo_arm")
				skin.set_shader_parameter("light_threads", p.part_id == "jelly_trail")
				if not preview_mode or preview_swim:
					_flexible.append({"skin": skin, "phase": mount_uv.y + 4.0 * mount_uv.x,
						"length": size.z / maxf(part_node.scale.z, 0.01), "tail": pid_str == "tail"})
			skin.set_shader_parameter("skin_uv_scale", span / Vector2(girth, 1.85 * active_dna.spine_length_scale))
			skin.set_shader_parameter("skin_uv_origin", Vector2(mount_uv.y / TAU, mount_uv.x))
			skin.set_shader_parameter("torso_surface", false)
			mesh_part.material_override = skin
		if pid_str in ["limb", "fin"] and (not preview_mode or preview_swim):
			var state := {"node": part_node, "kind": pid_str, "rotation": part_node.rotation,
				"side": p_side, "offset": (PI if p_side < 0 else 0.0) + (PI if (uv.x if p.has("surface_t") else b_t) > 0.5 else 0.0),
				"planted": false}
			if pid_str == "limb":
				state.foot = part_node.get_child(5).position
				state.knee = part_node.get_child(2).position
				state.ankle = part_node.get_child(4).position
			moving_parts.append(state)
		if pid_str == "eye":
			var angle := uv.y
			var t := uv.x
			var across := surface_point(t, angle + 0.001) - surface_point(t, angle - 0.001)
			var along := surface_point(minf(1.0, t + 0.001), angle) - surface_point(maxf(0.0, t - 0.001), angle)
			var outward := along.cross(across).normalized()
			part_node.get_child(1).position = outward * 0.10
		if preview_mode and not preview_swim:
			var pick := StaticBody3D.new()
			pick.collision_layer = 131072
			pick.collision_mask = 0
			pick.set_meta("part_index", p_idx)
			var shape := CollisionShape3D.new()
			var sphere := SphereShape3D.new()
			sphere.radius = 0.13 * scl
			shape.shape = sphere
			pick.add_child(shape)
			# Keep the socket collider spherical while the visual part stretches.
			pick.position = snapped_pos
			attachment.add_child(pick)
	_tail_start = 1.0 if (preview_mode and not preview_swim) or active_dna.body_plan != "spine" else (last_leg if last_leg >= 0.0 else LEGLESS_TAIL_START)
	_tail_span = absf(_sample_spine_center(1.0).z - _sample_spine_center(_tail_start).z)
	torso_mesh.extra_cull_margin = 0.0 if preview_mode and not preview_swim else TAIL_MAX_SWAY
	var torso_skin := torso_mesh.get_surface_override_material(0) as ShaderMaterial
	if torso_skin:
		torso_skin.set_shader_parameter("tail_start", _tail_start)
		torso_skin.set_shader_parameter("tail_amplitude", 0.0)


func _tail_offset(station: float, phase: float, amplitude: float) -> float:
	if station <= _tail_start:
		return 0.0
	var u := clampf((station - _tail_start) / maxf(0.001, 1.0 - _tail_start), 0.0, 1.0)
	return amplitude * smoothstep(0.0, 1.0, u) * sin(phase - TAIL_PHASE_SPAN * u)


func _animate_tail(delta: float, effort: float, swimming: bool) -> void:
	if (preview_mode and not preview_swim) or _tail_span <= 0.001:
		return
	var target := minf(TAIL_MAX_SWAY, _tail_span * 0.30) * effort * (1.0 if swimming else 0.58)
	var amplitude := move_toward(_tail_amplitude, target, delta * 0.6)
	if amplitude == 0.0 and _tail_amplitude == 0.0:
		return
	_tail_amplitude = amplitude
	var torso_skin := torso_mesh.get_surface_override_material(0) as ShaderMaterial
	if torso_skin:
		torso_skin.set_shader_parameter("tail_phase", gait_phase)
		torso_skin.set_shader_parameter("tail_amplitude", amplitude)
	for mount in _tail_mounts:
		var station: float = mount.station
		if station <= _tail_start:
			continue
		var node: Node3D = mount.node
		var parent := node.get_parent_node_3d()
		var offset := _tail_offset(station, gait_phase, amplitude)
		node.position = (mount.rest as Vector3) + parent.global_basis.inverse() * (skeleton.global_basis.x * offset)


func _make_limb_segment(p_from: Vector3, p_to: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var seg := MeshInstance3D.new()
	var diff := p_to - p_from
	var dist := maxf(0.06, diff.length())
	var cap := CapsuleMesh.new()
	cap.radius = radius
	cap.height = dist + radius * 1.4
	seg.mesh = cap
	seg.position = (p_from + p_to) * 0.5
	var up_dir := diff.normalized()
	var ref_axis := Vector3.FORWARD if absf(up_dir.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT
	var x_axis := ref_axis.cross(up_dir).normalized()
	var z_axis := x_axis.cross(up_dir).normalized()
	seg.basis = Basis(x_axis, up_dir, z_axis)
	seg.material_override = mat
	return seg


func _build_sculpted_part(p: Dictionary, skin_mat: Material, hip_height: float = 0.56, part_scale: float = 1.0) -> Node3D:
	var holder := Node3D.new()
	var pid: String = str(p.get("part_id", "fin"))
	var side: int = int(p.get("side", 1))
	if side == 0:
		side = 1

	if pid == "thermal_pit":
		# Three shallow cups sit together on the skin, each with a recessed amber receptor.
		var rim := TorusMesh.new()
		rim.inner_radius = 0.036
		rim.outer_radius = 0.061
		rim.rings = 16
		rim.ring_segments = 8
		var disk := SphereMesh.new()
		disk.radius = 0.039
		disk.height = 0.078
		var receptor := StandardMaterial3D.new()
		receptor.albedo_color = Color("#dd803c")
		receptor.emission_enabled = true
		receptor.emission = Color("#b95625")
		receptor.emission_energy_multiplier = 0.5
		for offset in [Vector3(0, 0, 0.058), Vector3(0, 0.052, -0.037), Vector3(0, -0.052, -0.037)]:
			var lip := MeshInstance3D.new()
			lip.mesh = rim
			lip.rotation.z = PI * 0.5
			lip.position = offset + Vector3(0.029 * side, 0, 0)
			lip.material_override = skin_mat
			holder.add_child(lip)
			var sensor := MeshInstance3D.new()
			sensor.mesh = disk
			sensor.position = lip.position
			sensor.scale.x = 0.3
			sensor.material_override = receptor
			holder.add_child(sensor)
	elif pid == "filter_mouth":
		# A flared lip with a recessed, dark intake reads as an open filter.
		var lip := MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.inner_radius = 0.11
		ring.outer_radius = 0.19
		lip.mesh = ring
		lip.rotation.x = PI / 2
		lip.position.z = 0.13
		lip.material_override = skin_mat
		holder.add_child(lip)
		var throat := MeshInstance3D.new()
		var opening := SphereMesh.new()
		opening.radius = 0.135
		opening.height = 0.27
		throat.mesh = opening
		throat.scale.z = 0.42
		throat.position.z = 0.095
		var inside := StandardMaterial3D.new()
		inside.albedo_color = Color("#342737")
		throat.material_override = inside
		holder.add_child(throat)
	elif pid == "paddle_fin":
		# A broad, rounded blade with a narrow wrist. Build both faces for the film of skin.
		var outline := PackedVector2Array([Vector2(0.0, 0.08), Vector2(0.25, 0.10),
			Vector2(0.44, 0.22), Vector2(0.66, 0.18), Vector2(0.76, 0.0),
			Vector2(0.68, -0.23), Vector2(0.46, -0.30), Vector2(0.22, -0.13), Vector2(0.0, -0.08)])
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(outline.size()):
			var a := outline[i]
			var b := outline[(i + 1) % outline.size()]
			for point in [Vector2(0.41, -0.02), a, b, Vector2(0.41, -0.02), b, a]:
				surface.set_uv(Vector2(point.x / 0.76, (point.y + 0.30) / 0.52))
				surface.add_vertex(Vector3(point.x * side, 0.045 - 0.10 * point.x, point.y))
		surface.generate_normals()
		var blade := MeshInstance3D.new()
		blade.mesh = surface.commit()
		blade.material_override = skin_mat
		holder.add_child(blade)
	elif pid == "fin":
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
	elif CreatureDNA.rig_kind(pid) == "limb":
		# Ground-aware articulated tetrapod limb: skin-matched hip collar -> femur -> knee -> tibia -> ankle -> planted webbed foot
		var reach_y: float = clampf(hip_height / maxf(0.35, part_scale), 0.18, 1.85)
		var stilt := pid == "stilt_leg"
		var web := pid == "web_leg"
		var p_hip := Vector3(0.0, 0.0, 0.0)
		# Shape the rest knee without moving the foot. The live gait uses these joints.
		var bend := CreatureDNA.limb_knee_bend(p)
		var p_knee := Vector3(0.21 * side, -reach_y * 0.38, 0.03 + 0.16 * bend)
		var p_ankle := Vector3(0.26 * side, -reach_y + 0.045, 0.07)
		var p_foot := Vector3(0.27 * side, -reach_y + 0.032, 0.11)

		if stilt:
			p_knee = Vector3(0.43 * side, 0.11 - reach_y * 0.13, 0.12 + 0.2 * bend)
			p_ankle.x = 0.55 * side
			p_foot.x = p_ankle.x
		if web:
			p_knee.x = 0.33 * side
			p_foot.z = 0.186
		var hip_collar := MeshInstance3D.new()
		var hc_mesh := SphereMesh.new()
		hc_mesh.radius = 0.095
		hc_mesh.height = 0.18
		hip_collar.mesh = hc_mesh
		hip_collar.position = p_hip
		hip_collar.material_override = skin_mat

		var upper := _make_limb_segment(p_hip, p_knee, 0.041 if stilt else 0.068, skin_mat)

		var knee := MeshInstance3D.new()
		var k_mesh := SphereMesh.new()
		k_mesh.radius = 0.072
		k_mesh.height = 0.144
		knee.mesh = k_mesh
		knee.position = p_knee
		knee.material_override = skin_mat

		var lower := _make_limb_segment(p_knee, p_ankle, 0.026 if stilt else 0.054, skin_mat)

		var ankle := MeshInstance3D.new()
		var a_mesh := SphereMesh.new()
		a_mesh.radius = 0.056
		a_mesh.height = 0.112
		ankle.mesh = a_mesh
		ankle.position = p_ankle
		ankle.material_override = skin_mat

		var foot := MeshInstance3D.new()
		var f_mesh := SphereMesh.new()
		f_mesh.radius = 0.105
		f_mesh.height = 0.064
		foot.mesh = f_mesh
		if web:
			foot.scale = Vector3(1.72, 1.0, 2.04)
		if stilt:
			foot.scale = Vector3(0.56, 1.0, 1.45)
		foot.position = p_foot
		foot.material_override = skin_mat

		holder.add_child(hip_collar)
		holder.add_child(upper)
		holder.add_child(knee)
		holder.add_child(lower)
		holder.add_child(ankle)
		holder.add_child(foot)
	elif pid == "mandible":
		# Curved 2-segment socketed pincer mandibles seated into the lower snout flank
		var jaw_mat := PBRTextureFactory.make_pbr_standard_material(
			"mandible_chitin", Color("#6b1d1d"), Color("#be123c"), 0.08, 0.25, 0.55, 7.0, FastNoiseLite.TYPE_CELLULAR
		)
		for j_side in [-1, 1]:
			var p_root := Vector3(0.085 * j_side, 0.0, 0.0)
			var p_elbow := Vector3(0.165 * j_side, -0.02, 0.16)
			var p_tip := Vector3(0.055 * j_side, -0.025, 0.34)

			var socket := MeshInstance3D.new()
			var s_mesh := SphereMesh.new()
			s_mesh.radius = 0.068
			s_mesh.height = 0.125
			socket.mesh = s_mesh
			socket.position = p_root
			socket.material_override = skin_mat if skin_mat != null else jaw_mat

			var basal := _make_limb_segment(p_root, p_elbow, 0.044, jaw_mat)

			var condyle := MeshInstance3D.new()
			var c_mesh := SphereMesh.new()
			c_mesh.radius = 0.046
			c_mesh.height = 0.092
			condyle.mesh = c_mesh
			condyle.position = p_elbow
			condyle.material_override = jaw_mat

			var fang := MeshInstance3D.new()
			var f_diff := p_tip - p_elbow
			var cone := CylinderMesh.new()
			cone.top_radius = 0.008
			cone.bottom_radius = 0.042
			cone.height = f_diff.length()
			fang.mesh = cone
			fang.position = (p_elbow + p_tip) * 0.5
			var up_f := f_diff.normalized()
			var ref_f := Vector3.UP if absf(up_f.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
			var x_f := ref_f.cross(up_f).normalized()
			var z_f := x_f.cross(up_f).normalized()
			fang.basis = Basis(x_f, up_f, z_f)
			fang.material_override = jaw_mat

			holder.add_child(socket)
			holder.add_child(basal)
			holder.add_child(condyle)
			holder.add_child(fang)
	elif pid == "siphon":
		# Swept-back dorsal bio-acoustic crest/siphon with organic collar and subtle resonator glow
		var collar := MeshInstance3D.new()
		var c_mesh := SphereMesh.new()
		c_mesh.radius = 0.085
		c_mesh.height = 0.12
		collar.mesh = c_mesh
		collar.position = Vector3(0.0, -0.02, -0.02)
		collar.material_override = skin_mat

		var crest := MeshInstance3D.new()
		var tube := CylinderMesh.new()
		tube.top_radius = 0.028
		tube.bottom_radius = 0.068
		tube.height = 0.26
		crest.mesh = tube
		crest.rotation_degrees = Vector3(-54.0, 0.0, 0.0)
		crest.position = Vector3(0.0, 0.05, -0.10)
		var bio_col := Color(active_dna.biolum_color_hex) if active_dna else Color("#2cf5d8")
		var mat := PBRTextureFactory.make_pbr_standard_material(
			"siphon_org", Color("#0f3d4c"), Color("#2a8a8e"), 0.08, 0.25, 0.48, 5.0
		)
		mat.emission_enabled = true
		mat.emission = bio_col
		mat.emission_energy_multiplier = 0.28
		crest.material_override = mat

		var tip_node := MeshInstance3D.new()
		var t_mesh := SphereMesh.new()
		t_mesh.radius = 0.032
		t_mesh.height = 0.064
		tip_node.mesh = t_mesh
		tip_node.position = Vector3(0.0, 0.125, -0.205)
		var tip_mat := StandardMaterial3D.new()
		tip_mat.albedo_color = bio_col
		tip_mat.roughness = 0.2
		tip_mat.emission_enabled = true
		tip_mat.emission = bio_col
		tip_mat.emission_energy_multiplier = 0.55
		tip_node.material_override = tip_mat

		holder.add_child(collar)
		holder.add_child(crest)
		holder.add_child(tip_node)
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
		holder.add_child(socket)
		holder.add_child(eyeball)
	elif pid == "plate":
		# Swept-back organic dorsal ridge blade with submerged root embedded cleanly into the spine
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var base_f := Vector3(0.0, -0.07, 0.20)
		var base_b := Vector3(0.0, -0.07, -0.22)
		var base_l := Vector3(-0.055, -0.05, 0.0)
		var base_r := Vector3(0.055, -0.05, 0.0)
		var crest_mid := Vector3(0.0, 0.16, -0.02)
		var tip := Vector3(0.0, 0.28, -0.24)
		var tris := [
			# Right flank
			[base_f, base_r, crest_mid],
			[base_r, base_b, crest_mid],
			[base_r, tip, crest_mid],
			[base_b, tip, base_r],
			# Left flank
			[base_f, crest_mid, base_l],
			[base_l, crest_mid, base_b],
			[base_l, crest_mid, tip],
			[base_b, base_l, tip],
		]
		for tri in tris:
			st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(tri[0])
			st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(tri[1])
			st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(tri[2])
		st.generate_normals()
		var plate := MeshInstance3D.new()
		plate.mesh = st.commit()
		plate.position = Vector3(0.0, 0.02, 0.0)
		plate.material_override = PBRTextureFactory.make_pbr_standard_material(
			"dorsal_plate", Color("#78350f"), Color("#d97706"), 0.06, 0.4, 0.7, 9.0, FastNoiseLite.TYPE_CELLULAR
		)
		holder.add_child(plate)

	else:
		Sculpt.new().build(holder, pid, side, skin_mat, active_dna.shell_pattern if active_dna else 0)

	var custom_hex: String = str(p.get("color_hex", ""))
	if not custom_hex.is_empty():
		var tint := Color(custom_hex)
		for c in holder.get_children():
			if c is MeshInstance3D and c.material_override == skin_mat and CreatureDNA.rig_kind(pid) == "limb":
				var colored_skin := skin_mat.duplicate() as ShaderMaterial
				colored_skin.set_shader_parameter("base_color", tint)
				c.material_override = colored_skin
			elif c is MeshInstance3D and c.material_override is StandardMaterial3D:
				var dup := (c.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
				dup.albedo_color = tint
				c.material_override = dup
	return holder


func get_spine_joint_local_pos(idx: int) -> Vector3:
	if active_dna == null:
		return Vector3.ZERO
	var segs := clampi(active_dna.spine_segment_count, CreatureDNA.MIN_SPINE_SEGMENTS, CreatureDNA.MAX_SPINE_SEGMENTS)
	var t := float(clampi(idx, 0, segs - 1)) / maxf(1.0, float(segs - 1)) * 0.82 + 0.08
	return _sample_spine_center(t)


func find_nearest_spine_bone(local_pos: Vector3) -> int:
	var segs := clampi(active_dna.spine_segment_count, CreatureDNA.MIN_SPINE_SEGMENTS, CreatureDNA.MAX_SPINE_SEGMENTS)
	var best_idx := 0
	var best_dist := INF
	for i in range(segs):
		var d := local_pos.distance_squared_to(get_spine_joint_local_pos(i))
		if d < best_dist:
			best_dist = d
			best_idx = i
	return best_idx


func _input(event: InputEvent) -> void:
	if not pointer or not is_multiplayer_authority() or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch and event.pressed:
		_clear_mouse()
		return
	if event.is_action_pressed("ui_cancel") and (mouse_steering or pointer.selected or pointer.has_press()):
		_clear_mouse()
		GameEventBus.world_toast.emit(WorldPointer.HELP)
		get_viewport().set_input_as_handled()
		return
	if event is not InputEventMouse or not camera.current:
		return
	if event is InputEventMouseButton and event.pressed and not mouse_steering and _over_movement_ui(event.position):
		return
	if mouse_steering:
		if event is InputEventMouseMotion:
			var dx: float = event.screen_relative.x if event.screen_relative != Vector2.ZERO else event.relative.x
			_mouse_heading = wrapf(_mouse_heading - dx * MOUSE_STEER_SENSITIVITY, -PI, PI)
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_mouse_forward = event.pressed and not event.canceled
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			_set_mouse_steering(false)
			GameEventBus.world_toast.emit(WorldPointer.HELP)
		else:
			return
	elif not pointer.handle_mouse(event):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			pointer.reset()
			_set_mouse_steering(true)
		else:
			return
	get_viewport().set_input_as_handled()


func _clear_mouse() -> void:
	pointer.reset()
	_set_mouse_steering(false)


func _set_mouse_steering(enabled: bool) -> void:
	if mouse_steering == enabled:
		return
	var arm := $SpringArm3D as SpringArm3D
	mouse_steering = enabled
	if enabled:
		_previous_mouse_mode = Input.mouse_mode
		_previous_arm_yaw = arm.rotation.y
		_mouse_heading = rotation.y
		arm.rotation.y = _previous_arm_yaw + PI
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		GameEventBus.world_toast.emit("Mouse steering · Hold left to move · W/S forward/reverse · A/D strafe · Esc to exit")
	else:
		_mouse_forward = false
		arm.rotation.y = _previous_arm_yaw
		Input.mouse_mode = _previous_mouse_mode
	_frame_player()


func _over_movement_ui(point: Vector2) -> bool:
	for control: Control in get_tree().get_nodes_in_group("touch_ui"):
		if control.is_visible_in_tree() and control.get_global_rect().has_point(point):
			return true
	return false


func _notification(what: int) -> void:
	if pointer and what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_clear_mouse()


func _exit_tree() -> void:
	if mouse_steering:
		Input.mouse_mode = _previous_mouse_mode
		mouse_steering = false


func _unhandled_input(event: InputEvent) -> void:
	if preview_mode or driven_by_agent or not is_multiplayer_authority():
		return
	if event.is_action_pressed("social_call"):
		social_call()
	elif event.is_action_pressed("bio_flash") and atp_stamina >= 20.0:
		atp_stamina -= 20.0
		var rad := 11.0 if active_dna.skin_archetype == "biolum" else 7.5
		GameEventBus.bio_flash_triggered.emit(name, global_position, rad)
		GameEventBus.world_toast.emit("Bio-Flash triggered! Nearby creatures dazzled.")


func social_call() -> void:
	var power := float(derived_stats.get("social", 10.0))
	var radius := (26.0 if ocean_life else 10.0) + power * 0.25
	GameEventBus.social_call_emitted.emit(name, global_position, radius, power)


func _physics_process(delta: float) -> void:
	if preview_mode or driven_by_agent:
		return
	if ocean_life:
		var target_size := _growth_scale()
		if not is_equal_approx(body_size, target_size):
			_apply_ocean_size(move_toward(body_size, target_size, 0.12 * delta))
	var body_depth := water_level_y - (global_position.y + _sample_spine_center(0.5).y * body_size)
	is_submerged = body_depth > -0.12
	if not is_multiplayer_authority():
		var measured := (global_position - remote_previous) / maxf(delta, 0.001)
		remote_previous = global_position
		animate_motion(delta, measured, not is_submerged and absf(measured.y) < 1.2)
		return

	if not camera.current:
		_clear_mouse()
	_frame_player()
	_step_ecology_physiology(delta)

	var input_vec := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
	)
	var dir := Vector3(input_vec.x, 0.0, input_vec.y).normalized()
	var has_touch := touch_navigation and touch_navigation.movement.length_squared() > 0.0
	var use_mouse := mouse_steering and not has_touch
	var sprinting := Input.is_action_pressed("sprint") and atp_stamina > 5.0
	if has_touch:
		var stick := touch_navigation.movement
		dir = Vector3(stick.x, 0.0, stick.y)
	elif use_mouse:
		if _mouse_forward and is_zero_approx(input_vec.y):
			input_vec.y = -1.0
		var turn_rate := deg_to_rad((115.0 if sprinting else 88.0) if ocean_life else 180.0)
		rotation.y = rotate_toward(rotation.y, _mouse_heading, delta * turn_rate)
		var forward := Vector3(sin(rotation.y), 0.0, cos(rotation.y))
		var right := forward.cross(Vector3.UP)
		dir = (right * input_vec.x - forward * input_vec.y).normalized()
	var env_mult: float = derived_stats.get("water_speed_mult", 1.0) if is_submerged else derived_stats.get("land_speed_mult", 0.7)
	var thrust_bonus: float = float(derived_stats.get("thrust", 20.0)) * 0.08
	var spd := (move_speed + thrust_bonus) * env_mult * (sprint_multiplier if sprinting else 1.0)

	var flow := Vector3.ZERO
	var maturity := clampf(nutrition / ADULT_NUTRITION, 0.0, 1.0)
	var seed_value := int(WorldSaveManager.active_world_meta.get("seed", 0))
	if ocean_life:
		# One length is the torso from snout to tail, in this creature's world scale.
		var length := 1.85 * active_dna.spine_length_scale * body_size
		spd *= length * lerpf(0.64, 0.90, maturity) / 12.0
		flow = OceanWater.current(global_position, seed_value) * lerpf(1.0, 0.28, maturity)

	if has_touch or use_mouse or input_vec != Vector2.ZERO:
		pointer.take_over()
	elif pointer.drag != Vector3.ZERO:
		dir = pointer.drag
	else:
		# Assisted travel must leave a hatchling some thrust to make headway.
		# Idle drift and manual swimming always use the full local current.
		var assisted_flow := flow.limit_length(spd * 0.5)
		dir = pointer.course(delta, spd, assisted_flow)
		if pointer.destination.is_finite():
			flow = assisted_flow
	swimming_intent = dir
	braced = has_legs and is_on_floor() and dir.length_squared() < 0.01 and Vector2(velocity.x, velocity.z).length() < 0.15

	if sprinting and dir.length() > 0.1:
		var drain := float(derived_stats.sprint_atp) * _get_drain_mult()
		atp_stamina = maxf(0.0, atp_stamina - drain * delta)
	else:
		atp_stamina = minf(100.0, atp_stamina + 16.0 * delta)

	var stroke := dir * spd
	if ocean_life:
		# Mouse mode keeps facing separate from translation, including reverse.
		if not use_mouse:
			stroke = OceanWater.stroke(self, stroke, delta, sprinting)
		var bed_y := OceanWater.bed(global_position.x, global_position.z, seed_value)
		var height_input := clampf(depth_control + Input.get_axis("swim_down", "swim_up"), -1.0, 1.0)
		var upper := water_level_y - bed_y - 0.2 - body_size * 0.9
		swim_height = clampf(swim_height + height_input * delta * spd, 0.22, upper)
		var target_y := bed_y + swim_height + maturity * 0.20
		velocity.y += (clampf((target_y - global_position.y) * 8.0, -5.0, 5.0) - velocity.y * 4.0) * delta
	elif is_submerged:
		velocity.y += (clampf((body_depth - 0.28) * 9.0, -8.0, 8.0) - velocity.y * 3.0) * delta
	else:
		velocity.y -= 9.81 * delta

	var response := 1.0 - exp(-delta * 4.0) if ocean_life else minf(1.0, 8.0 * delta)
	velocity.x = lerpf(velocity.x, stroke.x + flow.x, response)
	velocity.z = lerpf(velocity.z, stroke.z + flow.z, response)
	move_and_slide()
	water_motion = get_real_velocity() - flow
	if powered_swim.has_connections() and body_depth > 0.0 and not is_on_floor() and dir.length_squared() > 0.01:
		var travel := water_motion
		# Holding a direction against a rock or riding a ballistic vent impulse is not a swim stroke.
		if absf(travel.y) < 2.0 and travel.dot(dir.normalized()) > minf(0.35, spd * 0.30) and Vector2(travel.x, travel.z).length() <= spd * 1.1:
			powered_swim.emit(delta)

	if not ocean_life and not use_mouse and dir.length() > 0.1:
		var target_yaw := atan2(dir.x, dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, 8.0 * delta)

	animate_motion(delta, water_motion / body_size, is_on_floor())

	GameEventBus.vitals_updated.emit(name, integrity_hp, hydration, atp_stamina, evolution_points)


func animate_motion(delta: float, motion: Vector3, grounded: bool) -> void:
	var speed := Vector2(motion.x, motion.z).length()
	var turn_rate := clampf(angle_difference(previous_yaw, global_rotation.y) / delta, -8.0, 8.0)
	previous_yaw = global_rotation.y
	var effort := clampf((speed + absf(turn_rate) * 0.35) / 3.0, 0.0, 1.0)
	var swimming := is_submerged and not grounded
	water_stroke = move_toward(water_stroke, 1.0 if swimming else 0.0, delta * 3.5)
	var cadence := (2.4 if swimming else 0.0) + minf(speed * 7.0 / stride_scale + absf(turn_rate) * 6.0, 26.0)
	if swimming and (ocean_life or (driven_by_agent and WorldSaveManager.in_ocean())):
		var forward_speed := Vector2(motion.x, motion.z).length() / (1.85 * active_dna.spine_length_scale)
		cadence = 0.9 + 3.2 * minf(forward_speed, 3.0) + 0.65 * absf(turn_rate)
	gait_phase = fmod(gait_phase + delta * cadence, TAU)
	# The skeleton is a common visual parent for both legacy and surface-mounted parts.
	var response := 1.0 - exp(-12.0 * delta)
	var sway := sin(gait_phase) * effort
	skeleton.rotation.z = lerpf(skeleton.rotation.z, 0.055 * sway, response)
	skeleton.rotation.y = lerpf(skeleton.rotation.y, 0.09 * sway if swimming else 0.0, response)
	var body_y := 0.0
	if grounded:
		body_y = -0.065 - 0.035 * absf(sway) if has_legs else -belly_clearance + 0.018
	if braced:
		body_y -= 0.035
	skeleton.position.y = lerpf(skeleton.position.y, body_y * body_size, response)
	_animate_tail(delta, effort, swimming)
	if active_dna.body_plan == "bell":
		# Keep all arm sockets coupled to the contracting bell.
		var pulse := (0.035 + 0.065 * effort) * sin(gait_phase * 1.5)
		skeleton.scale = Vector3(1.0 - pulse, 1.0 + pulse, 1.0 - pulse) * body_size
	if not _flexible.is_empty():
		_bend_lag = lerpf(_bend_lag, clampf(turn_rate, -2.0, 2.0), 1.0 - exp(-delta * 4.2))
		for strand in _flexible:
			var sway_size: float = strand.length * (0.048 + 0.085 * effort) * (1.0 if swimming else 0.28)
			var phase: float = gait_phase - TAIL_PHASE_SPAN if strand.tail else gait_phase + strand.phase
			strand.skin.set_shader_parameter("flex_motion", Vector3(phase, sway_size, _bend_lag * 0.065))
	for part in moving_parts:
		var node: Node3D = part.node
		var phase: float = gait_phase + part.offset
		var rest: Vector3 = part.rotation
		if part.kind == "fin":
			var stroke := lerpf(0.05 * effort, 0.12 + 0.40 * effort, water_stroke)
			node.rotation.z = rest.z + sin(phase) * stroke * float(part.side)
			continue
		var foot: Vector3 = part.foot
		# Probe individual toes in shallow water so one limb may gain purchase
		# before the belly collider settles or the last fin stroke finishes.
		if not preview_mode and (grounded or (is_submerged and absf(motion.y) < 1.5)):
			var neutral := node.to_global(foot)
			var lever := neutral - global_position
			var travel := Vector3(motion.x, 0.0, motion.z) + Vector3.UP.cross(lever) * turn_rate
			# Swing forward during the recovery half. Keep the planted toe in world space.
			var leg_reach := node.global_basis.y.length() * (part.knee as Vector3).length()
			var reach := minf(leg_reach * 0.85, travel.length() * 0.11)
			var goal := neutral + travel.normalized() * cos(phase) * reach
			var query := PhysicsRayQueryParameters3D.create(goal + Vector3.UP * 0.65,
					goal + Vector3.DOWN * 1.2, 1, [get_parent().get_rid() if driven_by_agent else get_rid()])
			var hit := get_world_3d().direct_space_state.intersect_ray(query)
			if not grounded and (hit.is_empty() or absf(neutral.y - hit.position.y) > 0.10):
				part.planted = false
				foot.y += 0.12 + 0.09 * sin(phase) * effort
				foot.z += 0.18 * cos(phase) * effort
				_pose_leg(node, part, foot)
				continue
			if not hit.is_empty():
				goal.y = hit.position.y + 0.032 * node.global_basis.y.length()
			var inside := clampf(turn_rate * float(part.side) * 0.09, -0.30, 0.30)
			var stance := not hit.is_empty() and (sin(phase) >= -inside or effort < 0.02)
			# Release a toe once its limb runs out of reach. Retain the world
			# anchor until liftoff, then recover continuously from that pose.
			if not stance or effort < 0.02:
				part.released = false
			if part.planted and neutral.distance_to(part.anchor) > maxf(0.30, leg_reach * 1.35):
				part.released = true
			var plant_now: bool = stance and not part.get("released", false)
			if plant_now and not part.planted:
				# Touch down at the actual toe's horizontal location. A distant
				# target would snap the limb on the transition to stance.
				var current: Vector3 = node.get_child(5).global_position
				part.anchor = Vector3(current.x, goal.y, current.z)
			part.planted = plant_now
			if plant_now:
				goal = part.anchor
			else:
				goal.y += maxf(0.0, -sin(phase)) * 0.16 * effort
				var current: Vector3 = node.get_child(5).global_position
				goal = current.lerp(goal, 1.0 - exp(-26.0 * delta))
			foot = node.to_local(goal)
		else:
			part.planted = false
			foot.y += 0.12 + 0.09 * sin(phase) * effort
			foot.z += 0.18 * cos(phase) * effort
		_pose_leg(node, part, foot)


func _pose_leg(node: Node3D, part: Dictionary, foot: Vector3) -> void:
	var ankle: Vector3 = foot + (part.ankle - part.foot)
	var rest_knee: Vector3 = part.knee
	var upper_length := rest_knee.length()
	var lower_length := rest_knee.distance_to(part.ankle)
	var direction := ankle.normalized()
	var length := clampf(ankle.length(), absf(upper_length - lower_length) + 0.001, upper_length + lower_length - 0.001)
	var along := (upper_length ** 2 - lower_length ** 2 + length ** 2) / (2.0 * length)
	var bend := rest_knee.slide(direction).normalized()
	var knee := direction * along + bend * sqrt(maxf(0.0, upper_length ** 2 - along ** 2))
	ankle = direction * length
	node.get_child(2).position = knee
	node.get_child(4).position = ankle
	node.get_child(5).position = ankle + (part.foot - part.ankle)
	_orient_leg_segment(node.get_child(1), Vector3.ZERO, knee)
	_orient_leg_segment(node.get_child(3), knee, ankle)


func _orient_leg_segment(segment: Node3D, start: Vector3, end: Vector3) -> void:
	var axis := (end - start).normalized()
	var reference := Vector3.RIGHT if absf(axis.z) > 0.95 else Vector3.FORWARD
	var across := reference.cross(axis).normalized()
	segment.basis = Basis(across, axis, across.cross(axis))
	segment.position = (start + end) * 0.5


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
