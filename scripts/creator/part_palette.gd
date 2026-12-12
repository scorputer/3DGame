extends VBoxContainer
## One-shot portraits use the same meshes and skin shader as the creature.
signal part_chosen(kind: String)
signal skin_chosen(kind: String)
signal pigment_chosen(channel: String, color: Color)

const CATEGORIES := {
	"Movement": ["fin", "limb", "paddle_fin", "veil_fin", "web_leg", "stilt_leg"],
	"Senses": ["eye", "siphon", "thermal_pit", "stalk_eye", "feelers", "lure"],
	"Mouths": ["filter_mouth", "mandible", "beak", "sucker", "grazer", "proboscis"],
	"Shells": ["spiral_shell", "shell", "turtle", "conch", "bivalve", "limpet"],
	"Defense": ["plate", "boss", "quills", "scute", "horns", "ruff"],
	"Tails": ["fork_tail", "fan_tail", "whip_tail", "leaf_tail", "club_tail", "streamers"],
	"Tentacles": ["octo_arm", "jelly_trail", "coil_arm", "ribbon_arm", "club_arm", "plume_arm"],
}
const LABELS := {
	"spiral_shell": "Spiral", "turtle": "Mosaic", "conch": "Conch", "bivalve": "Scallop", "limpet": "Limpet", "boss": "Buckler",
	"fin": "Hydro-fin", "limb": "Limb", "paddle_fin": "Paddle fin", "veil_fin": "Veil fin", "web_leg": "Webbed leg", "stilt_leg": "Stilt leg",
	"eye": "Eye", "siphon": "Siphon", "thermal_pit": "Thermal pit", "stalk_eye": "Stalk eye", "feelers": "Feelers", "lure": "Glow lure",
	"filter_mouth": "Filter mouth", "mandible": "Jaw set", "beak": "Beak", "sucker": "Suction disc", "grazer": "Grazer", "proboscis": "Proboscis",
	"plate": "Ridge plate", "shell": "Shell", "quills": "Quills", "scute": "Scutes", "horns": "Twin horns", "ruff": "Frill",
	"fork_tail": "Fork tail", "fan_tail": "Fan tail", "whip_tail": "Whip tail", "leaf_tail": "Leaf tail", "club_tail": "Club tail", "streamers": "Streamers",
	"octo_arm": "Octopus arm", "jelly_trail": "Jelly trails", "coil_arm": "Coiled arm", "ribbon_arm": "Ribbon arm", "club_arm": "Club arm", "plume_arm": "Plume arm",
}

var category := ""
var selected_kind := ""
var portraits := {}
var buttons := {}
var grid := GridContainer.new()
var heading := Button.new()
var details := Label.new()
var _skin_meshes: Array[MeshInstance3D] = []
var _portrait_views: Array[SubViewport] = []
var _skin_samples := {}
var _appearance: Array = []
var discovery_dna: CreatureDNA
const SKIN_NAMES := {"mucous": "Membrane", "scales": "Scales", "chitin": "Chitin", "biolum": "Luminous", "feathers": "Feathers"}
const CHANNELS := {"Body": "base_color_hex", "Markings": "highlight_color_hex", "Glow": "biolum_color_hex"}
const SWATCHES := ["#146b66", "#4587be", "#894b89", "#b86a45", "#d9ba77", "#e3eadc"]
var colors := VBoxContainer.new()
var _samples := VBoxContainer.new()
var pigment := "Body"
var channel_buttons := {}
var custom_color := ColorPickerButton.new()


func setup(rig: CreatureRig) -> void:
	for kind in CreatureDNA.PART_CATALOG:
		portraits[kind] = _portrait(rig, kind)
	for kind in CreatureDNA.SKIN_CATALOG:
		portraits[kind] = _portrait(rig, kind)
	heading.alignment = HORIZONTAL_ALIGNMENT_LEFT
	heading.flat = true
	heading.add_theme_color_override("font_disabled_color", Color("#c5e3df"))
	heading.pressed.connect(show_categories)
	add_child(heading)
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	add_child(grid)
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.add_theme_font_size_override("font_size", 14)
	add_child(details)
	_build_colors()
	show_categories()


