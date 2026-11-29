extends Node3D
## In-Engine 3D Creature Sculpting Lab Controller.
## Edits CreatureDNA live, places mirrored parts on the torso surface,
## displays deterministic trade-off telemetry, and exports .luca.json, Base64, and PNG Cards.

const PREVIEW_RULES := preload("res://resources/ecology/sanctuary_diversity.tres")

@onready var turntable: Node3D = $StudioStage/Turntable
@onready var rig: CreatureRig = $StudioStage/Turntable/CreatureRig
@onready var species_input: LineEdit = $CanvasLayer/RootLayout/LeftPanel/LeftScroll/LeftVBox/SpeciesNameInput
@onready var skin_option: OptionButton = $CanvasLayer/RootLayout/LeftPanel/LeftScroll/LeftVBox/SkinOption
@onready var symmetry_check: CheckButton = $CanvasLayer/RootLayout/LeftPanel/LeftScroll/LeftVBox/SymmetryCheck
@onready var length_slider: HSlider = $CanvasLayer/RootLayout/LeftPanel/LeftScroll/LeftVBox/LengthSlider
@onready var arch_slider: HSlider = $CanvasLayer/RootLayout/LeftPanel/LeftScroll/LeftVBox/ArchSlider
@onready var joints_slider: HSlider = $CanvasLayer/RootLayout/LeftPanel/LeftScroll/LeftVBox/JointsSlider
@onready var girth_slider: HSlider = $CanvasLayer/RootLayout/LeftPanel/LeftScroll/LeftVBox/GirthSlider
@onready var parts_container: VBoxContainer = $CanvasLayer/RootLayout/LeftPanel/LeftScroll/LeftVBox/PartsVBox
@onready var stats_label: RichTextLabel = $CanvasLayer/RootLayout/RightPanel/RightVBox/StatsRichText
@onready var dna_code_input: LineEdit = $CanvasLayer/RootLayout/RightPanel/RightVBox/DnaCodeInput
@onready var status_label: Label = $CanvasLayer/RootLayout/BottomBar/StatusLabel

var palette := preload("res://scripts/creator/part_palette.gd").new()
var _tap_kind := ""
var _inspecting_placement := false
var touch_navigation := preload("res://scripts/core/touch_navigation.gd").new()
var working_dna: CreatureDNA = null
var _orbit_dragging: bool = false
var _last_mouse_pos: Vector2 = Vector2.ZERO
var _selected_joint_idx: int = 1
var _armed_part_id: String = ""
var _pointer := -2 # -1 is the mouse, nonnegative IDs belong to fingers.
var _drag_origin := Vector2.ZERO
var _editing := -1
var _selection: Array[int] = []
var _ghost := Label.new()
var _part_scale_slider: HSlider = null
var _part_tint := ""
var _part_color_picker: ColorPickerButton = null
var _joint_radius_slider: HSlider = null
var _joint_handles_root: Node3D = null
var _show_handles_check: CheckButton = null


