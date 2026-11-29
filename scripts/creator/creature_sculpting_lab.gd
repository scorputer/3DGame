extends Node3D
## In-Engine 3D Creature Sculpting Lab Controller.
## Edits CreatureDNA live, attaches parts onto Skeleton3D bones via BoneAttachment3D,
## displays deterministic trade-off telemetry, and exports .luca.json, Base64, and PNG Cards.

@onready var turntable: Node3D = $StudioStage/Turntable
@onready var rig: CreatureRig = $StudioStage/Turntable/CreatureRig
@onready var species_input: LineEdit = $CanvasLayer/RootLayout/LeftPanel/LeftScroll/LeftVBox/SpeciesNameInput
@onready var skin_option: OptionButton = $CanvasLayer/RootLayout/LeftPanel/LeftScroll/LeftVBox/SkinOption
@onready var bone_option: OptionButton = $CanvasLayer/RootLayout/LeftPanel/LeftScroll/LeftVBox/BoneOption
@onready var symmetry_check: CheckButton = $CanvasLayer/RootLayout/LeftPanel/LeftScroll/LeftVBox/SymmetryCheck
@onready var length_slider: HSlider = $CanvasLayer/RootLayout/LeftPanel/LeftScroll/LeftVBox/LengthSlider
@onready var arch_slider: HSlider = $CanvasLayer/RootLayout/LeftPanel/LeftScroll/LeftVBox/ArchSlider
@onready var joints_slider: HSlider = $CanvasLayer/RootLayout/LeftPanel/LeftScroll/LeftVBox/JointsSlider
@onready var girth_slider: HSlider = $CanvasLayer/RootLayout/LeftPanel/LeftScroll/LeftVBox/GirthSlider
@onready var parts_container: VBoxContainer = $CanvasLayer/RootLayout/LeftPanel/LeftScroll/LeftVBox/PartsVBox
@onready var stats_label: RichTextLabel = $CanvasLayer/RootLayout/RightPanel/RightVBox/StatsRichText
@onready var dna_code_input: LineEdit = $CanvasLayer/RootLayout/RightPanel/RightVBox/DnaCodeInput
@onready var status_label: Label = $CanvasLayer/RootLayout/BottomBar/StatusLabel

var working_dna: CreatureDNA = null
var _orbit_dragging: bool = false
var _last_mouse_pos: Vector2 = Vector2.ZERO
var _selected_joint_idx: int = 1
var _armed_part_id: String = ""
var _surface_place_check: CheckButton = null
var _part_scale_slider: HSlider = null
var _part_color_picker: ColorPickerButton = null
var _joint_radius_slider: HSlider = null
var _joint_handles_root: Node3D = null
var _show_handles_check: CheckButton = null
var _touches: Dictionary = {}
var _last_pinch_dist: float = 0.0
var _pinch_sculpt_mode: bool = false
var _pinch_mode_btn: Button = null
var _cam_zoom: float = 3.45
var _left_drawer_open: bool = true
var _right_drawer_open: bool = true
var _left_drawer_btn: Button = null
var _right_drawer_btn: Button = null
var _hud_foldables: Array[FoldableContainer] = []
var _gallery_option: OptionButton = null


