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
var _gait_phase: float = 0.0
var _gait_blend_land: float = 0.0
var _animated_parts: Array[Dictionary] = []
var _touch_move_index: int = -1
var _touch_origin: Vector2 = Vector2.ZERO
var _touch_move_vec: Vector2 = Vector2.ZERO
var _touch_sprint: bool = false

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
	var base_clearance: float = maxf(0.72, 0.42 + active_dna.body_girth_scale * 0.34)
	var y: float = maxf(0.28, base_clearance + sin(t * PI) * active_dna.spine_arch)
	return Vector3(0.0, y, z)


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

	var segs: int = clampi(active_dna.spine_segment_count, CreatureDNA.MIN_SPINE_SEGMENTS, CreatureDNA.MAX_SPINE_SEGMENTS)
	for r in range(rings):
		var v0 := float(r) / float(rings)
		var v1 := float(r + 1) / float(rings)
		var bf0: float = clampf((v0 - 0.08) / 0.82, 0.0, 1.0) * float(maxi(1, segs - 1))
		var b0_a: int = clampi(int(floor(bf0)), 0, segs - 1)
		var b0_b: int = clampi(b0_a + 1, 0, segs - 1)
		var w0_b: float = bf0 - float(b0_a)
		var w0_a: float = 1.0 - w0_b
		var bones0 := PackedInt32Array([b0_a, b0_b, 0, 0])
		var weights0 := PackedFloat32Array([w0_a, w0_b, 0.0, 0.0])

		var bf1: float = clampf((v1 - 0.08) / 0.82, 0.0, 1.0) * float(maxi(1, segs - 1))
		var b1_a: int = clampi(int(floor(bf1)), 0, segs - 1)
		var b1_b: int = clampi(b1_a + 1, 0, segs - 1)
		var w1_b: float = bf1 - float(b1_a)
		var w1_a: float = 1.0 - w1_b
		var bones1 := PackedInt32Array([b1_a, b1_b, 0, 0])
		var weights1 := PackedFloat32Array([w1_a, w1_b, 0.0, 0.0])

		for s in range(radial):
			var u0 := float(s) / float(radial)
			var u1 := float(s + 1) / float(radial)
			var p00: Vector3 = grid[r][s]
			var p10: Vector3 = grid[r + 1][s]
			var p01: Vector3 = grid[r][s + 1]
			var p11: Vector3 = grid[r + 1][s + 1]

			st.set_bones(bones0); st.set_weights(weights0); st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_bones(bones0); st.set_weights(weights0); st.set_uv(Vector2(u1, v0)); st.add_vertex(p01)
			st.set_bones(bones1); st.set_weights(weights1); st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)

			st.set_bones(bones0); st.set_weights(weights0); st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_bones(bones1); st.set_weights(weights1); st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_bones(bones1); st.set_weights(weights1); st.set_uv(Vector2(u0, v1)); st.add_vertex(p10)

	st.generate_normals()
	st.generate_tangents()
	torso_mesh.mesh = st.commit()
	torso_mesh.skeleton = NodePath("..")
	torso_mesh.transform = Transform3D.IDENTITY
	if preview_mode:
		var old_rc := torso_mesh.get_node_or_null("SculptRaycastBody")
		if old_rc:
			old_rc.queue_free()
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
	var sh := load("res://shaders/organic_skin_pbr.gdshader") as Shader
	var sm := ShaderMaterial.new()
	sm.shader = sh
	var skin_def: Dictionary = CreatureDNA.SKIN_CATALOG.get(active_dna.skin_archetype, CreatureDNA.SKIN_CATALOG["scales"])
	var noise_type := FastNoiseLite.TYPE_CELLULAR if active_dna.skin_archetype in ["scales", "chitin"] else FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	var freq := 0.065 if active_dna.skin_archetype == "scales" else (0.04 if active_dna.skin_archetype == "chitin" else 0.05)
	var bump := 9.0 if active_dna.skin_archetype == "chitin" else (7.0 if active_dna.skin_archetype == "scales" else 4.0)

	sm.set_shader_parameter("skin_mode", int(skin_def.get("skin_mode", 1)))
	sm.set_shader_parameter("base_color", Color(active_dna.base_color_hex))
	sm.set_shader_parameter("scale_highlight", Color(active_dna.highlight_color_hex))
	sm.set_shader_parameter("biolum_color", Color(active_dna.biolum_color_hex))
	sm.set_shader_parameter("scale_density", float(float(skin_def.get("scale_density", 16.0))))
	sm.set_shader_parameter("biolum_strength", float(float(skin_def.get("biolum", 0.3))))
	sm.set_shader_parameter("roughness_val", float(float(skin_def.get("roughness", 0.35))))
	sm.set_shader_parameter("albedo_noise_tex", PBRTextureFactory.get_noise_albedo_map(active_dna.skin_archetype, noise_type, freq, Color(0.2, 0.2, 0.2), Color(1.0, 1.0, 1.0)))
	sm.set_shader_parameter("normal_noise_tex", PBRTextureFactory.get_noise_normal_map(active_dna.skin_archetype, noise_type, freq, bump))
	sm.set_shader_parameter("roughness_noise_tex", PBRTextureFactory.get_noise_roughness_map(active_dna.skin_archetype, noise_type, freq, float(float(skin_def.get("roughness", 0.35))) * 0.6, minf(0.95, float(float(skin_def.get("roughness", 0.35))) + 0.3)))
	torso_mesh.set_surface_override_material(0, sm)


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
	var dyn_embed: float = embed_depth + minf(rx, ry) * 0.08
	var snapped := Vector3(sx - n2.x * dyn_embed, sy - n2.y * dyn_embed, z_val)
	return {
		"pos": snapped,
		"normal": Vector3(n2.x, n2.y, 0.0),
		"surf_r": surf_r,
	}


