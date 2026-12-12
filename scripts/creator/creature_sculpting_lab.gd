extends Node3D
## In-Engine 3D Creature Sculpting Lab Controller.
## Edits CreatureDNA live, places mirrored parts on the torso surface,
## displays deterministic trade-off telemetry, and exports .luca.json, Base64, and PNG Cards.

# Normalized torso width; release band prevents flicker during a drag.
const CENTERLINE_ENTER := 0.12
const CENTERLINE_EXIT := 0.17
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
const ExamplePanel := preload("res://scripts/creator/body_examples.gd")
var examples: ExamplePanel
var swim_button := Button.new()
var reproduction: OptionButton
var _star_controls := VBoxContainer.new()
var _arm_count := HSlider.new()
var _arm_reach := HSlider.new()
var _star_label := Label.new()
var _parent_dna: CreatureDNA
var _visit_state := {}
const Heredity := preload("res://resources/creature/inheritance.gd")
const FamilyPanel := preload("res://scripts/creator/family_panel.gd")
var family: FamilyPanel
const Reveal := preload("res://scripts/creator/offspring_reveal.gd")
var _reveal: Reveal
var _tap_kind := ""
var _inspecting_placement := false
var _transform_panel := VBoxContainer.new()
var _transform_rows := VBoxContainer.new()
var _transform_heading := Button.new()
var _knee_row := HBoxContainer.new()
var _knee_slider := HSlider.new()
var _knee_value := Label.new()
var _axis_sliders: Array[HSlider] = []
var _box := preload("res://scripts/creator/part_transform_box.gd").new()
var _gesture := ""
var _held := 0.0
var _last_tap_index := -1
var _last_tap_ms := -1000
var _last_tap_point := Vector2.ZERO
var _grab_offset := Vector2.ZERO
var _box_handle := Vector2.ZERO
var _box_start_size := Vector2.ONE
var _box_start_stretch := Vector3.ONE
var _box_axes := Vector2i(0, 1)
var _turn_axis := Vector3.BACK
var _turn_basis := Basis.IDENTITY
var _turn_start := 0.0
var _turn_center := Vector2.ZERO
var _edit_backup: Array = []
var _edit_selection_backup: Array[int] = []
var _centerline_partner: Dictionary = {}
var _centerline_partner_index := -1
var _changed_by_drag := false
var _under_box := -1
var touch_navigation := preload("res://scripts/core/touch_navigation.gd").new()
var working_dna: CreatureDNA = null
const DIRECT_EDITS := ["move", "resize", "rotate", "bend", "thickness"]
var _contacts := {}
var _guard_finger := -2
var _hold_framing := false
var _frame_fov := -1.0
var _frame_size := Vector2.ZERO
var _frame_rotation := Basis()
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
var _spine := preload("res://scripts/creator/spine_sculpt_handles.gd").new()
var _torso_button := Button.new()
var _segment_panel := VBoxContainer.new()
var _segment_readout := Label.new()
var _sculpt_depth := 0.0
var _offset_backup := PackedVector3Array()
var _radii_backup: Array = []
var _start_offset := Vector3.ZERO
var _start_radius := 1.0
var _radius_reference := 1.0
var _radius_direction := Vector2.UP
var _shape_dirty := false
var _exporting_card := false


func _ready() -> void:
	$CanvasLayer/RootLayout/BottomBar.add_child(OceanScore.make_button())
	status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	$StudioCamera.add_child(touch_navigation)
	# The Lab routes each touch once, after deciding who owns it.
	touch_navigation.set_process_input(false)
	rig.preview_mode = true
	working_dna = DNAStorage.active_player_dna.duplicate(true) if DNAStorage.active_player_dna else CreatureDNA.create_default()
	WorldSaveManager.register_lineage(working_dna)
	var arrived := DNAStorage.opening_offspring
	DNAStorage.opening_offspring = false
	if WorldSaveManager.in_discovery() or arrived:
		_visit_state = WorldSaveManager.load_player_state("peer_1")
		_parent_dna = CreatureDNA.from_dict(_visit_state.dna) if _visit_state.has("dna") else working_dna.duplicate(true)
		var visit: Dictionary = _visit_state.get("evolution_visit", {})
		if visit.get("lineage", "") == _parent_dna.lineage_id:
			if visit.has("child"):
				working_dna = CreatureDNA.from_dict(visit.child)
			else:
				# Preserve visits earned before parental snapshots were introduced.
				working_dna = _parent_dna.duplicate(true)
				working_dna.generation = _parent_dna.generation + 1
				working_dna.biolum_color_hex = visit.get("glow", working_dna.biolum_color_hex)
		$CanvasLayer/RootLayout/BottomBar/BackMenuBtn.text = "Return to world"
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
	palette.skin_chosen.connect(_choose_skin_tile)
	palette.pigment_chosen.connect(_change_pigment)
	palette.setup(rig)
	# Keep the pictures in the left rail and their readout beside the creature.
	var right := stats_label.get_parent()
	palette.details.reparent(right)
	right.move_child(palette.details, 0)
	palette.details.add_theme_font_size_override("font_size", 16)
	palette.colors.reparent(right)
	right.move_child(palette.colors, 1)
	_build_part_transform_controls(right)
	_build_segment_controls(right)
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
	$CanvasLayer.add_child(_box)
	$CanvasLayer.move_child(_box, 0)
	_build_advanced_sculpt_controls()
	_build_body_plans(right)
	var birth: Dictionary = _visit_state.get("evolution_visit", {})
	if _parent_dna and birth.has("child"):
		family = FamilyPanel.new()
		right.add_child(family)
		right.move_child(family, 1)
		var mate := CreatureDNA.from_dict(birth.mate_dna) if birth.has("mate_dna") else null
		family.setup(_parent_dna, mate, working_dna, birth.get("mutated", false))
		family.chosen.connect(_inherit_trait)
	_orient_design()
	$CanvasLayer.add_child(_spine)
	$CanvasLayer.move_child(_spine, 0)
	set_joint_handles_visible(false)
	_apply_and_refresh("Tap the torso to sculpt its segments. Double-click or hold a part to edit it.")
	if arrived and not _visit_state.get("evolution_visit", {}).is_empty():
		_start_reveal()


func _inherit_trait(key: String, value: Variant, message: String) -> void:
	if _reveal:
		return
	if swim_button.button_pressed:
		swim_button.button_pressed = false
	if key == "adaptation":
		working_dna.adaptation = value
	else:
		Heredity.express(working_dna, key, value)
	girth_slider.set_value_no_signal(working_dna.body_girth_scale)
	_sync_plan()
	_apply_and_refresh(message)


