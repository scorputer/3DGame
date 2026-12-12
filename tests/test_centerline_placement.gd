extends SceneTree

const LAB := "res://scenes/creator/creature_sculpting_lab.tscn"
const MASK := 32768
var lab
var camera: Camera3D
var _checks := 0
var _failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	lab = (load(LAB) as PackedScene).instantiate()
	root.add_child(lab)
	await _settle()
	camera = lab.get_node("StudioCamera")
	lab.symmetry_check.button_pressed = true
	lab._inspect_option("eye")
	var centered_hit := _find_surface(true)
	var off_center_hit := _find_surface(false)
	_expect(centered_hit != Vector2.INF and off_center_hit != Vector2.INF, "visible center and flank targets exist")
	if centered_hit == Vector2.INF or off_center_hit == Vector2.INF:
		await _finish()
		return
	var initial: int = lab.working_dna.parts.size()
	_touch(centered_hit, true)
	_touch(centered_hit, false)
	await _settle()
	_expect(lab.working_dna.parts.size() == initial + 1, "near-center touch creates one eye with symmetry enabled")
	if lab.working_dna.parts.size() != initial + 1:
		await _finish()
		return
	var group: int = lab.working_dna.parts[initial].placement
	_expect(_exact_center(lab.working_dna.parts[initial]), "eye sits on the exact centerline")
	var decoded := CreatureDNA.from_base64_code(lab.working_dna.to_base64_code())
	_expect(decoded != null and decoded.parts.size() == initial + 1 and _exact_center(decoded.parts[initial]),
			"portable DNA retains the single centered eye")

	var single_hash: String = lab.working_dna.recompute_hash()
	await _move_to(_find_surface(false), true)
	_expect(lab.working_dna.recompute_hash() == single_hash and _group_count(group) == 1,
			"canceled outward drag preserves single and restores prior DNA")
	await _move_to(_find_surface(false))
	_expect(_group_count(group) == 2, "moving away from center restores a linked mirror pair")
	var pair_hash: String = lab.working_dna.recompute_hash()
	await _move_to(_find_surface(true), true)
	_expect(lab.working_dna.recompute_hash() == pair_hash and _group_count(group) == 2,
			"canceled center drag restores prior DNA and pair")
	await _move_to(_find_surface(true))
	_expect(_group_count(group) == 1 and _exact_center(lab.working_dna.parts[lab._selection[0]]),
			"moving back to center collapses the linked pair")
	lab.symmetry_check.button_pressed = false
	await _move_to(_find_surface(false))
	_expect(_group_count(group) == 1 and not _exact_center(lab.working_dna.parts[lab._selection[0]]),
			"with symmetry off, moving the centered single out creates no partner")
	await _finish()

func _find_surface(centered: bool) -> Vector2:
	var angles := [PI * 0.5 + 0.075, PI * 0.5 - 0.075, -PI * 0.5 + 0.075, -PI * 0.5 - 0.075] if centered \
			else [0.15, 0.45, 0.85, PI - 0.15, PI - 0.45, PI - 0.85, -0.45, -PI + 0.45]
	for station in ([0.42, 0.30, 0.55, 0.65, 0.23, 0.75] if centered else [0.71, 0.63, 0.54, 0.35, 0.29, 0.81]):
		for angle in angles:
			var p := camera.unproject_position(lab.rig.to_global(lab.rig.surface_point(station, angle)))
			if not root.get_visible_rect().has_point(p) or lab.touch_navigation._over_ui(p) or lab._pick_part(p) >= 0:
				continue
			var hit: Dictionary = lab._raycast_layer(p, MASK)
			if hit.is_empty():
				continue
			var uv: Vector2 = lab.rig.surface_coordinates(lab.rig.to_local(hit.position))
			var distance := absf(cos(uv.y))
			if (centered and distance > 0.018 and distance < 0.105) or (not centered and distance >= 0.35):
				return p
	return Vector2.INF

func _move_to(surface_position: Vector2, canceled := false) -> void:
	if surface_position == Vector2.INF:
		_expect(false, "visible drag target exists")
		return
	lab._update_box()
	var start: Vector2 = lab._box.bounds.get_center()
	_touch(start, true)
	var target := surface_position - (lab._grab_offset as Vector2)
	var event := InputEventScreenDrag.new()
	event.index = 3
	event.position = target
	event.relative = target - start
	root.push_input(event, true)
	await _settle()
	_touch(target, false, canceled)
	await _settle()

func _touch(point: Vector2, pressed: bool, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 3
	event.position = point
	event.pressed = pressed
	event.canceled = canceled
	root.push_input(event, true)

func _exact_center(part: Dictionary) -> bool:
	return int(part.get("side", 1)) == 0 and absf(cos(float(part.get("surface_angle", 0.0)))) < 0.00001

func _group_count(group: int) -> int:
	var count := 0
	for part in lab.working_dna.parts:
		if int(part.get("placement", 0)) == group:
			count += 1
	return count

func _settle() -> void:
	for _index in range(4):
		await physics_frame

func _expect(ok: bool, description: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error("Centerline placement: " + description)

func _finish() -> void:
	lab.queue_free()
	await TestSuiteBase.drain_audio(self)
	print("=== CENTERLINE PLACEMENT: %d passed, %d failed ===" % [_checks - _failures, _failures])
	quit(0 if _failures == 0 else 1)
