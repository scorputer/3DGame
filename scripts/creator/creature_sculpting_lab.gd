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


func _ready() -> void:
	rig.preview_mode = true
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
		btn.text = "+ %s (%d EP)" % [def["name"], int(def["cost"])]
		btn.pressed.connect(_on_add_part.bind(pid))
		parts_container.add_child(btn)

	_apply_and_refresh("Sculpting Lab ready. Drag stage to orbit 3D organism.")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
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
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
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
	dna_code_input.text = working_dna.to_base64_code()

	var st := working_dna.compute_derived_stats()
	var viability := "TERRESTRIAL VIABLE" if st["terrestrial_viable"] else "AQUATIC-DEPENDENT (Need Limbs + Scales/Chitin)"
	stats_label.text = (
		"[b]Genome Hash:[/b] %s\n" % working_dna.genome_hash.substr(0, 12)
		+ "[b]Total EP Cost:[/b] %d EP\n" % int(st["ep_cost"])
		+ "[b]Swim Thrust:[/b] %.1f (%.2fx water)\n" % [st["thrust"], st["water_speed_mult"]]
		+ "[b]1G Land Grip:[/b] %.1f (%.2fx land)\n" % [st["grip"], st["land_speed_mult"]]
		+ "[b]Armor:[/b] %.0f%%\n" % st["armor"]
		+ "[b]Desiccation Shield:[/b] %.0f%%\n" % (float(st["desiccation_resistance"]) * 100.0)
		+ "[b]Predatory Bite:[/b] %.0f | [b]Social:[/b] %.0f\n" % [st["bite"], st["social"]]
		+ "[b]Chief Scientist:[/b] %s" % viability
	)
	status_label.text = msg