func _ready() -> void:
	$StudioCamera.add_child(touch_navigation)
	rig.preview_mode = true
	var ped := get_node_or_null("StudioStage/Pedestal") as MeshInstance3D
	if ped:
		ped.material_override = PBRTextureFactory.make_pbr_standard_material(
			"lab_pedestal", Color("#111b24"), Color("#243442"), 0.05, 0.55, 0.85, 5.0
		)
	working_dna = DNAStorage.active_player_dna.duplicate(true) if DNAStorage.active_player_dna else CreatureDNA.create_default()
	WorldSaveManager.register_lineage(working_dna)
	palette.discovery_dna = working_dna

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


	length_slider.value = working_dna.spine_length_scale
	arch_slider.value = working_dna.spine_arch
	joints_slider.value = working_dna.spine_segment_count
	girth_slider.value = working_dna.body_girth_scale
	length_slider.value_changed.connect(_on_length_changed)
	arch_slider.value_changed.connect(_on_arch_changed)
	joints_slider.value_changed.connect(_on_joints_changed)
	girth_slider.value_changed.connect(_on_girth_changed)

	parts_container.add_child(palette)
	palette.part_chosen.connect(_inspect_option)
	palette.setup(rig)
	# Keep the pictures in the left rail and their readout beside the creature.
	var right := stats_label.get_parent()
	palette.details.reparent(right)
	right.move_child(palette.details, 0)
	palette.details.add_theme_font_size_override("font_size", 16)
	var totals := Button.new()
	totals.text = "Creature totals"
	totals.toggle_mode = true
	totals.alignment = HORIZONTAL_ALIGNMENT_LEFT
	totals.tooltip_text = "Show biomechanics and genome details"
	right.add_child(totals)
	right.move_child(totals, stats_label.get_index())
	totals.toggled.connect(stats_label.set_visible)
	right.get_node("TelemetryHeader").hide()
	stats_label.hide()
	var panel := right.get_parent()
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	right.reparent(scroll)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sharing := Button.new()
	sharing.text = "DNA files & sharing"
	sharing.toggle_mode = true
	sharing.alignment = HORIZONTAL_ALIGNMENT_LEFT
	right.add_child(sharing)
	right.move_child(sharing, right.get_node("ExportJsonBtn").get_index())
	for node_name in ["ExportJsonBtn", "ExportPngBtn", "DnaCodeInput", "CodeRow"]:
		var control := right.get_node(node_name) as Control
		control.hide()
		sharing.toggled.connect(control.set_visible)
	var size_inspector := func():
		# A queued layout signal can arrive after changing scenes.
		var viewport := get_viewport()
		if viewport == null:
			return
		var available := viewport.get_visible_rect().size.y - 76.0
		panel.offset_bottom = panel.offset_top + minf(available, right.get_combined_minimum_size().y + 24)
	panel.anchor_bottom = 0.0
	right.minimum_size_changed.connect(size_inspector)
	get_viewport().size_changed.connect(size_inspector)
	size_inspector.call_deferred()
	for rail in [panel, parts_container.get_parent().get_parent().get_parent()]:
		var frame := StyleBoxFlat.new()
		frame.bg_color = Color("#11242deb")
		frame.set_corner_radius_all(8)
		frame.content_margin_left = 10
		frame.content_margin_right = 10
		frame.content_margin_top = 8
		frame.content_margin_bottom = 8
		rail.add_theme_stylebox_override("panel", frame)
	symmetry_check.toggled.connect(func(_on: bool): _refresh_part_card())

	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghost.hide()
	$CanvasLayer.add_child(_ghost)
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
	_apply_and_refresh("Choose a category to browse parts.")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouse and touch_navigation.pinched:
		_orbit_dragging = false
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_adjust_selected_joint_radius(0.08)
			return
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_adjust_selected_joint_radius(-0.08)
			return
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				if _try_pick_joint_handle(event.position):
					return

			_orbit_dragging = event.pressed
			_last_mouse_pos = event.position
	elif event is InputEventMouseMotion and _orbit_dragging:
		var delta: Vector2 = event.position - _last_mouse_pos
		_last_mouse_pos = event.position
		turntable.rotate_y(delta.x * 0.012)
		turntable.rotation.x = clampf(turntable.rotation.x + delta.y * 0.008, -0.75, 0.75)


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


func _on_joints_changed(val: float) -> void:
	working_dna.spine_segment_count = int(val)
	_apply_and_refresh("Spine joints: %d" % int(val))


func _on_girth_changed(val: float) -> void:
	working_dna.body_girth_scale = val
	_apply_and_refresh("Body girth scale: %.2fx" % val)


func _on_arch_changed(val: float) -> void:
	working_dna.spine_arch = val
	_apply_and_refresh("Spine arch curvature: %.2f" % val)


func _on_undo_part_pressed() -> void:
	if working_dna.parts.is_empty():
		return
	var group: int = working_dna.parts.back().get("placement", 0)
	working_dna.parts.pop_back()
	if group > 0:
		for index in range(working_dna.parts.size() - 1, -1, -1):
			if working_dna.parts[index].get("placement", 0) == group:
				working_dna.parts.remove_at(index)
	_selection.clear()
	_inspecting_placement = false
	_apply_and_refresh("Removed last placement.")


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
	_selection.clear()
	_inspecting_placement = false
	working_dna = imported
	WorldSaveManager.register_lineage(working_dna)
	palette.discovery_dna = working_dna
	palette.show_categories()
	species_input.text = working_dna.species_name
	length_slider.value = working_dna.spine_length_scale
	arch_slider.value = working_dna.spine_arch
	_apply_and_refresh("Imported creature '%s' (hash %s)" % [working_dna.species_name, working_dna.genome_hash.substr(0, 8)])


