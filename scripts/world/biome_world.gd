extends Node3D
## Playable Devonian Shoreline & Hydrothermal Shallows Biome.
## Allows custom creatures to swim in shallow water and walk up onto the terrestrial mudflat.

@onready var player_rig: CreatureRig = $PlayerCreature
@onready var vitals_label: Label = $HUD/TopBar/VitalsLabel
@onready var toast_label: Label = $HUD/ToastLabel


func _ready() -> void:
	var dna: CreatureDNA = DNAStorage.active_player_dna if DNAStorage.active_player_dna else CreatureDNA.create_default()
	if player_rig:
		player_rig.preview_mode = false
		player_rig.water_level_y = 0.25
		player_rig.apply_dna(dna)
	GameEventBus.vitals_updated.connect(_on_vitals_updated)
	GameEventBus.world_toast.connect(_on_world_toast)
	_apply_terrain_materials()
	_spawn_devonian_wildlife()
	_build_virtual_joystick_overlay()
	_build_touch_action_bar()
	toast_label.text = "Drag to Move | Social Call attracts grazers & schoolers | Bio-Flash dazzles predators!"


func _apply_terrain_materials() -> void:
	var seafloor := get_node_or_null("Terrain/Seafloor/Mesh") as MeshInstance3D
	if seafloor:
		seafloor.material_override = PBRTextureFactory.make_pbr_standard_material(
			"devonian_benthic", Color("#173642"), Color("#2a5763"), 0.04, 0.60, 0.88, 4.0
		)
	var shore := get_node_or_null("Terrain/ShoreRamp/Mesh") as MeshInstance3D
	if shore:
		shore.material_override = PBRTextureFactory.make_pbr_standard_material(
			"devonian_mudflat", Color("#4e4232"), Color("#786549"), 0.03, 0.65, 0.92, 5.0
		)
	var land := get_node_or_null("Terrain/LandPlateau/Mesh") as MeshInstance3D
	if land:
		land.material_override = PBRTextureFactory.make_pbr_standard_material(
			"devonian_land", Color("#3f5434"), Color("#6b7f48"), 0.02, 0.70, 0.95, 5.0
		)


func _on_vitals_updated(_cname: String, hp: float, hyd: float, sta: float, ep: int) -> void:
	var env_txt := "AQUATIC (Swimming)" if (player_rig and player_rig.is_submerged) else "TERRESTRIAL (Walking)"
	vitals_label.text = "%s  |  HP: %.0f  |  Hydration: %.0f%%  |  ATP: %.0f  |  EP: %d" % [env_txt, hp, hyd, sta, ep]


func _on_world_toast(msg: String) -> void:
	toast_label.text = msg


func _on_back_to_lab_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/creator/creature_sculpting_lab.tscn")


func _build_virtual_joystick_overlay() -> void:
	var hud := get_node_or_null("HUD") as CanvasLayer
	if hud == null:
		return
	var overlay := VirtualJoystickOverlay.new()
	overlay.name = "VirtualJoystickOverlay"
	overlay.target_rig = player_rig
	hud.add_child(overlay)
	hud.move_child(overlay, 0)


func _build_touch_action_bar() -> void:
	var hud := get_node_or_null("HUD") as CanvasLayer
	if hud == null:
		return
	var bar := HBoxContainer.new()
	bar.name = "TouchActionBar"
	bar.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.offset_left = -410.0
	bar.offset_top = -104.0
	bar.offset_right = -16.0
	bar.offset_bottom = -44.0
	bar.add_theme_constant_override("separation", 10)

	var sprint_btn := Button.new()
	sprint_btn.text = "Hold: Sprint"
	sprint_btn.custom_minimum_size = Vector2(124, 54)
	sprint_btn.button_down.connect(_on_sprint_down)
	sprint_btn.button_up.connect(_on_sprint_up)
	bar.add_child(sprint_btn)

	var call_btn := Button.new()
	call_btn.text = "Social Call"
	call_btn.custom_minimum_size = Vector2(124, 54)
	call_btn.pressed.connect(_on_social_call_pressed)
	bar.add_child(call_btn)

	var flash_btn := Button.new()
	flash_btn.text = "Bio-Flash"
	flash_btn.custom_minimum_size = Vector2(124, 54)
	flash_btn.pressed.connect(_on_bio_flash_pressed)
	bar.add_child(flash_btn)

	hud.add_child(bar)


func _on_sprint_down() -> void:
	if player_rig:
		player_rig.set_touch_sprint(true)


func _on_sprint_up() -> void:
	if player_rig:
		player_rig.set_touch_sprint(false)


func _on_social_call_pressed() -> void:
	if player_rig:
		player_rig.trigger_social_call()


func _on_bio_flash_pressed() -> void:
	if player_rig:
		player_rig.trigger_bio_flash()

func _spawn_devonian_wildlife() -> void:
	var spawner := WildlifeSpawner.new()
	spawner.name = "WildlifeSpawner"
	add_child(spawner)
	spawner.spawn_devonian_ecosystem()