func _rebuild_skeleton_and_parts() -> void:
	if skeleton == null:
		return
	for child in skeleton.get_children():
		if child is BoneAttachment3D:
			child.queue_free()
	_animated_parts.clear()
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

		var off: Array = p.get("offset", [0.0, 0.0, 0.0])
		var rot: Array = p.get("rot_deg", [0.0, 0.0, 0.0])
		var scl: float = clampf(float(p.get("scale", 1.0)), 0.4, 2.2)
		var b_idx := skeleton.find_bone(target_bone)
		var b_t := float(maxi(0, b_idx)) / maxf(1.0, float(seg_count - 1)) * 0.82 + 0.08
		var raw_pos := Vector3(float(off[0]), float(off[1]), float(off[2]))
		var pid_str: String = str(p.get("part_id", "fin"))
		var p_side: int = int(p.get("side", 1))
		if p_side == 0:
			p_side = 1

		var snap := _snap_to_torso_surface(b_t, raw_pos, pid_str, p_side)
		var snapped_pos: Vector3 = snap["pos"]
		var bone_center_y := _sample_spine_center(b_t).y
		var hip_height := maxf(0.18, bone_center_y + snapped_pos.y)

		# Create a girth-extended socket bone parented to the spine bone so parts pivot right at the skin surface
		var socket_name: String = "socket_%d" % p_idx
		var socket_idx: int = skeleton.add_bone(socket_name)
		skeleton.set_bone_parent(socket_idx, b_idx)
		skeleton.set_bone_rest(socket_idx, Transform3D(Basis.IDENTITY, snapped_pos))
		skeleton.reset_bone_pose(socket_idx)

		var attachment := BoneAttachment3D.new()
		attachment.name = "PartAttach_%d_%s" % [p_idx, pid_str]
		attachment.bone_name = socket_name
		skeleton.add_child(attachment)

		var part_node := _build_sculpted_part(p, skin_mat, hip_height, scl)
		var base_rot_rad := Vector3(
			deg_to_rad(float(rot[0])),
			deg_to_rad(float(rot[1])),
			deg_to_rad(float(rot[2]))
		)
		part_node.position = Vector3.ZERO
		part_node.rotation = base_rot_rad
		part_node.scale = Vector3.ONE * scl
		attachment.add_child(part_node)
		_animated_parts.append({
			"node": part_node,
			"part_id": pid_str,
			"side": float(p_side),
			"bone_idx": b_idx,
			"base_pos": snapped_pos,
			"base_rot": base_rot_rad,
		})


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