func _on_spawn_world_pressed() -> void:
	DNAStorage.active_player_dna = working_dna.duplicate(true)
	DNAStorage.save_dna_json(DNAStorage.active_player_dna)
	if WorldSaveManager.in_discovery():
		var state := WorldSaveManager.load_player_state("peer_1")
		state["dna"] = working_dna.to_dict()
		WorldSaveManager.save_player_state("peer_1", state)
	if WorldSaveManager.active_world_id.is_empty():
		WorldSaveManager.create_world("Lab_Preview_World", PREVIEW_RULES.resource_path)
	get_tree().change_scene_to_file("res://scenes/world/biome_world.tscn")


func _on_back_menu_pressed() -> void:
	DNAStorage.active_player_dna = working_dna.duplicate(true)
	get_tree().change_scene_to_file("res://scenes/main/main.tscn")


func _apply_and_refresh(msg: String) -> void:
	working_dna.recompute_hash()
	rig.apply_dna(working_dna)
	palette.refresh_skin(rig, working_dna)
	_rebuild_joint_handles()
	dna_code_input.text = working_dna.to_base64_code()

	var st := working_dna.compute_derived_stats()
	var viability: String = "TERRESTRIAL VIABLE" if bool(st.get("terrestrial_viable", false)) else "AQUATIC-DEPENDENT (Need Limbs + Scales/Chitin)"
	stats_label.text = (
		"[b]Genome Hash:[/b] %s\n" % working_dna.genome_hash.substr(0, 12)
		+ "[b]Total EP Cost:[/b] %d EP\n" % int(st.get("ep_cost", 0))
		+ "[b]Sprint energy:[/b] %.2f ATP/s\n" % (float(st.sprint_atp) * _metabolic_multiplier())
		+ "[b]Swim Thrust:[/b] %.1f (%.2fx water)\n" % [float(st.get("thrust", 0.0)), float(st.get("water_speed_mult", 1.0))]
		+ "[b]1G Land Grip:[/b] %.1f (%.2fx land)\n" % [float(st.get("grip", 0.0)), float(st.get("land_speed_mult", 1.0))]
		+ "[b]Armor:[/b] %.0f%%\n" % float(st.get("armor", 0.0))
		+ "[b]Desiccation Shield:[/b] %.0f%%\n" % (float(st.get("desiccation_resistance", 0.0)) * 100.0)
		+ "[b]Predatory Bite:[/b] %.0f | [b]Social:[/b] %.0f\n" % [float(st.get("bite", 0.0)), float(st.get("social", 0.0))]
		+ "[b]Chief Scientist:[/b] %s" % viability
	)
	status_label.text = msg
	_refresh_part_card()


func _build_advanced_sculpt_controls() -> void:
	var left_vbox := get_node_or_null("CanvasLayer/RootLayout/LeftPanel/LeftScroll/LeftVBox") as VBoxContainer
	if left_vbox == null:
		return
	left_vbox.custom_minimum_size.x = 240.0
	var scroll := left_vbox.get_parent() as ScrollContainer
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var zoom_label := Label.new()
	zoom_label.text = "Camera zoom"
	left_vbox.add_child(zoom_label)
	left_vbox.move_child(zoom_label, skin_option.get_index() + 1)
	var zoom := HSlider.new()
	zoom.name = "CameraZoom"
	zoom.min_value = 20
	zoom.max_value = 90
	zoom.value = 110 - $StudioCamera.fov
	zoom.value_changed.connect(func(value: float): $StudioCamera.fov = 110 - value)
	touch_navigation.zoom_changed.connect(func(fov: float): zoom.set_value_no_signal(110 - fov))
	left_vbox.add_child(zoom)
	left_vbox.move_child(zoom, zoom_label.get_index() + 1)
	if symmetry_check:
		symmetry_check.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var j_lbl := Label.new()
	j_lbl.text = "Joint radius"
	j_lbl.tooltip_text = "Adjust the selected joint here or with the mouse wheel."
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

	var s_lbl := Label.new()
	s_lbl.text = "Placed Part Scale:"
	left_vbox.add_child(s_lbl)

	_part_scale_slider = HSlider.new()
	_part_scale_slider.min_value = 0.4
	_part_scale_slider.max_value = 2.0
	_part_scale_slider.step = 0.05
	_part_scale_slider.value = 1.0
	left_vbox.add_child(_part_scale_slider)
	left_vbox.move_child(s_lbl, parts_container.get_index() + 1)
	left_vbox.move_child(_part_scale_slider, s_lbl.get_index() + 1)
	_part_scale_slider.value_changed.connect(_resize_selected)

	var c_row := HBoxContainer.new()
	var c_lbl := Label.new()
	c_lbl.text = "Part Color:"
	c_row.add_child(c_lbl)
	_part_color_picker = ColorPickerButton.new()
	_part_color_picker.color = Color("#d6c298")
	_part_color_picker.color_changed.connect(func(value: Color): _part_tint = "#" + value.to_html(false))
	_part_color_picker.custom_minimum_size = Vector2(64, 28)
	c_row.add_child(_part_color_picker)
	left_vbox.add_child(c_row)
	var sculpt := Button.new()
	sculpt.text = "Body & skin controls"
	sculpt.toggle_mode = true
	sculpt.alignment = HORIZONTAL_ALIGNMENT_LEFT
	left_vbox.add_child(sculpt)
	left_vbox.move_child(sculpt, left_vbox.get_node("SkinLabel").get_index())
	for control in left_vbox.get_children():
		if control.get_index() > sculpt.get_index() and control.name != "UndoPartBtn":
			control.hide()
			sculpt.toggled.connect(control.set_visible)
	# Focus the skin selector programmatically only after revealing its group.
	sculpt.name = "BodyControls"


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


