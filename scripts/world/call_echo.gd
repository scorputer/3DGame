extends Control
## Follow the animal that actually answered, including when it is behind the camera.
## Concentric ripples fade in place; at the edge, a chevron gives the bearing.
var respondent: AICreatureAgent
var camera: Camera3D
var time_left := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()


func listen(animal: AICreatureAgent, view: Camera3D) -> void:
	respondent = animal
	camera = view
	time_left = animal.social_bond_timer if animal else 0.0
	visible = animal != null


func _process(delta: float) -> void:
	if not visible:
		return
	time_left -= delta
	if time_left <= 0.0 or not is_instance_valid(respondent) or respondent.is_queued_for_deletion() or not is_instance_valid(camera):
		hide()
		return
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(respondent) or not is_instance_valid(camera):
		return
	var view := get_viewport().get_camera_3d()
	if view == null:
		return
	var center := size * 0.5
	var point := respondent.global_position + Vector3.UP * respondent.ocean_size * 1.18
	var safe := Rect2(Vector2(32, 140), size - Vector2(64, 206))
	if not safe.has_area():
		return
	var behind := view.is_position_behind(point)
	var pixel := center if behind else view.unproject_position(point)
	var at_edge := behind or not safe.has_point(pixel)
	var direction := (pixel - center).normalized()
	if behind:
		# Looking straight back should give a downward cue regardless of depth.
		var local := view.to_local(point)
		direction = Vector2(local.x, maxf(0.1, local.z)).normalized()
	if at_edge:
		var edge := safe.size * 0.5
		var reach := minf(edge.x / maxf(0.001, absf(direction.x)), edge.y / maxf(0.001, absf(direction.y)))
		pixel = safe.get_center() + direction * reach
	var pulse := fposmod(-time_left, 1.3) / 1.3
	var tint := Color("#b9ffe4")
	var ring := 8.0 + pulse * 11.0
	draw_arc(pixel, ring, 0, TAU, 32, Color("#193c46"), 3.5, true)
	tint.a = 1.0 - 0.55 * pulse
	draw_arc(pixel, ring, 0, TAU, 32, tint, 1.8, true)
	if at_edge:
		var tip := pixel + direction * 17.0
		var normal := direction.orthogonal() * 5.0
		draw_polyline(PackedVector2Array([tip - direction * 8 + normal, tip, tip - direction * 8 - normal]), tint, 3.0, true)