func _ready() -> void:
	rig.preview_mode = true
	if rig.camera:
		rig.camera.current = false
	var studio_cam := get_node_or_null("StudioCamera") as Camera3D
	if studio_cam:
		studio_cam.make_current()
	var ped := get_node_or_null("StudioStage/Pedestal") as MeshInstance3D
	if ped:
		ped.material_override = PBRTextureFactory.make_pbr_standard_material(
			"lab_pedestal", Color("#111b24"), Color("#243442"), 0.05, 0.55, 0.85, 5.0
		)
	working_dna = DNAStorage.active_player_dna.duplicate(true) if DNAStorage.active_player_dna else CreatureDNA.create_default()

	species_input.text = working_dna.species_name
	species_input.text_changed.connect(_on_species_name_changed)

	# Populate Skin Archetypes
	var skin_keys := CreatureDNA.SKIN_CATALOG.keys()
	for idx in range(skin_keys.size()):
		var k: String = skin_keys[idx]
		skin_option.add_item(CreatureDNA.SKIN_CATALOG[k]["name"])
		skin_option.set_item_metadata(idx, k)
		if k == working_dna.skin_archetype:
			skin_option.selected = idx
	skin_option.item_selected.connect(_on_skin_selected)

	_rebuild_bone_dropdown()

	length_slider.value = working_dna.spine_length_scale
	arch_slider.value = working_dna.spine_arch
	joints_slider.value = working_dna.spine_segment_count
	girth_slider.value = working_dna.body_girth_scale
	length_slider.value_changed.connect(_on_length_changed)
	arch_slider.value_changed.connect(_on_arch_changed)
	joints_slider.value_changed.connect(_on_joints_changed)
	girth_slider.value_changed.connect(_on_girth_changed)

	# Populate Anatomical Part Buttons
	for pid in CreatureDNA.PART_CATALOG.keys():
		var def: Dictionary = CreatureDNA.PART_CATALOG[pid]
		var btn := Button.new()
		btn.text = "+ %s (%d EP)" % [str(def.get("name", pid)), int(int(def.get("cost", 0)))]
		btn.pressed.connect(_on_add_part.bind(pid))
		parts_container.add_child(btn)

	_build_advanced_sculpt_controls()
	_joint_handles_root = Node3D.new()
	_joint_handles_root.name = "JointHandles"
	turntable.add_child(_joint_handles_root)
	var parent_node := get_parent()
	var is_qa_capture := false
	if parent_node:
		var p_name := parent_node.name.to_lower()
		var p_script: Script = parent_node.get_script()
		var p_path := p_script.resource_path.to_lower() if p_script else ""
		is_qa_capture = ("visual_creator_qa" in p_name) or ("visualcreatorqa" in p_name) or ("visual_creator_qa" in p_path)
	set_joint_handles_visible(not is_qa_capture)
	var bottom_bar := get_node_or_null("CanvasLayer/RootLayout/BottomBar") as HBoxContainer
	if bottom_bar:
		_pinch_mode_btn = Button.new()
		_pinch_mode_btn.text = "Pinch: Zoom"
		_pinch_mode_btn.pressed.connect(_on_toggle_pinch_mode)
		bottom_bar.add_child(_pinch_mode_btn)
		bottom_bar.move_child(_pinch_mode_btn, 1)
	_setup_progressive_hud(is_qa_capture)
	_setup_species_gallery_ui()
	_apply_and_refresh("Sculpting Lab ready. Drag to spin creature; pinch to zoom or toggle Pinch: Sculpt.")


func _on_toggle_pinch_mode() -> void:
	_pinch_sculpt_mode = not _pinch_sculpt_mode
	if _pinch_mode_btn:
		_pinch_mode_btn.text = "Pinch: Sculpt" if _pinch_sculpt_mode else "Pinch: Zoom"
	status_label.text = "Pinch mode: Stretch/squish selected joint" if _pinch_sculpt_mode else "Pinch mode: Camera zoom"


func _apply_camera_zoom(delta_zoom: float) -> void:
	var cam := get_node_or_null("StudioCamera") as Camera3D
	if cam == null:
		return
	_cam_zoom = clampf(_cam_zoom + delta_zoom, 1.65, 6.2)
	var base_dir := Vector3(0.0, 1.55, 3.45).normalized()
	cam.position = base_dir * _cam_zoom
	cam.look_at(Vector3(0.0, 0.72, 0.0), Vector3.UP)