func _input(event: InputEvent) -> void:
	if not is_node_ready():
		return
	var id := -1
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		id = event.index
	elif not (event is InputEventMouseButton or event is InputEventMouseMotion):
		return
	elif event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		if event.pressed and not event.canceled:
			if _pointer != -2 and id != _pointer:
				_end_drag()
				return
			if _begin_drag(event.position, id):
				get_viewport().set_input_as_handled()
		elif id == _pointer:
			if not event.canceled and not touch_navigation._over_ui(event.position) and (_editing < 0 or event.position.distance_to(_drag_origin) > 5):
				var hit := _raycast_layer(event.position, 32768)
				if not hit.is_empty():
					place_surface(_armed_part_id, rig.to_local(hit.position))
			_end_drag()
			get_viewport().set_input_as_handled()
	elif id == _pointer:
		_ghost.position = event.position + Vector2(12, -18)
		_ghost.visible = event.position.distance_to(_drag_origin) > 5
		get_viewport().set_input_as_handled()


func _begin_drag(point: Vector2, id: int) -> bool:
	var scroll := parts_container.get_parent().get_parent() as ScrollContainer
	_editing = -1
	_armed_part_id = ""
	if scroll.get_global_rect().has_point(point):
		for button: Button in palette.buttons.values():
			if button.has_meta("part_id") and button.get_global_rect().has_point(point):
				_armed_part_id = button.get_meta("part_id")
				palette.choose(_armed_part_id)
				_tap_kind = _armed_part_id
				break
	if _armed_part_id.is_empty():
		if touch_navigation._over_ui(point) or touch_navigation.pinched:
			return false
		var hit := _raycast_layer(point, 131072)
		if hit.is_empty():
			if _tap_kind == "" or _raycast_layer(point, 32768).is_empty():
				return false
			_armed_part_id = _tap_kind
			_pointer = id
			_drag_origin = point
			return true
		_editing = hit.collider.get_meta("part_index")
		if _editing < 0 or _editing >= working_dna.parts.size():
			return false
		_tap_kind = ""
		_select_part(_editing)
		_armed_part_id = working_dna.parts[_editing].part_id
	_pointer = id
	_drag_origin = point
	_ghost.text = CreatureDNA.PART_CATALOG[_armed_part_id].name
	return true


func _end_drag() -> void:
	_pointer = -2
	_editing = -1
	_ghost.hide()
	_armed_part_id = ""


