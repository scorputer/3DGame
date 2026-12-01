extends Control
## An amber fan points up the local heat gradient. A hollow cyan bead points to
## the home vent field. A distant adult can acquire the organ after leaving home.
const RANGE := 28.0
const RECOGNITION_RADIUS := 9.0
const WARM := Color("#ffbd68")
const FAMILIAR := Color("#b3efef")
var heat_direction := Vector2.ZERO
var home_direction := Vector2.ZERO
var warmth := 0.0
var has_home := false
var at_home := false
var caption := Label.new()


func _ready() -> void:
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	offset_left = -122
	offset_right = -14
	offset_top = -162
	offset_bottom = -51
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", 13)
	caption.add_theme_constant_override("outline_size", 4)
	caption.position = Vector2(0, 80)
	caption.size.x = 108
	add_child(caption)


func _bearing(direction: Vector3, camera: Camera3D) -> Vector2:
	var right := camera.global_basis.x.slide(Vector3.UP).normalized()
	var forward := Vector3.UP.cross(right)
	return Vector2(direction.dot(right), -direction.dot(forward)).normalized()


func sense(player: CreatureRig, vents: Array[Node]) -> void:
	visible = player.senses_heat
	if not visible:
		return
	var nearest: HydrothermalGeyser
	var natal: HydrothermalGeyser
	var distance := RANGE
	for node in vents:
		var vent := node as HydrothermalGeyser
		if not vent or vent.is_queued_for_deletion():
			continue
		if vent.vent_id == "shelf_1" and player.ocean_life:
			natal = vent
		var d := player.global_position.distance_to(vent.global_position)
		if d < distance:
			distance = d
			nearest = vent
	warmth = 1.0 - distance / RANGE
	heat_direction = _bearing(nearest.global_position - player.global_position, player.camera) if nearest else Vector2.ZERO
	var lineage := player.active_dna.lineage_id
	if lineage.is_empty():
		lineage = "resident"
	var home := natal if natal else (nearest if distance <= RECOGNITION_RADIUS else null)
	if home and not player.remembered_vents.has(lineage):
		var p := home.global_position
		player.remembered_vents[lineage] = [p.x, p.y, p.z]
	var saved: Array = player.remembered_vents.get(lineage, [])
	has_home = saved.size() == 3
	at_home = false
	if has_home:
		var offset := Vector3(saved[0], saved[1], saved[2]) - player.global_position
		home_direction = _bearing(offset, player.camera)
		at_home = Vector2(offset.x, offset.z).length() < 2.8
	caption.text = "Familiar vent" if has_home else ("Warm water" if nearest else "Cool water")
	accessibility_name = "Thermal pit: " + caption.text
	queue_redraw()


func _draw() -> void:
	var center := Vector2(54, 43)
	draw_circle(center, 37, Color("#0f2633db"), true, -1, true)
	draw_arc(center, 31, 0, TAU, 60, Color("#96abaf"), 1, true)
	draw_circle(center, 2.5, Color("#e6eee6"), true, -1, true)
	if warmth > 0.0:
		var angle := heat_direction.angle()
		var width := 0.16 + 0.42 * warmth
		draw_arc(center, 24, angle - width, angle + width, 18, WARM, 2 + 4 * warmth, true)
	if has_home:
		var bead := center if at_home else center + home_direction * 31
		draw_circle(bead, 4.5, FAMILIAR, false, 2.5, true)