func _make_skin_bridge(p_inner: Vector3, p_outer: Vector3, r_inner: float, r_outer: float, mat: Material) -> MeshInstance3D:
	## Stretches a tapered skin-matched organic sleeve from inside the torso out onto a moving joint.
	var bridge := MeshInstance3D.new()
	var diff := p_outer - p_inner
	var dist := maxf(0.05, diff.length())
	var cyl := CylinderMesh.new()
	cyl.bottom_radius = r_inner
	cyl.top_radius = r_outer
	cyl.height = dist
	cyl.radial_segments = 14
	bridge.mesh = cyl
	bridge.position = (p_inner + p_outer) * 0.5
	var up_dir := diff.normalized()
	var ref_axis := Vector3.FORWARD if absf(up_dir.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT
	var x_axis := ref_axis.cross(up_dir).normalized()
	var z_axis := x_axis.cross(up_dir).normalized()
	bridge.basis = Basis(x_axis, up_dir, z_axis)
	bridge.material_override = mat
	return bridge


func _build_sculpted_part(p: Dictionary, skin_mat: Material, hip_height: float = 0.56, part_scale: float = 1.0) -> Node3D:
	var holder := Node3D.new()
	var pid: String = str(p.get("part_id", "fin"))
	var side: float = float(p.get("side", 1))
	if side == 0.0:
		side = 1.0

	if pid == "fin":
		# Tapered pectoral skin sleeve bridging torso interior -> moving fin root
		var fin_mat := PBRTextureFactory.make_pbr_standard_material(
			"fin_membrane", Color("#125a70"), Color("#38bdf8"), 0.05, 0.25, 0.40, 6.0
		)
		var p_in := Vector3(-0.10 * side, 0.0, 0.0)
		var p_out := Vector3(0.08 * side, -0.01, -0.02)
		var sleeve := _make_skin_bridge(p_in, p_out, 0.095, 0.058, skin_mat if skin_mat != null else fin_mat)
		holder.add_child(sleeve)

		var blade := MeshInstance3D.new()
		var b_mesh := PrismMesh.new()
		b_mesh.size = Vector3(0.46, 0.032, 0.28)
		blade.mesh = b_mesh
		blade.position = Vector3(0.24 * side, -0.02, -0.05)
		blade.rotation_degrees = Vector3(8.0, -18.0 * side, -14.0 * side)
		blade.material_override = fin_mat
		holder.add_child(blade)

		var rib := _make_limb_segment(p_out, Vector3(0.42 * side, -0.05, -0.10), 0.026, skin_mat if skin_mat != null else fin_mat)
		holder.add_child(rib)

	elif pid == "limb":
		# Ground-aware articulated tetrapod limb with stretched-skin hip/thigh sleeve and natural outward knee splay
		var limb_mat := PBRTextureFactory.make_pbr_standard_material(
			"bone_limb", Color("#7c6a4a"), Color("#d6c298"), 0.07, 0.45, 0.72, 6.0
		)
		var reach_y: float = clampf(hip_height / maxf(0.35, part_scale), 0.08, 2.20)
		var p_in := Vector3(-0.12 * side, 0.03, 0.0)
		var p_hip := Vector3(0.0, 0.0, 0.0)
		var p_mid_thigh := Vector3(0.15 * side, -reach_y * 0.19, 0.03)
		var p_knee := Vector3(0.29 * side, -reach_y * 0.40, 0.06)
		var p_ankle := Vector3(0.31 * side, -reach_y + 0.045, 0.09)
		var p_foot := Vector3(0.32 * side, -reach_y + 0.032, 0.14)

		# Stretched skin sleeve from inside torso over hip and upper thigh
		var hip_sleeve := _make_skin_bridge(p_in, p_mid_thigh, 0.125, 0.076, skin_mat if skin_mat != null else limb_mat)
		holder.add_child(hip_sleeve)

		var upper := _make_limb_segment(p_hip, p_knee, 0.066, limb_mat)
		var knee := MeshInstance3D.new()
		var k_mesh := SphereMesh.new()
		k_mesh.radius = 0.072
		k_mesh.height = 0.144
		knee.mesh = k_mesh
		knee.position = p_knee
		knee.material_override = limb_mat

		var lower := _make_limb_segment(p_knee, p_ankle, 0.054, limb_mat)
		var ankle := MeshInstance3D.new()
		var a_mesh := SphereMesh.new()
		a_mesh.radius = 0.056
		a_mesh.height = 0.112
		ankle.mesh = a_mesh
		ankle.position = p_ankle
		ankle.material_override = limb_mat

		var foot := MeshInstance3D.new()
		var f_mesh := SphereMesh.new()
		f_mesh.radius = 0.112
		f_mesh.height = 0.064
		foot.mesh = f_mesh
		foot.position = p_foot
		foot.material_override = limb_mat

		holder.add_child(upper)
		holder.add_child(knee)
		holder.add_child(lower)
		holder.add_child(ankle)
		holder.add_child(foot)

	elif pid == "mandible":
		# 25% larger curved 2-segment pincer mandibles with stretched-skin cheek sockets
		var jaw_mat := PBRTextureFactory.make_pbr_standard_material(
			"mandible_chitin", Color("#6b1d1d"), Color("#be123c"), 0.08, 0.25, 0.55, 7.0, FastNoiseLite.TYPE_CELLULAR
		)
		for j_side in [-1, 1]:
			var p_in := Vector3(0.05 * j_side, 0.02, -0.09)
			var p_root := Vector3(0.11 * j_side, -0.01, 0.04)
			var p_elbow := Vector3(0.21 * j_side, -0.025, 0.22)
			var p_tip := Vector3(0.065 * j_side, -0.03, 0.44)

			var cheek_sleeve := _make_skin_bridge(p_in, p_root, 0.092, 0.058, skin_mat if skin_mat != null else jaw_mat)
			var basal := _make_limb_segment(p_root, p_elbow, 0.052, jaw_mat)

			var condyle := MeshInstance3D.new()
			var c_mesh := SphereMesh.new()
			c_mesh.radius = 0.054
			c_mesh.height = 0.108
			condyle.mesh = c_mesh
			condyle.position = p_elbow
			condyle.material_override = jaw_mat

			var fang := MeshInstance3D.new()
			var f_diff := p_tip - p_elbow
			var cone := CylinderMesh.new()
			cone.top_radius = 0.009
			cone.bottom_radius = 0.050
			cone.height = f_diff.length()
			fang.mesh = cone
			fang.position = (p_elbow + p_tip) * 0.5
			var up_f := f_diff.normalized()
			var ref_f := Vector3.UP if absf(up_f.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
			var x_f := ref_f.cross(up_f).normalized()
			var z_f := x_f.cross(up_f).normalized()
			fang.basis = Basis(x_f, up_f, z_f)
			fang.material_override = jaw_mat

			holder.add_child(cheek_sleeve)
			holder.add_child(basal)
			holder.add_child(condyle)
			holder.add_child(fang)

	elif pid == "siphon":
		# Swept-back dorsal bio-acoustic crest/siphon with stretched skin collar
		var collar := _make_skin_bridge(Vector3(0.0, -0.09, 0.0), Vector3(0.0, 0.06, -0.03), 0.10, 0.068, skin_mat)
		var crest := MeshInstance3D.new()
		var tube := CylinderMesh.new()
		tube.top_radius = 0.028
		tube.bottom_radius = 0.066
		tube.height = 0.28
		crest.mesh = tube
		crest.position = Vector3(0.0, 0.13, -0.06)
		crest.rotation_degrees = Vector3(-28.0, 0.0, 0.0)
		var siphon_mat := StandardMaterial3D.new()
		siphon_mat.albedo_color = Color("#1e293b")
		siphon_mat.roughness = 0.35
		siphon_mat.emission_enabled = true
		siphon_mat.emission = Color("#38bdf8")
		siphon_mat.emission_energy_multiplier = 0.85
		crest.material_override = siphon_mat
		holder.add_child(collar)
		holder.add_child(crest)

	elif pid == "eye":
		# Compound eye seated inside a stretched-skin orbital eyelid sleeve
		var lid_sleeve := _make_skin_bridge(Vector3(-0.07 * side, -0.02, -0.04), Vector3(0.02 * side, 0.01, 0.02), 0.088, 0.068, skin_mat)
		var eye_ball := MeshInstance3D.new()
		var e_mesh := SphereMesh.new()
		e_mesh.radius = 0.068
		e_mesh.height = 0.136
		eye_ball.mesh = e_mesh
		eye_ball.position = Vector3(0.025 * side, 0.01, 0.03)
		var eye_mat := StandardMaterial3D.new()
		eye_mat.albedo_color = Color("#090d16")
		eye_mat.roughness = 0.06
		eye_mat.metallic = 0.35
		eye_mat.clearcoat_enabled = true
		eye_mat.clearcoat = 1.0
		eye_ball.material_override = eye_mat
		holder.add_child(lid_sleeve)
		holder.add_child(eye_ball)

	elif pid == "plate":
		# Dorsal armor ridge plate with stretched skin base root
		var root_sleeve := _make_skin_bridge(Vector3(0.0, -0.08, 0.0), Vector3(0.0, 0.04, 0.0), 0.095, 0.055, skin_mat)
		var plate := MeshInstance3D.new()
		var p_mesh := PrismMesh.new()
		p_mesh.size = Vector3(0.09, 0.24, 0.34)
		plate.mesh = p_mesh
		plate.position = Vector3(0.0, 0.11, -0.02)
		plate.rotation_degrees = Vector3(-14.0, 0.0, 0.0)
		var plate_mat := PBRTextureFactory.make_pbr_standard_material(
			"dorsal_plate", Color("#5c2d16"), Color("#b45309"), 0.08, 0.38, 0.62, 6.0, FastNoiseLite.TYPE_CELLULAR
		)
		plate.material_override = plate_mat
		holder.add_child(root_sleeve)
		holder.add_child(plate)

	var color_hex: String = str(p.get("color_hex", ""))
	if not color_hex.is_empty():
		var tint := Color.html(color_hex)
		for child in holder.get_children():
			if child is MeshInstance3D and child.material_override != null and child.material_override != skin_mat:
				var dup: Material = child.material_override.duplicate() as Material
				if dup is StandardMaterial3D:
					dup.albedo_color = tint
				child.material_override = dup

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


func _unhandled_input(event: InputEvent) -> void:
	if preview_mode or not is_multiplayer_authority():
		return
	if event is InputEventScreenTouch:
		if event.pressed and _touch_move_index == -1:
			_touch_move_index = event.index
			_touch_origin = event.position
			_touch_move_vec = Vector2.ZERO
		elif not event.pressed and event.index == _touch_move_index:
			_touch_move_index = -1
			_touch_move_vec = Vector2.ZERO
	elif event is InputEventScreenDrag and event.index == _touch_move_index:
		var delta_vec: Vector2 = event.position - _touch_origin
		_touch_move_vec = (delta_vec / 90.0).limit_length(1.0)
	if event.is_action_pressed("social_call"):
		trigger_social_call()
	elif event.is_action_pressed("bio_flash"):
		trigger_bio_flash()


func set_touch_sprint(active: bool) -> void:
	_touch_sprint = active


func get_touch_joystick_state() -> Dictionary:
	return {
		"active": _touch_move_index != -1,
		"origin": _touch_origin,
		"vec": _touch_move_vec,
		"max_radius": 90.0,
	}


func trigger_social_call() -> void:
	if preview_mode or not is_multiplayer_authority():
		return
	var social_pwr: float = float(derived_stats.get("social", 10.0))
	GameEventBus.social_call_emitted.emit(name, global_position, 10.0 + social_pwr * 0.25, social_pwr)
	GameEventBus.world_toast.emit("Social Call emitted (power %.0f)!" % social_pwr)


func trigger_bio_flash() -> void:
	if preview_mode or not is_multiplayer_authority():
		return
	if atp_stamina < 20.0:
		GameEventBus.world_toast.emit("Need 20 ATP for Bio-Flash!")
		return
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
	if _touch_move_vec.length() > 0.05:
		input_vec = _touch_move_vec
	var dir := Vector3(input_vec.x, 0.0, input_vec.y).normalized()
	var sprinting := (Input.is_action_pressed("sprint") or _touch_sprint) and atp_stamina > 5.0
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

	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	if gait_modifier:
		gait_modifier.swim_speed = horiz_speed
		gait_modifier.is_terrestrial = not is_submerged
	_animate_procedural_gait(delta, horiz_speed)

	GameEventBus.vitals_updated.emit(name, integrity_hp, hydration, atp_stamina, evolution_points)


func _animate_procedural_gait(delta: float, horiz_speed: float) -> void:
	## Drives biome-aware procedural locomotion:
	## - Aquatic (is_submerged): sinusoidal spine S-wave, figure-8 pectoral fin sculling, tucked limb paddle.
	## - Terrestrial (not is_submerged): alternating diagonal tetrapod leg stride with swing-phase foot lift,
	##   folded fins, and subtle spine roll/bob synced to stride frequency.
	if preview_mode or skeleton == null:
		return

	var target_land: float = 0.0 if is_submerged else 1.0
	_gait_blend_land = lerpf(_gait_blend_land, target_land, clampf(delta * 5.0, 0.0, 1.0))

	var speed_norm: float = clampf(horiz_speed / maxf(1.0, move_speed), 0.0, 1.8)
	var freq: float = lerpf(2.2, 7.2, clampf(speed_norm, 0.0, 1.0))
	_gait_phase = fmod(_gait_phase + delta * freq, TAU * 64.0)

	# 1. Procedural spine undulation (smooth S-wave in water, subtle lateral sway on land)
	var bone_count: int = skeleton.get_bone_count()
	if bone_count > 1:
		var wave_amp: float = lerpf(0.055, 0.022, _gait_blend_land) * (0.25 + 0.75 * speed_norm)
		for i in range(bone_count):
			var frac: float = float(i) / maxf(1.0, float(bone_count - 1))
			var yaw_wave: float = sin(_gait_phase - frac * 2.6) * wave_amp * (0.35 + 0.65 * frac)
			var roll_sway: float = sin(_gait_phase) * 0.03 * _gait_blend_land * speed_norm
			var pose_q := Quaternion.from_euler(Vector3(0.0, yaw_wave, roll_sway))
			skeleton.set_bone_pose_rotation(i, pose_q)

	# 2. Articulated part locomotion (legs, fins, mandibles, siphon)
	var limb_pair_counter: int = 0
	for entry in _animated_parts:
		var node: Node3D = entry.get("node", null)
		if node == null or not is_instance_valid(node):
			continue
		var pid: String = str(entry.get("part_id", ""))
		var side: float = float(entry.get("side", 1.0))
		var b_idx: int = int(entry.get("bone_idx", 1))
		var base_pos: Vector3 = entry.get("base_pos", Vector3.ZERO)
		var base_rot: Vector3 = entry.get("base_rot", Vector3.ZERO)

		if pid == "limb":
			# Alternating diagonal tetrapod phase: opposite sides and front/rear pairs offset by PI
			var pair_offset: float = PI if ((b_idx + limb_pair_counter) % 2 == 1) else 0.0
			var side_offset: float = 0.0 if side >= 0.0 else PI
			var leg_phase: float = _gait_phase + pair_offset + side_offset
			limb_pair_counter += 1

			# Terrestrial stride: hip swings fore/aft, foot lifts during forward swing
			var land_swing: float = sin(leg_phase) * 0.42 * speed_norm
			var land_lift: float = maxf(0.0, cos(leg_phase)) * 0.085 * speed_norm
			# Aquatic paddle: limbs tuck slightly back and paddle gently
			var swim_tuck: float = -0.48 + sin(leg_phase * 0.75) * 0.18 * (0.3 + 0.7 * speed_norm)

			var pitch_x: float = lerpf(swim_tuck, land_swing, _gait_blend_land)
			var lift_y: float = land_lift * _gait_blend_land
			node.rotation = base_rot + Vector3(pitch_x, 0.0, 0.0)
			node.position = base_pos + Vector3(0.0, lift_y, 0.0)

		elif pid == "fin":
			# Aquatic figure-8 pectoral sculling; folded gently back on land
			var fin_phase: float = _gait_phase * 1.15 + (0.0 if side >= 0.0 else 0.6)
			var swim_sweep: float = sin(fin_phase) * 0.34 * (0.35 + 0.65 * speed_norm) * side
			var swim_feather: float = cos(fin_phase) * 0.22 * (0.35 + 0.65 * speed_norm)
			var land_fold: float = -0.35 * side
			var yaw_y: float = lerpf(swim_sweep, land_fold, _gait_blend_land)
			var pitch_x: float = lerpf(swim_feather, 0.0, _gait_blend_land)
			node.rotation = base_rot + Vector3(pitch_x, yaw_y, 0.0)

		elif pid == "mandible":
			# Subtle respiratory / predatory jaw pulse
			var jaw_pulse: float = sin(_gait_phase * 0.5) * 0.06
			node.rotation = base_rot + Vector3(jaw_pulse, 0.0, 0.0)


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