func _select_part(index: int) -> void:
	_selection.assign([index])
	var part: Dictionary = working_dna.parts[index]
	var group: int = part.get("placement", 0)
	if group == 0 and not part.has("surface_t") and int(part.get("side", 0)) != 0:
		# Earlier genomes store left/right copies as opposite bone offsets.
		# Link an unambiguous reflected copy when selecting that legacy pair.
		var offset: Array = part.get("offset", [0, 0, 0])
		var matches: Array[int] = []
		for i in range(working_dna.parts.size()):
			var other: Dictionary = working_dna.parts[i]
			if other.has("surface_t") or other.part_id != part.part_id or other.get("bone_name") != part.get("bone_name"):
				continue
			var o: Array = other.get("offset", [0, 0, 0])
			if other.get("side", 0) == -part.side and is_equal_approx(float(o[0]), -float(offset[0])) and is_equal_approx(float(o[1]), float(offset[1])) and is_equal_approx(float(o[2]), float(offset[2])):
				matches.append(i)
		if matches.size() == 1:
			_selection.append(matches[0])
	if group > 0:
		for i in range(working_dna.parts.size()):
			if i != index and working_dna.parts[i].get("placement", 0) == group:
				_selection.append(i)
	for title in palette.CATEGORIES:
		if part.part_id in palette.CATEGORIES[title]:
			if palette.category != title:
				palette.open_category(title)
			palette.choose(part.part_id)
			break
	_tap_kind = ""
	_inspecting_placement = true
	_refresh_part_card()
	_part_scale_slider.set_value_no_signal(part.get("scale", 1.0))
	status_label.text = "Editing %s · %s" % [part.part_id, "linked pair" if _selection.size() == 2 else "single part"]


func _resize_selected(value: float) -> void:
	if _selection.is_empty():
		return
	for index in _selection:
		working_dna.parts[index].scale = value
	_apply_and_refresh("Part scale %.2fx" % value)


func _next_placement_id() -> int:
	var group := 1
	for existing in working_dna.parts:
		group = maxi(group, int(existing.get("placement", 0)) + 1)
	return group


func place_surface(kind: String, point: Vector3) -> void:
	if _editing < 0 and not WorldSaveManager.part_available(kind, working_dna):
		return
	var uv := rig.surface_coordinates(point)
	if _editing < 0:
		var group := _next_placement_id()
		_selection.clear()
		var count := 2 if symmetry_check.button_pressed and absf(cos(uv.y)) > 0.015 else 1
		for i in range(count):
			_selection.append(working_dna.parts.size())
			working_dna.parts.append({"part_id": kind, "placement": group,
				"scale": _part_scale_slider.value, "color_hex": _part_tint})
	if _editing >= 0 and _selection.size() == 2 and not working_dna.parts[_editing].has("surface_t"):
		var group := _next_placement_id()
		for index in _selection:
			working_dna.parts[index].placement = group
	for i in range(_selection.size()):
		var part: Dictionary = working_dna.parts[_selection[i]]
		part.surface_t = uv.x
		part.surface_angle = uv.y if i == 0 else PI - uv.y
		part.side = 1 if cos(part.surface_angle) >= 0.0 else -1
	_tap_kind = ""
	var result := "Linked pair" if _selection.size() == 2 else "Single part"
	_inspecting_placement = true
	_apply_and_refresh("%s · %s" % [CreatureDNA.PART_CATALOG[kind].name, result])

func _inspect_option(kind: String) -> void:
	_inspecting_placement = false
	_tap_kind = kind
	_refresh_part_card()
	if kind != "":
		status_label.text = "Drag the part or tap an open spot on the torso."


func _refresh_part_card() -> void:
	var kind := palette.selected_kind
	if kind.is_empty() or working_dna == null:
		return
	var part: Dictionary = CreatureDNA.PART_CATALOG[kind]
	var multiplier := _metabolic_multiplier()
	var count := 2 if symmetry_check.button_pressed else 1
	var lines := PackedStringArray([str(part.name), "", "Per part", "DNA cost   %d EP" % int(part.cost),
		"Sprint load   +%.2f ATP/s" % (float(part.sprint_atp) * multiplier), ""])
	var impacts := PackedStringArray()
	for stat in ["thrust", "grip", "armor", "bite", "social", "drag"]:
		if float(part[stat]) != 0.0:
			var title: String = {"thrust": "Swim thrust", "grip": "Land grip", "drag": "Water drag"}.get(stat, str(stat).capitalize())
			impacts.append(("%s %+.2f" if stat == "drag" else "%s %+.0f") % [title, float(part[stat])])
	lines.append("\n".join(impacts))
	lines.append("")
	if _inspecting_placement and not _selection.is_empty():
		count = _selection.size()
	if count == 2:
		lines.append("Pair   %d EP / +%.2f ATP/s" % [int(part.cost) * 2, float(part.sprint_atp) * multiplier * 2])
		if not _inspecting_placement:
			lines.append("Centerline places one.")
	else:
		lines.append("Single placement")
	palette.details.text = "\n".join(lines)
	palette.details.show()


func _metabolic_multiplier() -> float:
	var rules := WorldSaveManager.active_ruleset
	return rules.metabolic_drain_mult if rules else PREVIEW_RULES.metabolic_drain_mult