func _portrait(rig: CreatureRig, kind: String) -> Texture2D:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(144, 144)
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	viewport.msaa_3d = Viewport.MSAA_2X
	add_child(viewport)
	var skin := rig.torso_mesh.get_active_material(0)
	var holder: Node3D
	if SKIN_NAMES.has(kind):
		holder = Node3D.new()
		var sample := MeshInstance3D.new()
		sample.mesh = SphereMesh.new()
		var specimen := CreatureDNA.new()
		specimen.apply_skin_defaults(kind)
		sample.material_override = CreatureRig.skin_material(specimen)
		_skin_samples[kind] = {"mesh": sample, "default": sample.material_override, "view": viewport}
		holder.add_child(sample)
	else:
		_portrait_views.append(viewport)
		holder = rig._build_sculpted_part({"part_id": kind, "side": 1}, skin)
	viewport.add_child(holder)
	var bounds: AABB
	for child: MeshInstance3D in holder.get_children():
		if child.material_override == skin:
			_skin_meshes.append(child)
		var child_box: AABB = child.transform * child.get_aabb()
		bounds = child_box if not bounds.has_volume() else bounds.merge(child_box)
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = bounds.size.length() * 1.04
	# The fin is a thin membrane. Look down onto its swept surface.
	var direction := Vector3(0.45, 1.9, 0.4) if CreatureDNA.rig_kind(kind) == "fin" else Vector3(1.1, 0.8, 1.5)
	if CreatureDNA.rig_kind(kind) in ["tail", "tentacle"]:
		direction = Vector3(0.44, 2.6, 0.6)
	if kind == "spiral_shell":
		direction = Vector3(1.8, -0.27, 0.18)
		camera.size *= 0.86
	camera.position = bounds.get_center() + direction
	camera.look_at(bounds.get_center())
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 1.2
	camera.environment = env
	var light := DirectionalLight3D.new()
	viewport.add_child(light)
	light.rotation_degrees = Vector3(-44, -35, 0)
	light.light_energy = 1.6
	return viewport.get_texture()


func refresh_skin(rig: CreatureRig, dna: CreatureDNA) -> void:
	var appearance := [dna.skin_archetype, dna.base_color_hex, dna.highlight_color_hex, dna.biolum_color_hex]
	if appearance == _appearance:
		return
	_appearance = appearance
	if category == "Skin":
		_refresh_skin_card()
	var skin := rig.torso_mesh.get_active_material(0)
	for mesh in _skin_meshes:
		mesh.material_override = skin
	for viewport in _portrait_views:
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	for kind in _skin_samples:
		var entry: Dictionary = _skin_samples[kind]
		var material: Material = skin if kind == dna.skin_archetype else entry["default"]
		if entry.mesh.material_override != material:
			entry.mesh.material_override = material
			entry.view.render_target_update_mode = SubViewport.UPDATE_ONCE


func _reset_grid() -> void:
	buttons.clear()
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()


func show_categories() -> void:
	category = ""
	selected_kind = ""
	_reset_grid()
	heading.text = "Part categories"
	heading.disabled = true
	details.hide()
	colors.hide()
	for title: String in CATEGORIES:
		var tile := _tile(title, title, CATEGORIES[title].slice(0, 2))
		tile.pressed.connect(open_category.bind(title))
	var skin_tile := _tile("Skin", "Skin", [discovery_dna.skin_archetype if discovery_dna else "scales", "chitin"])
	skin_tile.pressed.connect(show_skins)
	part_chosen.emit("")


func open_category(title: String) -> void:
	colors.hide()
	category = title
	_reset_grid()
	heading.text = "‹  Categories   /   " + title
	heading.disabled = false
	for kind: String in CATEGORIES[title]:
		if not WorldSaveManager.part_available(kind, discovery_dna):
			continue
		var tile := _tile(kind, LABELS[kind], [kind])
		tile.tooltip_text = CreatureDNA.PART_CATALOG[kind].name
		tile.set_meta("part_id", kind)
		tile.toggle_mode = true
		tile.pressed.connect(choose.bind(kind))
	choose(CATEGORIES[title][0])


func choose(kind: String) -> void:
	selected_kind = kind
	for key in buttons:
		buttons[key].set_pressed_no_signal(key == kind)
	part_chosen.emit(kind)