func _input(event: InputEvent) -> void:
	if event is InputEventMagnifyGesture:
		var factor_delta: float = event.factor - 1.0
		if _pinch_sculpt_mode:
			_adjust_selected_joint_radius(factor_delta * 1.2)
		else:
			_apply_camera_zoom(-factor_delta * 2.5)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
			if _touches.size() == 2:
				var pts: Array = _touches.values()
				_last_pinch_dist = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
		else:
			_touches.erase(event.index)
			if _touches.size() < 2:
				_last_pinch_dist = 0.0
	elif event is InputEventScreenDrag:
		_touches[event.index] = event.position
		if _touches.size() == 2:
			var pts: Array = _touches.values()
			var cur_dist: float = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
			if _last_pinch_dist > 1.0:
				var pinch_delta: float = cur_dist - _last_pinch_dist
				if _pinch_sculpt_mode:
					_adjust_selected_joint_radius(pinch_delta * 0.004)
				else:
					_apply_camera_zoom(-pinch_delta * 0.008)
			_last_pinch_dist = cur_dist
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	# 1-finger touch: tap joint/surface or spin only the creature on the stationary pedestal
	if event is InputEventScreenTouch:
		if event.pressed and _touches.size() == 1:
			if _try_pick_joint_handle(event.position):
				return
			if _surface_place_check and _surface_place_check.button_pressed and not _armed_part_id.is_empty():
				if _try_place_part_on_surface(event.position):
					return
		return
	elif event is InputEventScreenDrag:
		if _touches.size() == 1:
			turntable.rotate_y(event.relative.x * 0.012)
		return

	# Desktop Mouse Controls
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			if _pinch_sculpt_mode:
				_adjust_selected_joint_radius(0.08)
			else:
				_apply_camera_zoom(-0.25)
			return
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			if _pinch_sculpt_mode:
				_adjust_selected_joint_radius(-0.08)
			else:
				_apply_camera_zoom(0.25)
			return
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				if _try_pick_joint_handle(event.position):
					return
				if _surface_place_check and _surface_place_check.button_pressed and not _armed_part_id.is_empty():
					if _try_place_part_on_surface(event.position):
						return
			_orbit_dragging = event.pressed
			_last_mouse_pos = event.position
	elif event is InputEventMouseMotion and _orbit_dragging:
		var delta: Vector2 = event.position - _last_mouse_pos
		_last_mouse_pos = event.position
		turntable.rotate_y(delta.x * 0.012)


func _on_species_name_changed(new_text: String) -> void:
	working_dna.species_name = new_text
	working_dna.recompute_hash()
	dna_code_input.text = working_dna.to_base64_code()


func _on_skin_selected(idx: int) -> void:
	var skin_id: String = skin_option.get_item_metadata(idx)
	working_dna.apply_skin_defaults(skin_id)
	_apply_and_refresh("Applied skin texture: %s" % CreatureDNA.SKIN_CATALOG[skin_id]["name"])


func _on_length_changed(val: float) -> void:
	working_dna.spine_length_scale = val
	_apply_and_refresh("Spine length scale: %.2fx" % val)


func _rebuild_bone_dropdown() -> void:
	var prev_sel := bone_option.selected
	bone_option.clear()
	var segs := clampi(working_dna.spine_segment_count, CreatureDNA.MIN_SPINE_SEGMENTS, CreatureDNA.MAX_SPINE_SEGMENTS)
	for idx in range(segs):
		var tag := "Head" if idx == 0 else ("Tail" if idx == segs - 1 else "Segment %d" % idx)
		bone_option.add_item("spine_%d (%s)" % [idx, tag])
		bone_option.set_item_metadata(idx, "spine_%d" % idx)
	bone_option.selected = clampi(prev_sel if prev_sel >= 0 else 1, 0, segs - 1)


func _on_joints_changed(val: float) -> void:
	working_dna.spine_segment_count = int(val)
	_rebuild_bone_dropdown()
	_apply_and_refresh("Spine joints: %d" % int(val))


func _on_girth_changed(val: float) -> void:
	working_dna.body_girth_scale = val
	_apply_and_refresh("Body girth scale: %.2fx" % val)


func _on_arch_changed(val: float) -> void:
	working_dna.spine_arch = val
	_apply_and_refresh("Spine arch curvature: %.2f" % val)


