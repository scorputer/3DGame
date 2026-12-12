extends VBoxContainer
## Free Play only. Keep each draft while switching so experimenting can be undone.
const Examples := preload("res://resources/creature/creature_examples.gd")
const RIG := preload("res://scenes/creature/creature_rig.tscn")
signal loaded(dna: CreatureDNA)

var current := ""
var drafts := {}
var restore := Button.new()
var buttons := {}


func setup() -> void:
	var title := Label.new()
	title.text = "Try a body plan"
	title.add_theme_font_size_override("font_size", 18)
	add_child(title)
	var grid := GridContainer.new()
	grid.columns = 2
	add_child(grid)
	for species in Examples.NAMES:
		var dna := Examples.make(species)
		drafts[species] = dna
		var tile := Button.new()
		tile.accessibility_name = species
		tile.custom_minimum_size = Vector2(134, 118)
		tile.toggle_mode = true
		for state in ["normal", "hover", "pressed"]:
			var style := StyleBoxFlat.new()
			style.bg_color = Color("#163035") if state == "normal" else Color("#245154")
			style.border_color = Color("#436167") if state == "normal" else Color("#65d9c0")
			style.set_border_width_all(1 if state == "normal" else 2)
			style.set_corner_radius_all(9)
			tile.add_theme_stylebox_override(state, style)
		grid.add_child(tile)
		var picture := TextureRect.new()
		picture.texture = portrait(self, dna)
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.position = Vector2(4, 1)
		picture.size = Vector2(126, 92)
		tile.add_child(picture)
		var caption := Label.new()
		caption.text = species
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.position = Vector2(0, 89)
		caption.size = Vector2(134, 26)
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(caption)
		tile.pressed.connect(choose.bind(species))
		buttons[species] = tile
	restore.text = "Return to my creature"
	restore.custom_minimum_size.y = 40
	restore.pressed.connect(choose.bind(""))
	restore.hide()
	add_child(restore)


func choose(species: String) -> void:
	if WorldSaveManager.in_discovery() or not drafts.has(species):
		return
	current = species
	for key in buttons:
		buttons[key].set_pressed_no_signal(key == species)
	restore.visible = species != ""
	loaded.emit(drafts[species])


static func portrait(container: Node, dna: CreatureDNA) -> Texture2D:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(252, 184)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	container.add_child(viewport)
	var rig := RIG.instantiate() as CreatureRig
	rig.preview_mode = true
	rig.active_dna = dna
	viewport.add_child(rig)
	var cam := Camera3D.new()
	viewport.add_child(cam)
	var angle := Vector3(1.6, 1.25, 0.95)
	if dna.body_plan == "star":
		angle = Vector3(0.35, 3, 0.45)
	elif dna.body_plan == "bell":
		angle = Vector3(1.0, 0.24, 2.0)
	cam.basis = Basis.looking_at(-angle.normalized())
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var pts := Transform3D(cam.basis.inverse(), Vector3.ZERO) * rig.framing.samples
	var bounds := AABB(pts[0], Vector3.ZERO)
	for pt in pts:
		bounds = bounds.expand(pt)
	cam.position = cam.basis * (bounds.get_center() + Vector3.BACK * 5.0)
	cam.size = 1.10 * maxf(bounds.size.x * 184 / 252, bounds.size.y)
	cam.make_current()
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 1.25
	cam.environment = env
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-55,-39,0)
	light.light_energy = 1.75
	viewport.add_child(light)
	return viewport.get_texture()