func _tile(key: String, caption: String, kinds: Array) -> Button:
	var button := Button.new()
	var compact := category == ""
	var height := 96 if compact else 116
	button.custom_minimum_size = Vector2(116, height)
	button.accessibility_name = caption
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#163035") if state == "normal" else Color("#245154")
		style.border_color = Color("#65d9c0") if state != "normal" else Color("#436167")
		style.set_border_width_all(2 if state == "pressed" or state == "focus" else 1)
		style.set_corner_radius_all(8)
		if state == "focus":
			style.draw_center = false
		button.add_theme_stylebox_override(state, style)
	grid.add_child(button)
	buttons[key] = button
	for i in range(kinds.size()):
		var picture := TextureRect.new()
		picture.texture = portraits[kinds[i]]
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if kinds.size() == 1:
			picture.position = Vector2(4, 3)
			picture.size = Vector2(108, 85)
		else:
			picture.position = Vector2(1 + 43 * i, 2 + 17 * i)
			picture.size = Vector2(70, 53)
		button.add_child(picture)
	var label := Label.new()
	label.text = caption
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position = Vector2(0, height - 28)
	label.size = Vector2(116, 23)
	label.add_theme_font_size_override("font_size", 15)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(label)
	return button


func show_skins() -> void:
	category = "Skin"
	selected_kind = ""
	part_chosen.emit("")
	_reset_grid()
	heading.text = "‹  Categories   /   Skin"
	heading.disabled = false
	for kind: String in SKIN_NAMES:
		var tile := _tile(kind, SKIN_NAMES[kind], [kind])
		tile.toggle_mode = true
		tile.tooltip_text = CreatureDNA.SKIN_CATALOG[kind].name
		tile.pressed.connect(_select_skin.bind(kind))
	for old in _samples.get_children():
		_samples.remove_child(old)
		old.queue_free()
	var pigments := WorldSaveManager.shared_pigments(discovery_dna)
	if not pigments.is_empty():
		var title := Label.new()
		title.text = "Exchanged pigments"
		_samples.add_child(title)
		var grid_colors := GridContainer.new()
		grid_colors.columns = 5
		_samples.add_child(grid_colors)
		for color: String in pigments:
			_add_swatch(grid_colors, color)
	colors.show()
	_refresh_skin_card()


func _select_skin(kind: String) -> void:
	skin_chosen.emit(kind)
	_refresh_skin_card()


func _build_colors() -> void:
	add_child(colors)
	var tabs := HBoxContainer.new()
	colors.add_child(tabs)
	for label: String in CHANNELS:
		var button := Button.new()
		button.text = label
		button.toggle_mode = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(button)
		channel_buttons[label] = button
		button.pressed.connect(_select_channel.bind(label))
	var row := HBoxContainer.new()
	colors.add_child(row)
	for hex: String in SWATCHES:
		_add_swatch(row, hex)
	colors.add_child(_samples)
	custom_color.text = "Custom color"
	custom_color.edit_alpha = false
	colors.add_child(custom_color)
	custom_color.color_changed.connect(_set_pigment)


func _add_swatch(row: Container, hex: String) -> void:
	var swatch := Button.new()
	swatch.custom_minimum_size = Vector2(33, 34)
	swatch.tooltip_text = hex
	swatch.accessibility_name = "Pigment " + hex
	for state in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(hex)
		style.set_corner_radius_all(5)
		style.border_color = Color.WHITE if state != "normal" else Color("#829795")
		style.set_border_width_all(2 if state != "normal" else 1)
		swatch.add_theme_stylebox_override(state, style)
	row.add_child(swatch)
	swatch.pressed.connect(_set_pigment.bind(Color(hex)))


func _select_channel(label: String) -> void:
	pigment = label
	_refresh_skin_card()


func _set_pigment(value: Color) -> void:
	pigment_chosen.emit(CHANNELS[pigment], value)


func _refresh_skin_card() -> void:
	if discovery_dna == null:
		return
	var kind := discovery_dna.skin_archetype
	for key in buttons:
		buttons[key].set_pressed_no_signal(key == kind)
	for label in channel_buttons:
		channel_buttons[label].set_pressed_no_signal(label == pigment)
	custom_color.color = Color(discovery_dna.get(CHANNELS[pigment]))
	var skin: Dictionary = CreatureDNA.SKIN_CATALOG[kind]
	details.text = "%s\n\nDNA cost   %d EP\nArmor   +%.0f\nDrying resistance   %.0f%%" % [skin.name, skin.cost, skin.armor, skin.desiccation_res * 100]
	details.show()