func _on_add_part(part_id: String) -> void:
	if _surface_place_check and _surface_place_check.button_pressed:
		_armed_part_id = part_id
		status_label.text = "Armed '%s': click anywhere on the 3D body to snap-place!" % part_id
		return
	var target_bone: String = bone_option.get_item_metadata(bone_option.selected)
	var is_center := part_id in ["mandible", "siphon", "plate"]
	var off_x := 0.0 if is_center else 0.42
	var off_y := 0.34 if part_id == "plate" else (-0.12 if part_id == "limb" else 0.12)
	var off_z := 0.38 if part_id in ["mandible", "siphon"] else 0.0

	working_dna.parts.append({
		"part_id": part_id,
		"bone_name": target_bone,
		"offset": [off_x, off_y, off_z],
		"rot_deg": [0.0, 0.0, 0.0],
		"scale": 1.0,
		"side": 0 if is_center else 1,
	})
	if symmetry_check.button_pressed and not is_center:
		working_dna.parts.append({
			"part_id": part_id,
			"bone_name": target_bone,
			"offset": [-off_x, off_y, off_z],
			"rot_deg": [0.0, 0.0, 0.0],
			"scale": 1.0,
			"side": -1,
		})
	_apply_and_refresh("Attached %s to %s" % [CreatureDNA.PART_CATALOG[part_id]["name"], target_bone])


func _on_undo_part_pressed() -> void:
	if working_dna.parts.is_empty():
		return
	working_dna.parts.pop_back()
	_apply_and_refresh("Removed last attached part.")


func _on_export_json_pressed() -> void:
	var path := DNAStorage.save_dna_json(working_dna)
	status_label.text = "Saved portable DNA: %s" % path


func _on_export_png_card_pressed() -> void:
	var prev_handles_vis := _joint_handles_root.visible if _joint_handles_root else false
	if _joint_handles_root:
		_joint_handles_root.visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if _joint_handles_root:
		_joint_handles_root.visible = prev_handles_vis
	var path := DNAStorage.export_png_creature_card(working_dna, img)
	status_label.text = "Exported Spore-style PNG Creature Card: %s" % path


func _on_copy_code_pressed() -> void:
	var code := working_dna.to_base64_code()
	dna_code_input.text = code
	DisplayServer.clipboard_set(code)
	status_label.text = "Copied Base64 DNA share code to clipboard!"


func _on_import_code_pressed() -> void:
	var imported := CreatureDNA.from_base64_code(dna_code_input.text)
	if imported == null:
		status_label.text = "Invalid LUCA1 Base64 DNA code."
		return
	working_dna = imported
	species_input.text = working_dna.species_name
	length_slider.value = working_dna.spine_length_scale
	arch_slider.value = working_dna.spine_arch
	_apply_and_refresh("Imported creature '%s' (hash %s)" % [working_dna.species_name, working_dna.genome_hash.substr(0, 8)])


func _on_spawn_world_pressed() -> void:
	DNAStorage.active_player_dna = working_dna.duplicate(true)
	DNAStorage.save_dna_json(DNAStorage.active_player_dna)
	if WorldSaveManager.active_world_id.is_empty():
		WorldSaveManager.create_world("Lab_Preview_World", "res://resources/ecology/sanctuary_diversity.tres")
	get_tree().change_scene_to_file("res://scenes/world/biome_world.tscn")


func _on_back_menu_pressed() -> void:
	DNAStorage.active_player_dna = working_dna.duplicate(true)
	get_tree().change_scene_to_file("res://scenes/main/main.tscn")


func _apply_and_refresh(msg: String) -> void:
	working_dna.recompute_hash()
	rig.apply_dna(working_dna)
	_rebuild_joint_handles()
	dna_code_input.text = working_dna.to_base64_code()

	var st := working_dna.compute_derived_stats()
	var viability: String = "TERRESTRIAL VIABLE" if bool(st.get("terrestrial_viable", false)) else "AQUATIC-DEPENDENT (Need Limbs + Scales/Chitin)"
	stats_label.text = (
		"[b]Genome Hash:[/b] %s\n" % working_dna.genome_hash.substr(0, 12)
		+ "[b]Total EP Cost:[/b] %d EP\n" % int(st.get("ep_cost", 0))
		+ "[b]Swim Thrust:[/b] %.1f (%.2fx water)\n" % [float(st.get("thrust", 0.0)), float(st.get("water_speed_mult", 1.0))]
		+ "[b]1G Land Grip:[/b] %.1f (%.2fx land)\n" % [float(st.get("grip", 0.0)), float(st.get("land_speed_mult", 1.0))]
		+ "[b]Armor:[/b] %.0f%%\n" % float(st.get("armor", 0.0))
		+ "[b]Desiccation Shield:[/b] %.0f%%\n" % (float(st.get("desiccation_resistance", 0.0)) * 100.0)
		+ "[b]Predatory Bite:[/b] %.0f | [b]Social:[/b] %.0f\n" % [float(st.get("bite", 0.0)), float(st.get("social", 0.0))]
		+ "[b]Chief Scientist:[/b] %s" % viability
	)
	status_label.text = msg