func _start_reveal() -> void:
	_toggle_swim(true)
	$CanvasLayer/RootLayout.modulate.a = 0
	_reveal = Reveal.new()
	rig.add_child(_reveal)
	_reveal.start(rig)


func _finish_reveal() -> void:
	_reveal.queue_free()
	_reveal = null
	rig.skeleton.visible = true
	_toggle_swim(false)
	$CanvasLayer/RootLayout.modulate.a = 1
	_apply_and_refresh("Your offspring is ready to sculpt.")


func _build_body_plans(right: VBoxContainer) -> void:
	if not _parent_dna:
		examples = ExamplePanel.new()
		right.add_child(examples)
		right.move_child(examples, 0)
		examples.drafts[""] = working_dna
		examples.setup()
		examples.loaded.connect(_load_example)
		reproduction = OptionButton.new()
		reproduction.name = "Reproduction"
		reproduction.add_item("Reproduction · Paired")
		reproduction.add_item("Reproduction · Budding")
		reproduction.custom_minimum_size.y = 40
		right.add_child(reproduction)
		right.move_child(reproduction, 1)
		reproduction.item_selected.connect(func(index: int):
			working_dna.budding = index == 1
			working_dna.lineage_id = ""
			working_dna.recompute_hash()
			WorldSaveManager.register_lineage(working_dna)
			_apply_and_refresh("Bud on your own." if index == 1 else "Call a mate from your lineage."))
	right.add_child(_star_controls)
	right.move_child(_star_controls, 0)
	swim_button.text = "Preview swim"
	swim_button.name = "PreviewSwim"
	swim_button.custom_minimum_size.y = 39
	swim_button.toggle_mode = true
	swim_button.toggled.connect(_toggle_swim)
	right.add_child(swim_button)
	right.move_child(swim_button, 0)
	_star_controls.add_child(_star_label)
	for slider in [_arm_count, _arm_reach]:
		var count: bool = slider == _arm_count
		slider.accessibility_name = "Arm count" if count else "Arm reach"
		slider.min_value = 3 if count else 0.25
		slider.max_value = 9 if count else 1.25
		slider.step = 1 if count else 0.01
		slider.custom_minimum_size.y = 34
		_star_controls.add_child(slider)
		slider.value_changed.connect(_change_star.bind(count))
	_sync_plan()


func _toggle_swim(on: bool) -> void:
	if on:
		_selection.clear()
		_inspecting_placement = false
		_box.hide()
		set_joint_handles_visible(false)
		_sync_transform_controls()
		_hold_framing = false
	rig.preview_swim = on
	rig.skeleton.transform = Transform3D.IDENTITY
	rig.gait_phase = 0.0
	rig.previous_yaw = rig.global_rotation.y
	rig.water_stroke = 0.0
	rig.apply_dna(working_dna)
	swim_button.text = "Stop preview" if on else "Preview swim"
	status_label.text = "Touch the creature or an editing control to pause." if on else "Ready to sculpt."


func _sync_family() -> void:
	if family:
		family.visible = palette.category == "" and not _inspecting_placement and not _spine.visible


func _sync_plan() -> void:
	_sync_family()
	var star := working_dna.body_plan == "star"
	_star_controls.visible = star and palette.category == "" and not _inspecting_placement
	_torso_button.visible = working_dna.body_plan == "spine"
	if examples:
		examples.visible = palette.category == "" and not _inspecting_placement and not _spine.visible
		reproduction.visible = examples.visible
		reproduction.select(int(working_dna.budding))
	_arm_count.set_value_no_signal(working_dna.arm_count)
	_arm_reach.set_value_no_signal(working_dna.arm_reach)
	_star_label.text = "Arms   %d     ·     Reach   %.2f" % [working_dna.arm_count, working_dna.arm_reach]


func _change_star(value: float, count: bool) -> void:
	if working_dna.body_plan != "star":
		return
	if count:
		working_dna.arm_count = roundi(value)
	else:
		working_dna.arm_reach = value
	_sync_plan()
	_apply_and_refresh("Shaped the disc and all %d arms." % working_dna.arm_count)


func _load_example(dna: CreatureDNA) -> void:
	if _parent_dna:
		return
	_load_design(dna)
	status_label.text = "Draft restored." if examples.current == "" else "Edit this creature or choose Return to my creature."


func _orient_design() -> void:
	var yaw: float = $StudioCamera.rotation.y
	turntable.rotation = Vector3.ZERO
	if working_dna.body_plan == "star":
		# Tilt the disc toward the camera about its own horizontal axis.
		turntable.rotation = Vector3(1.05, yaw, 0)
	elif working_dna.body_plan == "spine":
		for part in working_dna.parts:
			if part.part_id in ["octo_arm", "spiral_shell"]:
				turntable.rotation.y = yaw - 1.29
				break


func _load_design(dna: CreatureDNA) -> void:
	_selection.clear()
	_inspecting_placement = false
	_editing = -1
	_hold_framing = false
	_box.hide()
	set_joint_handles_visible(false)
	working_dna = dna
	palette.discovery_dna = working_dna
	palette.show_categories()
	species_input.text = dna.species_name
	length_slider.set_value_no_signal(dna.spine_length_scale)
	arch_slider.set_value_no_signal(dna.spine_arch)
	joints_slider.set_value_no_signal(dna.spine_segment_count)
	girth_slider.set_value_no_signal(dna.body_girth_scale)
	skin_option.select(CreatureDNA.SKIN_CATALOG.keys().find(dna.skin_archetype))
	_orient_design()
	_sync_plan()
	_apply_and_refresh("Loaded " + dna.species_name)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and _spine.visible and _pointer == -2:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_adjust_selected_joint_radius(0.08)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_adjust_selected_joint_radius(-0.08)


func _on_species_name_changed(new_text: String) -> void:
	working_dna.species_name = new_text
	working_dna.recompute_hash()
	dna_code_input.text = working_dna.to_base64_code()


func _on_skin_selected(idx: int) -> void:
	var skin_id: String = skin_option.get_item_metadata(idx)
	var old: Dictionary = CreatureDNA.SKIN_CATALOG[working_dna.skin_archetype]
	var changed := {}
	var defaults := {"base_color_hex": "base_hex", "highlight_color_hex": "highlight_hex", "biolum_color_hex": "biolum_hex"}
	for channel in defaults:
		var key: String = defaults[channel]
		if working_dna.get(channel) != old[key]:
			changed[channel] = working_dna.get(channel)
	working_dna.apply_skin_defaults(skin_id)
	for channel in changed:
		working_dna.set(channel, changed[channel])
	_apply_and_refresh("Applied skin texture: %s" % CreatureDNA.SKIN_CATALOG[skin_id]["name"])


