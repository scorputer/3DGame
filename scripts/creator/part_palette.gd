extends VBoxContainer
## Category and option tiles share six one-shot portraits of the actual part meshes.
signal part_chosen(kind: String)

const CATEGORIES := {
	"Movement": ["fin", "limb", "paddle_fin"],
	"Senses": ["eye", "siphon"],
	"Defense": ["plate", "mandible"],
}
const LABELS := {"fin": "Hydro-fin", "paddle_fin": "Paddle fin", "limb": "Limb", "eye": "Eye", "siphon": "Siphon",
	"plate": "Ridge plate", "mandible": "Jaw set"}

var category := ""
var selected_kind := ""
var portraits := {}
var buttons := {}
var grid := GridContainer.new()
var heading := Button.new()
var details := Label.new()
var _skin_meshes: Array[MeshInstance3D] = []
var _portrait_views: Array[SubViewport] = []
var _appearance: Array = []
var discovery_dna: CreatureDNA


func setup(rig: CreatureRig) -> void:
	for kind in CreatureDNA.PART_CATALOG:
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
	show_categories()


func _portrait(rig: CreatureRig, kind: String) -> Texture2D:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(144, 144)
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	viewport.msaa_3d = Viewport.MSAA_2X
	add_child(viewport)
	_portrait_views.append(viewport)
	var skin := rig.torso_mesh.get_active_material(0)
	var holder := rig._build_sculpted_part({"part_id": kind, "side": 1}, skin)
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
	camera.size = bounds.size.length() * 0.92
	# The fin is a thin membrane. Look down onto its swept surface.
	var direction := Vector3(0.45, 1.9, 0.4) if kind in ["fin", "paddle_fin"] else Vector3(1.1, 0.8, 1.5)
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
	var skin := rig.torso_mesh.get_active_material(0)
	for mesh in _skin_meshes:
		mesh.material_override = skin
	for viewport in _portrait_views:
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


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
	for title: String in CATEGORIES:
		var tile := _tile(title, title, CATEGORIES[title].slice(0, 2))
		tile.pressed.connect(open_category.bind(title))
	part_chosen.emit("")


func open_category(title: String) -> void:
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
	button.custom_minimum_size = Vector2(116, 116)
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
			picture.size = Vector2(70, 64)
		button.add_child(picture)
	var label := Label.new()
	label.text = caption
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position = Vector2(0, 88)
	label.size = Vector2(116, 23)
	label.add_theme_font_size_override("font_size", 15)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(label)
	return button