func _build_advanced_sculpt_controls() -> void:
	var left_vbox := get_node_or_null("CanvasLayer/RootLayout/LeftPanel/LeftScroll/LeftVBox") as VBoxContainer
	if left_vbox == null:
		return
	left_vbox.custom_minimum_size.x = 256.0
	if symmetry_check:
		symmetry_check.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var j_lbl := Label.new()
	j_lbl.text = "Selected Joint Radius (or Mouse Wheel):"
	left_vbox.add_child(j_lbl)

	_joint_radius_slider = HSlider.new()
	_joint_radius_slider.min_value = 0.35
	_joint_radius_slider.max_value = 2.5
	_joint_radius_slider.step = 0.05
	_joint_radius_slider.value = 1.0
	_joint_radius_slider.value_changed.connect(_on_joint_radius_slider_changed)
	left_vbox.add_child(_joint_radius_slider)

	_show_handles_check = CheckButton.new()
	_show_handles_check.text = "Show 3D Joint Handles"
	_show_handles_check.button_pressed = true
	_show_handles_check.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_show_handles_check.toggled.connect(set_joint_handles_visible)
	left_vbox.add_child(_show_handles_check)

	_surface_place_check = CheckButton.new()
	_surface_place_check.text = "Click-to-Place Parts on 3D Body"
	_surface_place_check.button_pressed = false
	_surface_place_check.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left_vbox.add_child(_surface_place_check)

	var s_lbl := Label.new()
	s_lbl.text = "Placed Part Scale:"
	left_vbox.add_child(s_lbl)

	_part_scale_slider = HSlider.new()
	_part_scale_slider.min_value = 0.4
	_part_scale_slider.max_value = 2.0
	_part_scale_slider.step = 0.05
	_part_scale_slider.value = 1.0
	left_vbox.add_child(_part_scale_slider)

	var c_row := HBoxContainer.new()
	var c_lbl := Label.new()
	c_lbl.text = "Part Color:"
	c_row.add_child(c_lbl)
	_part_color_picker = ColorPickerButton.new()
	_part_color_picker.color = Color("#d6c298")
	_part_color_picker.custom_minimum_size = Vector2(64, 28)
	c_row.add_child(_part_color_picker)
	left_vbox.add_child(c_row)


func _ensure_segment_radii_sized() -> void:
	var segs := clampi(working_dna.spine_segment_count, CreatureDNA.MIN_SPINE_SEGMENTS, CreatureDNA.MAX_SPINE_SEGMENTS)
	while working_dna.segment_radii.size() < segs:
		working_dna.segment_radii.append(1.0)
	if working_dna.segment_radii.size() > segs:
		working_dna.segment_radii.resize(segs)


func _adjust_selected_joint_radius(delta: float) -> void:
	_ensure_segment_radii_sized()
	_selected_joint_idx = clampi(_selected_joint_idx, 0, working_dna.segment_radii.size() - 1)
	var next_r := clampf(float(working_dna.segment_radii[_selected_joint_idx]) + delta, 0.35, 2.5)
	working_dna.segment_radii[_selected_joint_idx] = next_r
	if _joint_radius_slider:
		_joint_radius_slider.set_value_no_signal(next_r)
	_apply_and_refresh("Joint spine_%d radius: %.2fx" % [_selected_joint_idx, next_r])