func _choose_skin_tile(kind: String) -> void:
	var index := CreatureDNA.SKIN_CATALOG.keys().find(kind)
	skin_option.select(index)
	_on_skin_selected(index)


func _change_pigment(channel: String, color: Color) -> void:
	working_dna.set(channel, "#" + color.to_html(false))
	_apply_and_refresh("Applied %s pigment." % palette.pigment.to_lower())


func _on_length_changed(val: float) -> void:
	working_dna.spine_length_scale = val
	_apply_and_refresh("Spine length scale: %.2fx" % val)


func _on_joints_changed(val: float) -> void:
	var relative := float(_selected_joint_idx) / (working_dna.spine_segment_count - 1)
	working_dna.resample_segments(roundi(val))
	_selected_joint_idx = roundi(relative * (working_dna.spine_segment_count - 1))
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
	var spine_visible := _spine.visible
	var part_visible := _box.visible
	_spine.hide()
	_box.hide()
	_exporting_card = true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	_exporting_card = false
	_spine.visible = spine_visible
	_box.visible = part_visible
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
	if _parent_dna:
		imported.lineage_id = _parent_dna.lineage_id
		imported.budding = _parent_dna.budding
		imported.generation = working_dna.generation
		imported.parent_hashes = working_dna.parent_hashes.duplicate()
		imported.recessive = working_dna.recessive.duplicate(true)
		imported.adaptation = working_dna.adaptation
	if examples:
		examples.drafts[""] = imported
		examples.choose("")
	else:
		_load_design(imported)
	WorldSaveManager.register_lineage(working_dna)
	_apply_and_refresh("Imported creature '%s' (hash %s)" % [working_dna.species_name, working_dna.genome_hash.substr(0, 8)])


func _on_spawn_world_pressed() -> void:
	if _reveal:
		return
	if _parent_dna:
		var state := WorldSaveManager.load_player_state("peer_1")
		var error := _evolution_error(state)
		if not error.is_empty():
			status_label.text = error
			return
		var visit: Dictionary = state.evolution_visit
		working_dna.parent_hashes = PackedStringArray([str(visit.parent)])
		working_dna.budding = _parent_dna.budding
		if family and not _parent_dna.budding:
			Heredity.carry(working_dna, family.choices)
		if not _parent_dna.budding:
			working_dna.parent_hashes.append(str(visit.mate))
		if WorldSaveManager.in_discovery():
			state.ep = int(state.ep) - int(working_dna.upgrade_quote(_parent_dna).cost)
		state.evolution_visit = {}
		state.nutrition = 0.0
		state.dna = working_dna.to_dict()
		# Commit lineage, offspring and remaining balance in one player snapshot.
		if not WorldSaveManager.save_player_state("peer_1", state):
			status_label.text = "Could not save this offspring. Your visit is still available."
			return
	DNAStorage.active_player_dna = working_dna.duplicate(true)
	DNAStorage.save_dna_json(DNAStorage.active_player_dna)
	if WorldSaveManager.active_world_id.is_empty():
		var habitat := WorldSaveManager.preview_habitat
		var title := "Ocean Lab Preview" if habitat == "ocean" else "Lab_Preview_World"
		if not WorldSaveManager.load_world(title.to_lower().replace(" ", "_")):
			WorldSaveManager.create_world(title, PREVIEW_RULES.resource_path, 0, false, habitat)
	get_tree().change_scene_to_file("res://scenes/world/biome_world.tscn")


func _evolution_error(state: Dictionary) -> String:
	var visit: Dictionary = state.get("evolution_visit", {})
	if _parent_dna == null or visit.is_empty() or visit.get("lineage") != _parent_dna.lineage_id or visit.get("parent") != _parent_dna.genome_hash:
		return "Reproduce to open an evolution visit."
	if _parent_dna.budding != bool(visit.get("budding", false)) or (not _parent_dna.budding and str(visit.get("mate", "")).is_empty()):
		return "The visit does not match this lineage."
	if not WorldSaveManager.in_discovery():
		return ""
	var quote := working_dna.upgrade_quote(_parent_dna)
	for kind in quote.added:
		if not CreatureDNA.PART_CATALOG.has(kind) or not WorldSaveManager.part_available(kind, working_dna):
			return "Discover this part in your world before adding it."
	var missing := int(quote.cost) - int(state.get("ep", 0))
	return "Earn %d more EP or reduce your upgrades." % missing if missing > 0 else ""


func _on_back_menu_pressed() -> void:
	if _parent_dna:
		DNAStorage.active_player_dna = _parent_dna.duplicate(true)
		get_tree().change_scene_to_file("res://scenes/world/biome_world.tscn")
		return
	DNAStorage.active_player_dna = working_dna.duplicate(true)
	get_tree().change_scene_to_file("res://scenes/main/main.tscn")


func _apply_and_refresh(msg: String) -> void:
	if family:
		if not _parent_dna.budding:
			Heredity.carry(working_dna, family.choices)
		family.refresh(working_dna)
	working_dna.recompute_hash()
	rig.apply_dna(working_dna)
	palette.refresh_skin(rig, working_dna)
	_spine.dirty = true
	_sync_segment_controls()
	dna_code_input.text = working_dna.to_base64_code()

	var st := working_dna.compute_derived_stats()
	var viability := _land_advice(st)
	stats_label.text = (
		"[b]Genome Hash:[/b] %s\n" % working_dna.genome_hash.substr(0, 12)
		+ "[b]Total EP Cost:[/b] %d EP\n" % int(st.get("ep_cost", 0))
		+ "[b]Sprint energy:[/b] %.2f ATP/s\n" % (float(st.sprint_atp) * _metabolic_multiplier())
		+ "[b]Swim Thrust:[/b] %.1f (%.2fx water)\n" % [float(st.get("thrust", 0.0)), float(st.get("water_speed_mult", 1.0))]
		+ "[b]1G Land Grip:[/b] %.1f (%.2fx land)\n" % [float(st.get("grip", 0.0)), float(st.get("land_speed_mult", 1.0))]
		+ "[b]Armor:[/b] %.0f%%\n" % float(st.get("armor", 0.0))
		+ "[b]Drying resistance:[/b] %.0f%%\n" % (float(st.get("desiccation_resistance", 0.0)) * 100.0)
		+ "[b]Predatory Bite:[/b] %.0f | [b]Social:[/b] %.0f\n" % [float(st.get("bite", 0.0)), float(st.get("social", 0.0))]
		+ "[b]Chief Scientist:[/b] %s" % viability
	)
	status_label.text = msg
	if working_dna.generation > 1:
		stats_label.text += "\nGeneration %d" % working_dna.generation
	if not working_dna.adaptation.is_empty():
		var adaptation: Array = CreatureDNA.ADAPTATIONS[working_dna.adaptation]
		stats_label.text += "\n%s · %s" % adaptation
	if _parent_dna:
		var commit_button := $CanvasLayer/RootLayout/BottomBar/SpawnWorldBtn as Button
		var quote := working_dna.upgrade_quote(_parent_dna)
		commit_button.text = "Hatch · %d / %d EP" % [quote.cost, int(_visit_state.get("ep", 0))]
		if not WorldSaveManager.in_discovery():
			commit_button.text = "Hatch offspring"
		commit_button.tooltip_text = _evolution_error(_visit_state)
		commit_button.disabled = not commit_button.tooltip_text.is_empty()
		if commit_button.disabled:
			status_label.text = commit_button.tooltip_text
	_refresh_part_card()


