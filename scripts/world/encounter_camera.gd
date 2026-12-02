extends Camera3D
## A short two-creature shot. The navigation camera keeps its own pose and zoom.
var swimmer: CreatureRig
var subject: AICreatureAgent
var _elapsed := 0.0
var _start := Transform3D.IDENTITY
var _subject_point := Vector3.ZERO
var _subject_size := 0.2
var _view_side := Vector3.BACK
const DURATION := 3.2


func _ready() -> void:
	near = 0.015
	set_process(false)


func show_meeting(player: CreatureRig, animal: AICreatureAgent) -> void:
	swimmer = player
	subject = animal
	_subject_size = animal.ocean_size
	_subject_point = animal.global_position + Vector3.UP * _subject_size * 0.72
	_start = global_transform if current else player.camera.global_transform
	var apart := (_subject_point - player.global_position).slide(Vector3.UP)
	_view_side = apart.cross(Vector3.UP).normalized()
	if _view_side.length_squared() < 0.1:
		_view_side = player.camera.global_basis.z.slide(Vector3.UP).normalized()
	if _view_side.dot(player.camera.global_basis.z) < 0.0:
		_view_side = -_view_side
	_elapsed = 0.0
	global_transform = _start
	fov = player.camera.fov
	make_current()
	set_process(true)


func finish(_zoom := 0.0) -> void:
	if is_instance_valid(swimmer) and current:
		swimmer.camera.make_current()
	subject = null
	swimmer = null
	set_process(false)


func _process(delta: float) -> void:
	if not is_instance_valid(swimmer) or not current:
		finish()
		return
	_elapsed += delta
	if _elapsed >= DURATION:
		finish()
		return
	if is_instance_valid(subject) and not subject.is_queued_for_deletion():
		_subject_point = subject.global_position + Vector3.UP * _subject_size * 0.72
	var body := swimmer.global_position + Vector3.UP * swimmer.body_size * 0.72
	var target := body.lerp(_subject_point, 0.5)
	var span := body.distance_to(_subject_point) + 2.8 * maxf(swimmer.body_size, _subject_size)
	var size := get_viewport().get_visible_rect().size
	var distance := maxf(0.5, span * 1.1 / minf(1.0, size.x / maxf(1.0, size.y)))
	var eye := target + (_view_side + Vector3.UP * 0.55).normalized() * distance
	var shot := Transform3D(Basis.IDENTITY, eye).looking_at(target)
	var entering := smoothstep(0.0, 0.48, _elapsed)
	var leaving := smoothstep(DURATION - 0.62, DURATION, _elapsed)
	global_transform = _start.interpolate_with(shot, entering).interpolate_with(swimmer.camera.global_transform, leaving)
	fov = lerpf(swimmer.camera.fov, 42.0, entering * (1.0 - leaving))