func _on_joint_radius_slider_changed(val: float) -> void:
	_ensure_segment_radii_sized()
	_selected_joint_idx = clampi(_selected_joint_idx, 0, working_dna.segment_radii.size() - 1)
	working_dna.segment_radii[_selected_joint_idx] = val
	_apply_and_refresh("Joint spine_%d radius: %.2fx" % [_selected_joint_idx, val])


func set_joint_handles_visible(show_handles: bool) -> void:
	if _joint_handles_root:
		_joint_handles_root.visible = show_handles
	if _show_handles_check:
		_show_handles_check.set_pressed_no_signal(show_handles)


func _rebuild_joint_handles() -> void:
	if _joint_handles_root == null or working_dna == null:
		return
	for c in _joint_handles_root.get_children():
		c.queue_free()
	var segs := clampi(working_dna.spine_segment_count, CreatureDNA.MIN_SPINE_SEGMENTS, CreatureDNA.MAX_SPINE_SEGMENTS)
	_selected_joint_idx = clampi(_selected_joint_idx, 0, segs - 1)
	for i in range(segs):
		var body := StaticBody3D.new()
		body.name = "JointHandle_%d" % i
		body.collision_layer = 65536 # Layer 17 for joint handle picking
		body.collision_mask = 0
		body.set_meta("joint_idx", i)
		body.position = rig.get_spine_joint_local_pos(i)

		var mi := MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.inner_radius = 0.055
		ring.outer_radius = 0.085
		mi.mesh = ring
		mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		var mat := StandardMaterial3D.new()
		var is_sel := (i == _selected_joint_idx)
		mat.albedo_color = Color("#2cf5d8") if is_sel else Color("#94a3b8")
		mat.emission_enabled = true
		mat.emission = Color("#2cf5d8") if is_sel else Color("#334155")
		mat.emission_energy_multiplier = 2.0 if is_sel else 0.5
		mi.material_override = mat
		body.add_child(mi)

		var col := CollisionShape3D.new()
		var sph := SphereShape3D.new()
		sph.radius = 0.14
		col.shape = sph
		body.add_child(col)
		_joint_handles_root.add_child(body)


func _raycast_layer(screen_pos: Vector2, mask: int) -> Dictionary:
	var cam := get_node_or_null("StudioCamera") as Camera3D
	if cam == null:
		return {}
	var from := cam.project_ray_origin(screen_pos)
	var to := from + cam.project_ray_normal(screen_pos) * 40.0
	var params := PhysicsRayQueryParameters3D.create(from, to, mask)
	return get_world_3d().direct_space_state.intersect_ray(params)


func _try_pick_joint_handle(screen_pos: Vector2) -> bool:
	var hit := _raycast_layer(screen_pos, 65536)
	if hit.is_empty():
		return false
	var collider: Object = hit.get("collider")
	if collider and collider.has_meta("joint_idx"):
		_selected_joint_idx = int(collider.get_meta("joint_idx"))
		_ensure_segment_radii_sized()
		var cur_r := float(working_dna.segment_radii[_selected_joint_idx])
		if _joint_radius_slider:
			_joint_radius_slider.set_value_no_signal(cur_r)
		_rebuild_joint_handles()
		status_label.text = "Selected spine_%d (radius %.2fx) — scroll Mouse Wheel or drag slider to sculpt." % [_selected_joint_idx, cur_r]
		return true
	return false