func _land_advice(stats: Dictionary) -> String:
	if stats.terrestrial_viable:
		return "Land viable. This creature has enough grip and drying resistance for life on land."
	var needs := PackedStringArray()
	if stats.grip < CreatureDNA.LAND_GRIP_REQUIRED:
		needs.append("raise land grip from %.0f to %.0f" % [stats.grip, CreatureDNA.LAND_GRIP_REQUIRED])
	if stats.desiccation_resistance < CreatureDNA.LAND_DRYING_RESISTANCE:
		needs.append("raise drying resistance from %.0f%% to %.0f%%" % [100.0 * stats.desiccation_resistance, 100.0 * CreatureDNA.LAND_DRYING_RESISTANCE])
	return "Aquatic-dependent. To evolve on land, %s." % " and ".join(needs)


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
	_torso_button.name = "SculptTorso"
	_torso_button.text = "Sculpt torso"
	_torso_button.toggle_mode = true
	_torso_button.custom_minimum_size.y = 36
	_torso_button.toggled.connect(set_joint_handles_visible)
	left_vbox.add_child(_torso_button)
	left_vbox.move_child(_torso_button, parts_container.get_index() + 1)

	var s_lbl := Label.new()
	s_lbl.text = "Placed Part Scale:"
	left_vbox.add_child(s_lbl)

	_part_scale_slider = HSlider.new()
	_part_scale_slider.min_value = 0.4
	_part_scale_slider.max_value = 2.0
	_part_scale_slider.step = 0.05
	_part_scale_slider.value = 1.0
	left_vbox.add_child(_part_scale_slider)
	left_vbox.move_child(s_lbl, _torso_button.get_index() + 1)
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
	_hold_framing = true
	_ensure_segment_radii_sized()
	_selected_joint_idx = clampi(_selected_joint_idx, 0, working_dna.segment_radii.size() - 1)
	working_dna.segment_radii[_selected_joint_idx] = val
	_apply_and_refresh("Joint spine_%d radius: %.2fx" % [_selected_joint_idx, val])


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		_contacts.clear()
		_guard_finger = -2
		if _pointer != -2:
			_end_drag(true)


func _build_segment_controls(right: VBoxContainer) -> void:
	right.add_child(_segment_panel)
	right.move_child(_segment_panel, 0)
	var row := HBoxContainer.new()
	_segment_panel.add_child(row)
	for direction in [-1, 1]:
		var button := Button.new()
		button.text = "‹" if direction < 0 else "›"
		button.accessibility_name = "Previous segment" if direction < 0 else "Next segment"
		button.custom_minimum_size = Vector2(44, 38)
		button.pressed.connect(_step_joint.bind(direction))
		row.add_child(button)
		if direction < 0:
			_segment_readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_segment_readout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(_segment_readout)
	_joint_radius_slider = HSlider.new()
	_joint_radius_slider.min_value = 0.35
	_joint_radius_slider.max_value = 2.5
	_joint_radius_slider.step = 0.01
	_joint_radius_slider.accessibility_name = "Selected segment thickness"
	_joint_radius_slider.value_changed.connect(_on_joint_radius_slider_changed)
	_segment_panel.add_child(_joint_radius_slider)
	var actions := HBoxContainer.new()
	_segment_panel.add_child(actions)
	var side := Button.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.name = "SideView"
	side.text = "Side view"
	side.pressed.connect(func():
		turntable.rotation = Vector3(0, $StudioCamera.rotation.y - PI * 0.5, 0))
	actions.add_child(side)
	var reset := Button.new()
	reset.text = "Reset segment"
	reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset.pressed.connect(func():
		working_dna.set_segment_offset(_selected_joint_idx, Vector3.ZERO)
		_on_joint_radius_slider_changed(1.0))
	actions.add_child(reset)


func _step_joint(direction: int) -> void:
	_selected_joint_idx = posmod(_selected_joint_idx + direction, working_dna.spine_segment_count)
	_sync_segment_controls()


func _sync_segment_controls() -> void:
	if not _spine.visible or working_dna == null:
		return
	var count := working_dna.spine_segment_count
	_selected_joint_idx = clampi(_selected_joint_idx, 0, count - 1)
	var radius := working_dna.get_segment_radius_mult(float(_selected_joint_idx) / (count - 1))
	_joint_radius_slider.set_value_no_signal(radius)
	_segment_readout.text = "Segment %d / %d   ·   %.2f×" % [_selected_joint_idx + 1, count, radius]
	_spine.update_handles(rig, $StudioCamera, _selected_joint_idx)


func set_joint_handles_visible(show_handles: bool) -> void:
	if working_dna.body_plan != "spine" and show_handles:
		palette.show_categories()
		_sync_plan()
		status_label.text = "Use the arm sliders to shape the disc." if working_dna.body_plan == "star" else "Choose a part to place on the bell."
		return
	_spine.visible = show_handles
	_segment_panel.visible = show_handles
	_torso_button.set_pressed_no_signal(show_handles)
	if is_node_ready():
		_sync_plan()
	if show_handles:
		_selection.clear()
		_inspecting_placement = false
		_tap_kind = ""
		palette.show_categories()
		_box.hide()
		_sync_transform_controls()
		_sync_segment_controls()
		status_label.text = "Drag a spine dot to bend. Pull the gold arrow to change its thickness."