func _try_place_part_on_surface(screen_pos: Vector2) -> bool:
	var hit := _raycast_layer(screen_pos, 32768)
	if hit.is_empty():
		return false
	var world_pos: Vector3 = hit.get("position", Vector3.ZERO)
	var local_pos := rig.to_local(world_pos)
	var bone_idx := rig.find_nearest_spine_bone(local_pos)
	var bone_pos := rig.get_spine_joint_local_pos(bone_idx)
	var rel_off := local_pos - bone_pos
	var scl := _part_scale_slider.value if _part_scale_slider else 1.0
	var hex := _part_color_picker.color.to_html(false) if _part_color_picker else ""
	var side_val := 1 if local_pos.x >= 0.0 else -1

	working_dna.parts.append({
		"part_id": _armed_part_id,
		"bone_name": "spine_%d" % bone_idx,
		"offset": [rel_off.x, rel_off.y, rel_off.z],
		"rot_deg": [0.0, 0.0, 0.0],
		"scale": scl,
		"side": side_val,
		"color_hex": "#" + hex if not hex.is_empty() else "",
	})
	if symmetry_check and symmetry_check.button_pressed and absf(local_pos.x) > 0.05:
		working_dna.parts.append({
			"part_id": _armed_part_id,
			"bone_name": "spine_%d" % bone_idx,
			"offset": [-rel_off.x, rel_off.y, rel_off.z],
			"rot_deg": [0.0, 0.0, 0.0],
			"scale": scl,
			"side": -side_val,
			"color_hex": "#" + hex if not hex.is_empty() else "",
		})
	_apply_and_refresh("Snapped '%s' onto spine_%d!" % [_armed_part_id, bone_idx])
	return true


func _setup_progressive_hud(is_qa_capture: bool) -> void:
	var root_layout := get_node_or_null("CanvasLayer/RootLayout") as Control
	var left_vbox := get_node_or_null("CanvasLayer/RootLayout/LeftPanel/LeftScroll/LeftVBox") as VBoxContainer
	if root_layout == null or left_vbox == null:
		return

	# Tier 3: Group LeftVBox controls into native Godot 4.7 FoldableContainer accordions
	var group := FoldableGroup.new()
	group.allow_folding_all = true

	var sections: Array[Dictionary] = [
		{"title": "Skin & Identity", "folded": false, "names": ["SpeciesNameInput", "SkinLabel", "SkinOption"]},
		{"title": "Spine & Girth", "folded": true, "names": ["LengthLabel", "LengthSlider", "ArchLabel", "ArchSlider", "JointsLabel", "JointsSlider", "GirthLabel", "GirthSlider"]},
		{"title": "Anatomy Parts", "folded": true, "names": ["BoneLabel", "BoneOption", "SymmetryCheck", "PartsVBox", "UndoPartBtn"]},
	]

	var moved_nodes: Dictionary = {}
	for sec in sections:
		var fc := FoldableContainer.new()
		fc.title = str(sec.get("title", "Section"))
		fc.foldable_group = group
		var inner := VBoxContainer.new()
		inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fc.add_child(inner)
		var name_list: Array = sec.get("names", [])
		for node_name in name_list:
			var n := left_vbox.get_node_or_null(str(node_name))
			if n:
				n.reparent(inner, false)
				moved_nodes[n] = true
		fc.folded = bool(sec.get("folded", true))
		left_vbox.add_child(fc)
		_hud_foldables.append(fc)

	# Collect any remaining dynamic controls (e.g., advanced sculpt sliders/pickers) into Tier 3 accordion
	var leftover: Array[Node] = []
	for child in left_vbox.get_children():
		if child == null or child.name == "TitleLabel" or child is FoldableContainer or moved_nodes.has(child):
			continue
		leftover.append(child)
	if leftover.size() > 0:
		var adv_fc := FoldableContainer.new()
		adv_fc.title = "Advanced Sculpt"
		adv_fc.foldable_group = group
		var adv_inner := VBoxContainer.new()
		adv_inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		adv_fc.add_child(adv_inner)
		for n in leftover:
			n.reparent(adv_inner, false)
		adv_fc.folded = true
		left_vbox.add_child(adv_fc)
		_hud_foldables.append(adv_fc)

	# Tier 1: Compact floating top bar with drawer toggles
	var top_bar := HBoxContainer.new()
	top_bar.name = "TopDrawerBar"
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 12.0
	top_bar.offset_top = 8.0
	top_bar.offset_right = -12.0
	top_bar.offset_bottom = 44.0

	_left_drawer_btn = Button.new()
	_left_drawer_btn.custom_minimum_size = Vector2(116, 36)
	_left_drawer_btn.pressed.connect(_on_toggle_left_drawer)
	top_bar.add_child(_left_drawer_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(spacer)

	_right_drawer_btn = Button.new()
	_right_drawer_btn.custom_minimum_size = Vector2(126, 36)
	_right_drawer_btn.pressed.connect(_on_toggle_right_drawer)
	top_bar.add_child(_right_drawer_btn)

	root_layout.add_child(top_bar)

	# Tier 2: Collapse drawers by default on mobile so 85%+ of the 3D viewport is unobstructed
	var is_mobile: bool = OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")
	var default_open: bool = (not is_mobile) or is_qa_capture
	set_drawers_open(default_open, default_open)


func _on_toggle_left_drawer() -> void:
	set_drawers_open(not _left_drawer_open, _right_drawer_open)


func _on_toggle_right_drawer() -> void:
	set_drawers_open(_left_drawer_open, not _right_drawer_open)


func set_drawers_open(left_open: bool, right_open: bool) -> void:
	_left_drawer_open = left_open
	_right_drawer_open = right_open

	var left_panel := get_node_or_null("CanvasLayer/RootLayout/LeftPanel") as Control
	if left_panel:
		left_panel.visible = left_open
		left_panel.mouse_filter = Control.MOUSE_FILTER_STOP if left_open else Control.MOUSE_FILTER_IGNORE
	var right_panel := get_node_or_null("CanvasLayer/RootLayout/RightPanel") as Control
	if right_panel:
		right_panel.visible = right_open
		right_panel.mouse_filter = Control.MOUSE_FILTER_STOP if right_open else Control.MOUSE_FILTER_IGNORE

	if _left_drawer_btn:
		_left_drawer_btn.text = "◀ Hide Sculpt" if left_open else "▶ Sculpt"
	if _right_drawer_btn:
		_right_drawer_btn.text = "Hide Stats ▶" if right_open else "◀ Stats & DNA"


func _setup_species_gallery_ui() -> void:
	var right_vbox := get_node_or_null("CanvasLayer/RootLayout/RightPanel/RightVBox") as VBoxContainer
	if right_vbox == null:
		return
	var sep := HSeparator.new()
	right_vbox.add_child(sep)

	var gal_label := Label.new()
	gal_label.text = "Saved Species Gallery:"
	right_vbox.add_child(gal_label)

	var row := HBoxContainer.new()
	row.name = "SpeciesGalleryRow"
	_gallery_option = OptionButton.new()
	_gallery_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_gallery_option)

	var load_btn := Button.new()
	load_btn.text = "Load"
	load_btn.pressed.connect(_on_load_gallery_species)
	row.add_child(load_btn)

	right_vbox.add_child(row)
	_refresh_species_gallery()