func _start_segment(point: Vector2, id: int, index: int, thickness: bool) -> void:
	_hold_framing = true
	_selected_joint_idx = index
	_sync_segment_controls()
	_pointer = id
	_drag_origin = point
	_gesture = "thickness" if thickness else "bend"
	var camera := $StudioCamera as Camera3D
	var t := float(index) / (working_dna.spine_segment_count - 1)
	_sculpt_depth = -camera.to_local(rig.to_global(rig._sample_spine_center(t))).z
	_offset_backup = working_dna.segment_offsets.duplicate()
	_radii_backup = working_dna.segment_radii.duplicate()
	_start_offset = working_dna.segment_offset(index)
	_start_radius = working_dna.get_segment_radius_mult(t)
	_radius_direction = _spine.radius_direction
	_radius_reference = maxf(34.0, _spine.radius_handle.distance_to(_spine.points[index]) - 25.0)


func _drag_segment(point: Vector2) -> void:
	if _gesture == "bend":
		var camera := $StudioCamera as Camera3D
		var start := rig.to_local(camera.project_position(_drag_origin, _sculpt_depth))
		var shift := rig.to_local(camera.project_position(point, _sculpt_depth)) - start
		shift.z /= 1.85 * working_dna.spine_length_scale
		working_dna.set_segment_offset(_selected_joint_idx, _start_offset + shift)
	else:
		_ensure_segment_radii_sized()
		var travel := (point - _drag_origin).dot(_radius_direction)
		working_dna.segment_radii[_selected_joint_idx] = snappedf(clampf(_start_radius * (1.0 + travel / _radius_reference), 0.35, 2.5), 0.01)
	_changed_by_drag = true
	_shape_dirty = true


func _raycast_layer(screen_pos: Vector2, mask: int) -> Dictionary:
	var cam := get_node_or_null("StudioCamera") as Camera3D
	if cam == null:
		return {}
	var from := cam.project_ray_origin(screen_pos)
	var to := from + cam.project_ray_normal(screen_pos) * 40.0
	var params := PhysicsRayQueryParameters3D.create(from, to, mask)
	return get_world_3d().direct_space_state.intersect_ray(params)


func _route_touch(event: InputEvent) -> bool:
	# While a handle or GUI control owns the first finger, other fingers cannot
	# start a pinch, steal the control, or move the stage after the owner lifts.
	var first := _contacts.is_empty()
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled:
			_contacts[event.index] = true
			if first and touch_navigation._over_ui(event.position):
				_guard_finger = event.index
		else:
			_contacts.erase(event.index)
	if _gesture in DIRECT_EDITS and _pointer >= 0:
		_guard_finger = _pointer
	if _guard_finger != -2:
		var ignore: bool = event.index != _guard_finger
		if _contacts.is_empty():
			_guard_finger = -2
			touch_navigation.fingers.clear()
			touch_navigation.pinched = false
		return ignore
	var was_pinching := touch_navigation.pinched
	touch_navigation._input(event)
	if was_pinching or touch_navigation.pinched:
		if _pointer != -2:
			_end_drag(true)
		return true
	return false


func _input(event: InputEvent) -> void:
	if _reveal:
		if (event is InputEventScreenTouch or event is InputEventMouseButton or event is InputEventKey) and event.pressed:
			_finish_reveal()
		get_viewport().set_input_as_handled()
		return
	if rig.preview_swim and (event is InputEventScreenTouch or event is InputEventMouseButton) and event.pressed:
		if not swim_button.get_global_rect().has_point(event.position):
			swim_button.button_pressed = false
	if not is_node_ready():
		return
	var id := -1
	if event is InputEventMagnifyGesture:
		if _guard_finger == -2 and _gesture not in DIRECT_EDITS:
			touch_navigation._input(event)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		if _route_touch(event):
			get_viewport().set_input_as_handled()
			return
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
				_end_drag(true)
				return
			var twice: bool = event.double_tap if event is InputEventScreenTouch else event.double_click
			if _begin_drag(event.position, id, twice):
				get_viewport().set_input_as_handled()
		elif id == _pointer:
			if _gesture in ["body_tap", "clear_tap"] and not event.canceled and event.position.distance_to(_drag_origin) <= 8.0:
				_inspecting_placement = false
				_selection.clear()
				_sync_transform_controls()
				_box.hide()
				set_joint_handles_visible(_gesture == "body_tap")
			elif _gesture == "pending" and not event.canceled and event.position.distance_to(_drag_origin) <= 8.0:
				_last_tap_index = _editing
				_last_tap_ms = Time.get_ticks_msec()
				_last_tap_point = event.position
			elif not _gesture.is_empty() and not event.canceled and (_changed_by_drag or event.position.distance_to(_drag_origin) > 5) and not touch_navigation._over_ui(event.position):
				_update_box_drag(event.position)
			elif _gesture.is_empty() and not event.canceled and not touch_navigation._over_ui(event.position) and (_editing < 0 or event.position.distance_to(_drag_origin) > 5):
				var hit := _raycast_layer(event.position, 32768)
				if not hit.is_empty():
					place_surface(_armed_part_id, rig.to_local(hit.position))
			_end_drag(event.canceled)
			get_viewport().set_input_as_handled()
	elif id == _pointer:
		if not _gesture.is_empty():
			if _changed_by_drag or event.position.distance_to(_drag_origin) > 6.0:
				_under_box = -1
				if _gesture in ["pending", "body_tap", "clear_tap"]:
					_gesture = "orbit"
				if _gesture == "orbit":
					turntable.rotate_y(event.relative.x * 0.012)
					turntable.rotation.x = clampf(turntable.rotation.x + event.relative.y * 0.008, -1.24, 1.24)
				elif not touch_navigation._over_ui(event.position):
					_update_box_drag(event.position)
			get_viewport().set_input_as_handled()
			return
		_ghost.position = event.position + Vector2(12, -18)
		_ghost.visible = event.position.distance_to(_drag_origin) > 5
		get_viewport().set_input_as_handled()


func _begin_drag(point: Vector2, id: int, twice := false) -> bool:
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
		_update_box()
		var index := _pick_part(point)
		var radius := 23.0 if id >= 0 else 17.0
		if _spine.visible and not (twice and index >= 0):
			var thickness := point.distance_to(_spine.radius_handle) <= radius
			var joint := _spine.selected if thickness else _spine.joint_at(point, radius)
			if joint >= 0:
				_start_segment(point, id, joint, thickness)
				return true
		var in_box := _box.visible and _box.bounds.has_point(point)
		var on_turn := _box.visible and point.distance_to(_box.turn_handle()) <= radius
		_box_handle = _box.handle_at(point, radius) if _box.visible else Vector2.ZERO
		if (in_box or on_turn or _box_handle != Vector2.ZERO) and not twice:
			_editing = _selection[0]
			_pointer = id
			_drag_origin = point
			_gesture = "rotate" if on_turn else ("resize" if _box_handle != Vector2.ZERO else "move")
			_begin_box_edit(point)
			if _gesture == "move" and index >= 0 and not index in _selection:
				_under_box = index
				_held = 0.0
			return true
		if index < 0:
			var body_hit := not _raycast_layer(point, 32768).is_empty()
			if _tap_kind == "" or not body_hit:
				_pointer = id
				_drag_origin = point
				_gesture = "body_tap" if body_hit else "clear_tap"
				return true
			_armed_part_id = _tap_kind
			_pointer = id
			_drag_origin = point
			return true
		_editing = index
		_pointer = id
		_drag_origin = point
		_held = 0.0
		_gesture = "pending"
		if twice or (index == _last_tap_index and Time.get_ticks_msec() - _last_tap_ms <= 400 and point.distance_to(_last_tap_point) < 22.0):
			_activate_box()
		return true
	_pointer = id
	_drag_origin = point
	_ghost.text = CreatureDNA.PART_CATALOG[_armed_part_id].name
	return true


func _end_drag(canceled := false) -> void:
	if _gesture in ["bend", "thickness"] and _changed_by_drag:
		if canceled:
			working_dna.segment_offsets = _offset_backup
			working_dna.segment_radii = _radii_backup
		_shape_dirty = false
		_apply_and_refresh("Drag a spine dot to bend. Pull the gold arrow to change its thickness.")
	elif canceled and _changed_by_drag and not _edit_backup.is_empty():
		working_dna.parts = _edit_backup
		_selection.assign(_edit_selection_backup)
		_apply_and_refresh("Part edit canceled.")
	elif _gesture in ["resize", "rotate"] and _changed_by_drag:
		_apply_and_refresh("Drag an arrow to stretch or sweep the gold dial around the center dot.")
	_edit_backup = []
	_edit_selection_backup.clear()
	_centerline_partner.clear()
	_centerline_partner_index = -1
	_changed_by_drag = false
	_under_box = -1
	_gesture = ""
	_pointer = -2
	_editing = -1
	_ghost.hide()
	_armed_part_id = ""


func _select_part(index: int) -> void:
	set_joint_handles_visible(false)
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
	var was_centered := _editing >= 0 and _selection.size() == 1 and _is_centered(working_dna.parts[_editing])
	var centered := absf(cos(uv.y)) <= (CENTERLINE_EXIT if was_centered else CENTERLINE_ENTER)
	if centered:
		uv.y = PI * 0.5 if sin(uv.y) >= 0.0 else -PI * 0.5
	if _editing < 0:
		var group := _next_placement_id()
		_selection.clear()
		var count := 2 if symmetry_check.button_pressed and not centered else 1
		for i in range(count):
			_selection.append(working_dna.parts.size())
			working_dna.parts.append({"part_id": kind, "placement": group,
				"scale": _part_scale_slider.value, "color_hex": _part_tint})
	else:
		if centered and _selection.size() == 2:
			_collapse_centerline_pair()
		elif was_centered and not centered and symmetry_check.button_pressed:
			_expand_centerline_pair()
		if _selection.size() == 2 and not working_dna.parts[_editing].has("surface_t"):
			var group := _next_placement_id()
			for index in _selection:
				working_dna.parts[index].placement = group
	for i in range(_selection.size()):
		var part: Dictionary = working_dna.parts[_selection[i]]
		part.surface_t = uv.x
		part.surface_angle = uv.y if i == 0 else PI - uv.y
		part.side = 0 if centered else (1 if cos(part.surface_angle) >= 0.0 else -1)
	_tap_kind = ""
	var result := "Centered single" if centered else ("Linked pair" if _selection.size() == 2 else "Single part")
	var hint := "Drag away from the centerline to release it." if centered else "Grab an arrow to stretch or the gold dial to twist."
	_inspecting_placement = true
	_apply_and_refresh("%s · %s. %s" % [CreatureDNA.PART_CATALOG[kind].name, result, hint])


func _is_centered(part: Dictionary) -> bool:
	return part.has("surface_t") and absf(cos(float(part.get("surface_angle", 0.0)))) <= 0.00001


func _collapse_centerline_pair() -> void:
	var partner_index := _selection[1]
	_centerline_partner = working_dna.parts[partner_index].duplicate(true)
	_centerline_partner_index = partner_index
	working_dna.parts.remove_at(partner_index)
	if partner_index < _editing:
		_editing -= 1
	_selection.assign([_editing])


func _expand_centerline_pair() -> void:
	var primary: Dictionary = working_dna.parts[_editing]
	var partner := _centerline_partner.duplicate(true) if not _centerline_partner.is_empty() else primary.duplicate(true)
	if _centerline_partner.is_empty():
		var rotation: Array = primary.get("rot_deg", [0.0, 0.0, 0.0])
		partner.rot_deg = [rotation[0], -float(rotation[1]), -float(rotation[2])]
	var group: int = primary.get("placement", 0)
	if group <= 0:
		group = _next_placement_id()
		primary.placement = group
	partner.placement = group
	var index := _editing + 1 if _centerline_partner_index < 0 else _centerline_partner_index
	working_dna.parts.insert(index, partner)
	if index <= _editing:
		_editing += 1
	_selection.assign([_editing, index])


func _inspect_option(kind: String) -> void:
	if kind != "":
		set_joint_handles_visible(false)
	_inspecting_placement = false
	_tap_kind = kind
	if is_node_ready():
		_sync_plan()
	_refresh_part_card()
	if kind != "":
		status_label.text = "Drag the part or tap an open spot on the torso."


func _refresh_part_card() -> void:
	_sync_transform_controls()
	var kind := palette.selected_kind
	if kind.is_empty() or working_dna == null:
		return
	var part: Dictionary = CreatureDNA.PART_CATALOG[kind]
	var multiplier := _metabolic_multiplier()
	if working_dna.adaptation == "stamina":
		multiplier *= 0.85
	var count := 2 if symmetry_check.button_pressed else 1
	var lines := PackedStringArray([str(part.name), "", "Per part", "DNA cost   %d EP" % int(part.cost),
		"Sprint load   +%.2f ATP/s" % (float(part.sprint_atp) * multiplier), ""])
	var impacts := PackedStringArray()
	for stat in ["thrust", "grip", "armor", "bite", "social", "drag"]:
		if float(part[stat]) != 0.0:
			var title: String = {"thrust": "Swim thrust", "grip": "Land grip", "drag": "Water drag"}.get(stat, str(stat).capitalize())
			impacts.append(("%s %+.2f" if stat == "drag" else "%s %+.0f") % [title, float(part[stat])])
	lines.append("\n".join(impacts))
	if kind == "thermal_pit":
		lines.append("Amber arc points toward nearby heat. A pale ring points back to your home vent field.")
	if CreatureDNA.rig_kind(kind) == "tentacle":
		lines.append("Stretch Z changes length. Tips trail in the water.")
	elif CreatureDNA.rig_kind(kind) == "tail":
		lines.append("Place at the rear centerline for a single tail.")
	if part.has("diet"):
		lines.append("Food efficiency")
		lines.append("Spores   %.0f%%" % (part.diet.spores * 100.0))
		lines.append("Animal tissue   %.0f%%" % (part.diet.tissue * 100.0))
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