func _refresh_species_gallery() -> void:
	if _gallery_option == null:
		return
	_gallery_option.clear()
	var entries: Array[Dictionary] = DNAStorage.list_saved_creatures()
	if entries.is_empty():
		_gallery_option.add_item("(No saved .luca.json yet)")
		_gallery_option.set_item_metadata(0, "")
		return
	for i in range(entries.size()):
		var entry: Dictionary = entries[i]
		_gallery_option.add_item(str(entry.get("name", "specimen")))
		_gallery_option.set_item_metadata(i, str(entry.get("path", "")))


func _on_load_gallery_species() -> void:
	if _gallery_option == null or _gallery_option.item_count == 0:
		return
	var sel_idx: int = _gallery_option.selected
	if sel_idx < 0:
		return
	var fpath: String = str(_gallery_option.get_item_metadata(sel_idx))
	if fpath.is_empty():
		status_label.text = "Save a creature first to populate the gallery."
		return
	var loaded: CreatureDNA = DNAStorage.load_dna_json(fpath)
	if loaded == null:
		status_label.text = "Failed to load species from %s" % fpath
		return
	working_dna = loaded
	species_input.text = working_dna.species_name
	length_slider.value = working_dna.spine_length_scale
	arch_slider.value = working_dna.spine_arch
	joints_slider.value = working_dna.spine_segment_count
	girth_slider.value = working_dna.body_girth_scale
	_rebuild_bone_dropdown()
	_apply_and_refresh("Loaded saved species: %s" % working_dna.species_name)