func _build_part_transform_controls(right: VBoxContainer) -> void:
	right.add_child(_transform_panel)
	right.move_child(_transform_panel, palette.details.get_index() + 1)
	_transform_heading.name = "PartShapeOptions"
	_transform_heading.text = "Stretch & rotate"
	_transform_heading.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_transform_heading.toggle_mode = true
	_transform_heading.custom_minimum_size.y = 40
	_transform_panel.add_child(_transform_heading)
	_transform_panel.add_child(_transform_rows)
	_transform_rows.hide()
	_transform_heading.toggled.connect(_transform_rows.set_visible)
	for i in range(6):
		var rotation_axis := i >= 3
		var row := HBoxContainer.new()
		_transform_rows.add_child(row)
		var caption := Label.new()
		caption.text = ("%s %s" % ["Rotate" if rotation_axis else "Stretch", ["X", "Y", "Z"][i % 3]])
		caption.custom_minimum_size.x = 78
		row.add_child(caption)
		var slider := HSlider.new()
		slider.min_value = -180.0 if rotation_axis else 0.35
		slider.max_value = 180.0 if rotation_axis else 2.5
		slider.step = 1.0 if rotation_axis else 0.05
		slider.accessibility_name = caption.text
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(slider)
		var readout := Label.new()
		readout.custom_minimum_size.x = 53
		readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(readout)
		_axis_sliders.append(slider)
		slider.value_changed.connect(_edit_part_axis.bind(i))
	_transform_rows.add_child(_knee_row)
	_transform_rows.move_child(_knee_row, 3)
	_knee_row.custom_minimum_size.y = 40
	var knee_label := Label.new()
	knee_label.text = "Knee bend"
	knee_label.custom_minimum_size.x = 78
	_knee_row.add_child(knee_label)
	_knee_slider.name = "KneeBend"
	_knee_slider.accessibility_name = "Knee bend"
	_knee_slider.tooltip_text = "Shift the knee forward or back. Center uses the original shape."
	_knee_slider.min_value = -1.0
	_knee_slider.max_value = 1.0
	_knee_slider.step = 0.05
	_knee_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_knee_row.add_child(_knee_slider)
	_knee_value.custom_minimum_size.x = 53
	_knee_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_knee_row.add_child(_knee_value)
	_knee_slider.value_changed.connect(_edit_knee_bend)
	_knee_row.hide()
	var reset := Button.new()
	reset.text = "Reset shape & rotation"
	reset.pressed.connect(_reset_part_transform)
	_transform_rows.add_child(reset)
	_transform_panel.hide()


func _sync_transform_controls() -> void:
	_sync_family()
	if _axis_sliders.is_empty():
		return
	var placed := _inspecting_placement and not _selection.is_empty() and _selection[0] < working_dna.parts.size()
	_transform_panel.visible = placed
	if not placed:
		return
	var part: Dictionary = working_dna.parts[_selection[0]]
	var is_limb: bool = CreatureDNA.rig_kind(part.part_id) == "limb"
	_transform_heading.text = "Shape limb & rotate" if is_limb else "Stretch & rotate"
	_knee_row.visible = is_limb
	var bend := CreatureDNA.limb_knee_bend(part)
	_knee_slider.set_value_no_signal(bend)
	_knee_value.text = "%.0f%%" % (bend * 100.0)
	var stretch := CreatureDNA.part_stretch(part)
	var angles: Array = part.get("rot_deg", [0.0, 0.0, 0.0])
	for i in range(6):
		var value := stretch[i % 3] if i < 3 else float(angles[i % 3])
		var slider := _axis_sliders[i]
		if i < 3:
			var caption := slider.get_parent().get_child(0) as Label
			caption.text = ["Width", "Reach", "Depth"][i] if is_limb else ["Stretch X", "Stretch Y", "Stretch Z"][i]
			if CreatureDNA.rig_kind(part.part_id) in ["tail", "tentacle"]:
				caption.text = ["Width", "Height", "Length"][i]
			slider.accessibility_name = caption.text
		slider.set_value_no_signal(value)
		(slider.get_parent().get_child(2) as Label).text = ("%.2f×" if i < 3 else "%.0f°") % value


func _edit_knee_bend(value: float) -> void:
	if not _inspecting_placement or _selection.is_empty():
		return
	_hold_framing = true
	for index in _selection:
		var part: Dictionary = working_dna.parts[index]
		if CreatureDNA.rig_kind(part.part_id) != "limb":
			continue
		if is_zero_approx(value):
			part.erase("knee_bend")
		else:
			part.knee_bend = value
	_apply_and_refresh("Shaped limb knee.")


func _edit_part_axis(value: float, control: int) -> void:
	_hold_framing = true
	if not _inspecting_placement or _selection.is_empty():
		return
	var axis := control % 3
	for index in _selection:
		var part: Dictionary = working_dna.parts[index]
		if control < 3:
			var stretch := CreatureDNA.part_stretch(part)
			stretch[axis] = value
			part.stretch = [stretch.x, stretch.y, stretch.z]
		else:
			var angles: Array = part.get("rot_deg", [0.0, 0.0, 0.0]).duplicate()
			# Reflection across the body's X midplane reverses yaw and roll.
			angles[axis] = -value if index != _selection[0] and axis != 0 else value
			part.rot_deg = angles
	_apply_and_refresh("Edited " + str(CreatureDNA.PART_CATALOG[working_dna.parts[_selection[0]].part_id].name))


func _reset_part_transform() -> void:
	for index in _selection:
		var part: Dictionary = working_dna.parts[index]
		part.erase("stretch")
		part.erase("knee_bend")
		part.rot_deg = [0.0, 0.0, 0.0]
	_apply_and_refresh("Reset part shape and rotation.")


func _frame_preview() -> void:
	var camera := $StudioCamera as Camera3D
	var rect := get_viewport().get_visible_rect()
	var left: float = $CanvasLayer/RootLayout/LeftPanel.get_global_rect().end.x
	var right: float = $CanvasLayer/RootLayout/RightPanel.get_global_rect().position.x
	var half_width := minf(rect.size.x * 0.5 - left, right - rect.size.x * 0.5)
	var fraction := clampf(1.8 * half_width / rect.size.x, 0.15, 0.92)
	var slopes := CreatureRig.Framing.slopes_for(camera, Vector2(fraction, 0.74))
	var basis := rig.global_basis.inverse() * camera.global_basis
	camera.global_position = rig.to_global(rig.framing.camera_position(basis, slopes, 5.0))


func _process(delta: float) -> void:
	if _reveal:
		_frame_preview()
		if _reveal.advance(delta):
			_finish_reveal()
		return
	if rig.preview_swim:
		rig.animate_motion(delta, Vector3(0, 0, 1.25), false)
	if _shape_dirty:
		_shape_dirty = false
		rig.apply_dna(working_dna)
		_spine.dirty = true
		_sync_segment_controls()
	var view_size := get_viewport().get_visible_rect().size
	var fov: float = $StudioCamera.fov
	var changed_view := fov != _frame_fov or view_size != _frame_size or not turntable.basis.is_equal_approx(_frame_rotation)
	if not _inspecting_placement and not _spine.visible:
		_hold_framing = false
	if _gesture not in DIRECT_EDITS and (changed_view or not _hold_framing):
		_frame_preview()
		_frame_fov = fov
		_frame_size = view_size
		_frame_rotation = turntable.basis
	if _gesture == "pending" or _under_box >= 0:
		_held += delta
		if _held >= 0.45:
			if _under_box >= 0:
				_editing = _under_box
				_under_box = -1
			_activate_box()
	_update_box()
	if _spine.visible:
		_spine.update_handles(rig, $StudioCamera, _selected_joint_idx)


func _part_mount(index: int) -> Node3D:
	var path := "PartAttach_%d_%s" % [index, working_dna.parts[index].part_id]
	var attach := rig.skeleton.get_node_or_null(path)
	return attach.get_child(0) if attach and attach.get_child_count() else null


func _pick_part(point: Vector2) -> int:
	var camera := $StudioCamera as Camera3D
	var start := camera.project_ray_origin(point)
	var end := start + camera.project_ray_normal(point) * 40.0
	var torso_hit := _raycast_layer(point, 32768)
	var nearest := start.distance_to(torso_hit.position) + 0.09 if not torso_hit.is_empty() else 40.0
	var index := -1
	for i in range(working_dna.parts.size()):
		var mount := _part_mount(i)
		if not mount:
			continue
		for mesh in mount.get_children():
			if not mesh is MeshInstance3D:
				continue
			var local_hit = mesh.get_aabb().grow(0.015).intersects_segment(mesh.to_local(start), mesh.to_local(end))
			if local_hit != null:
				var distance := start.distance_to(mesh.to_global(local_hit))
				if distance < nearest:
					nearest = distance
					index = i
	if index >= 0:
		return index
	var base := _raycast_layer(point, 131072)
	if not base.is_empty() and start.distance_to(base.position) <= nearest + 0.08:
		return int(base.collider.get_meta("part_index"))
	return -1


func _update_box() -> void:
	if _exporting_card or not _box.is_inside_tree():
		return
	_box.visible = _inspecting_placement and not _selection.is_empty()
	if not _box.visible:
		return
	var mount := _part_mount(_selection[0])
	if mount == null:
		_box.hide()
		return
	var camera := $StudioCamera as Camera3D
	var bounds := _box.projected_bounds(mount, camera)
	var partner := Rect2()
	if _selection.size() == 2:
		var other := _part_mount(_selection[1])
		if other:
			partner = _box.projected_bounds(other, camera)
	if bounds != _box.bounds or partner != _box.partner:
		_box.bounds = bounds
		_box.partner = partner
		_box.queue_redraw()


func _activate_box() -> void:
	_select_part(_editing)
	_last_tap_index = -1
	_gesture = "move"
	_update_box()
	_begin_box_edit(_drag_origin)
	status_label.text = "Drag an arrow to stretch. Sweep the gold dial around the center dot to twist."


func _begin_box_edit(point: Vector2) -> void:
	_hold_framing = true
	var camera := $StudioCamera as Camera3D
	var mount := _part_mount(_editing)
	_edit_backup = working_dna.parts.duplicate(true)
	_edit_selection_backup.assign(_selection)
	_armed_part_id = working_dna.parts[_editing].part_id
	_grab_offset = camera.unproject_position(mount.global_position) - point
	_box_axes = _box.screen_axes(mount, camera)
	_box_start_size = _box.bounds.size
	_box_start_stretch = CreatureDNA.part_stretch(working_dna.parts[_editing])
	if _gesture == "rotate":
		_turn_axis = (mount.get_parent_node_3d().global_basis.inverse() * camera.global_basis.z).normalized()
		_turn_basis = Basis.from_euler(mount.rotation)
		_turn_center = _box.bounds.get_center()
		_turn_start = (point - _turn_center).angle()


func _update_box_drag(point: Vector2) -> void:
	if _gesture in ["bend", "thickness"]:
		_drag_segment(point)
	elif _gesture == "move":
		var hit := _raycast_layer(point + _grab_offset, 32768)
		if not hit.is_empty():
			_changed_by_drag = true
			place_surface(_armed_part_id, rig.to_local(hit.position))
	elif _gesture == "rotate":
		_changed_by_drag = true
		var delta_angle := angle_difference(_turn_start, (point - _turn_center).angle())
		var angles := (Basis(_turn_axis, -delta_angle) * _turn_basis).get_euler() * (180.0 / PI)
		for index in _selection:
			var mirrored := 1.0 if index == _selection[0] else -1.0
			var rotation_value := Vector3(angles.x, angles.y * mirrored, angles.z * mirrored).snappedf(0.01)
			working_dna.parts[index].rot_deg = [rotation_value.x, rotation_value.y, rotation_value.z]
			_part_mount(index).rotation_degrees = rotation_value
		_sync_transform_controls()
	elif _gesture == "resize":
		_changed_by_drag = true
		var relative := (point - _drag_origin) * _box_handle * 2.0 / _box_start_size
		var stretch := _box_start_stretch
		stretch[_box_axes.x] = clampf(stretch[_box_axes.x] * (1.0 + relative.x), 0.35, 2.5)
		stretch[_box_axes.y] = clampf(stretch[_box_axes.y] * (1.0 + relative.y), 0.35, 2.5)
		for index in _selection:
			working_dna.parts[index].stretch = [stretch.x, stretch.y, stretch.z]
			_part_mount(index).scale = stretch * float(working_dna.parts[index].get("scale", 1.0))
		_sync_transform_controls()
