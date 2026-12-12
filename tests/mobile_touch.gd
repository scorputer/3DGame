extends Node
## Send indexed touchscreen events through the viewport, including its GUI.
const CREATOR := preload("res://scenes/creator/creature_sculpting_lab.tscn")
const WORLD := preload("res://scenes/world/biome_world.tscn")
var failures := 0


func touch(index: int, point: Vector2, pressed: bool, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = get_viewport().get_final_transform() * point
	event.pressed = pressed
	event.canceled = canceled
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func drag(index: int, point: Vector2, delta: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = get_viewport().get_final_transform() * point
	event.relative = get_viewport().get_final_transform().basis_xform(delta)
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
	print("[TouchQA %s] %s" % ["PASS" if ok else "FAIL", label])


func pinch(label: String) -> void:
	var camera := get_viewport().get_camera_3d()
	# Measure where a fixed point projects on screen, independent of camera implementation.
	var target := camera.to_global(Vector3(1, 0, -5))
	var initial := camera.unproject_position(target).x
	var center := get_viewport().get_visible_rect().size * 0.5
	var offset := Vector2(48, 0)
	touch(3, center - offset, true)
	touch(8, center + offset, true)
	drag(8, center + 2 * offset, offset)
	check(camera.unproject_position(target).x > initial + 1, label + " spread magnifies active camera")
	var magnified := camera.unproject_position(target).x
	drag(8, center + offset, -offset)
	check(camera.unproject_position(target).x < magnified - 1, label + " pinch widens active camera")
	touch(8, center + offset, false)
	touch(3, center - offset, false)


func ticks(count: int) -> void:
	for i in range(count):
		await get_tree().physics_frame


func _ready() -> void:
	call_deferred("run")


func _sprint_drain_per_second(creature: CreatureRig) -> float:
	creature.atp_stamina = 100.0
	creature._physics_process(1.0 / 60.0)
	return (100.0 - creature.atp_stamina) * 60.0


func _check_displayed_energy(lab) -> void:
	var creature := preload("res://scenes/creature/creature_rig.tscn").instantiate() as CreatureRig
	add_child(creature)
	creature.set_physics_process(false)
	Input.action_press("sprint")
	Input.action_press("move_forward")
	var previous_rules := WorldSaveManager.active_ruleset
	for rules in [
		preload("res://resources/ecology/sanctuary_diversity.tres"),
		preload("res://resources/ecology/darwinian_crucible.tres"),
		preload("res://resources/ecology/coevolutionary_web.tres"),
	]:
		WorldSaveManager.active_ruleset = rules
		for title in lab.palette.CATEGORIES:
			lab.palette.open_category(title)
			for kind in lab.palette.CATEGORIES[title]:
				lab.palette.choose(kind)
				var dna := CreatureDNA.create_default()
				creature.apply_dna(dna)
				var before := _sprint_drain_per_second(creature)
				dna.parts.append({"part_id": kind, "side": 1})
				creature.apply_dna(dna)
				var additional := _sprint_drain_per_second(creature) - before
				var displayed := -1.0
				for line in str(lab.palette.details.text).split("\n"):
					if line.begins_with("Sprint load"):
						displayed = line.get_slice("+", 1).get_slice(" ", 0).to_float()
				# The inspector rounds to hundredths, while gameplay uses full precision.
				check(absf(displayed - additional) < 0.0056, "%s %s sprint cost matches gameplay" % [rules.resource_path.get_file(), kind])
	Input.action_release("move_forward")
	Input.action_release("sprint")
	WorldSaveManager.active_ruleset = previous_rules
	creature.queue_free()


func run() -> void:
	WorldSaveManager.active_ruleset = null
	var lab := CREATOR.instantiate()
	add_child(lab)
	await ticks(2)
	var candidate := CreatureDNA.create_default()
	check(lab.stats_label.text.contains("To evolve on land, raise land grip from 12 to 24."), "Scientist explains the starter's land requirement")
	candidate.apply_skin_defaults("mucous")
	var advice: String = lab._land_advice(candidate.compute_derived_stats())
	check(advice.contains("land grip from 12 to 24") and advice.contains("drying resistance from 15% to 70%"), "Both unmet land requirements are named")
	candidate.parts.append({"part_id": "limb"})
	advice = lab._land_advice(candidate.compute_derived_stats())
	check(advice.contains("To evolve on land, raise drying resistance from 15% to 70%.") and not advice.contains("grip"), "Adequate grip leaves only the skin requirement")
	candidate.apply_skin_defaults("chitin")
	check(lab._land_advice(candidate.compute_derived_stats()).begins_with("Land viable."), "Land-ready anatomy receives the affirmative assessment")
	pinch("Creator")
	var cam := get_viewport().get_camera_3d()
	var magnitude := InputEventMagnifyGesture.new()
	magnitude.position = get_viewport().get_visible_rect().size * 0.5
	magnitude.factor = 1.3
	var old_fov := cam.fov
	get_viewport().push_input(magnitude, true)
	check(cam.fov < old_fov, "Native magnification reaches the studio camera")
	check(lab.palette.buttons.size() == 8, "Creator opens with seven part categories and Skin")
	var skin_point: Vector2 = lab.palette.buttons["Skin"].get_global_rect().get_center()
	touch(2, skin_point, true)
	touch(2, skin_point, false)
	await ticks(2)
	check(lab.palette.buttons.size() == 5 and lab.palette.colors.visible, "Skin opens five texture samples and pigment controls")
	for kind in CreatureDNA.SKIN_CATALOG:
		lab.palette.buttons[kind].pressed.emit()
		check(lab.working_dna.skin_archetype == kind and lab.palette.buttons[kind].button_pressed, "Pictured skin applies " + kind)
	for label in lab.palette.CHANNELS:
		lab.palette.channel_buttons[label].pressed.emit()
		lab.palette.colors.get_child(1).get_child(2).pressed.emit()
		check(lab.working_dna.get(lab.palette.CHANNELS[label]) == "#894b89", "Swatch updates " + label)
	lab.palette.channel_buttons["Body"].pressed.emit()
	lab.palette.custom_color.color_changed.emit(Color("#981634"))
	lab.palette.buttons["scales"].pressed.emit()
	var copied := CreatureDNA.from_base64_code(lab.working_dna.to_base64_code())
	check(copied.base_color_hex == "#981634" and copied.skin_archetype == "scales", "Custom pigment survives texture change and DNA import")
	lab.palette.show_categories()
	await ticks(2)
	var senses: Button = lab.palette.buttons["Senses"]
	var category_point := senses.get_global_rect().get_center()
	touch(1, category_point, true)
	touch(1, category_point, false)
	await ticks(3)
	check(lab.palette.category == "Senses", "Tapping a category opens its option tiles")
	if lab.palette.category != "Senses":
		get_tree().quit(1)
		return
	check(is_equal_approx(lab._metabolic_multiplier(), lab.PREVIEW_RULES.metabolic_drain_mult), "Fresh Lab uses the preview world's sprint costs")
	var eye_button: Button = lab.palette.buttons["eye"]
	var source := eye_button.get_global_rect().get_center()
	var fov_before_edge := cam.fov
	var stage_center := get_viewport().get_visible_rect().size * 0.5
	var edge := Vector2(950, stage_center.y)
	touch(2, stage_center, true)
	touch(7, edge, true)
	drag(7, edge + Vector2(60, 0), Vector2(60, 0))
	check(cam.fov < fov_before_edge, "Pinch continues when the second finger starts over a panel")
	touch(7, edge + Vector2(60, 0), false)
	touch(2, stage_center, false)
	var target := cam.unproject_position(lab.rig.to_global(lab.rig.surface_point(0.315, 0.5)))
	var before: int = lab.working_dna.parts.size()
	touch(4, source, true)
	drag(4, target, target - source)
	touch(4, target, false)
	check(lab.working_dna.parts.size() == before + 2, "Palette touch drag creates a mirrored pair")
	if lab.working_dna.parts.size() == before + 2:
		var a: Dictionary = lab.working_dna.parts[before]
		var b: Dictionary = lab.working_dna.parts[before + 1]
		check(a.part_id == "eye" and a.side == -b.side and is_equal_approx(a.surface_t, b.surface_t), "Eyes share a mirrored surface location")
		lab._part_scale_slider.value = 1.55
		check(is_equal_approx(a.scale, 1.55) and is_equal_approx(b.scale, 1.55), "Resizing updates both eyes")
		await ticks(3)
		var existing: Node3D = lab.rig.skeleton.get_node("PartAttach_%d_eye" % before).get_child(0)
		var grab := cam.unproject_position(existing.global_position)
		var destination := cam.unproject_position(lab.rig.to_global(lab.rig.surface_point(0.69, 0.35)))
		var old_t: float = a.surface_t
		touch(4, grab, true)
		drag(4, destination, destination - grab)
		touch(4, destination, false)
		check(lab.working_dna.parts.size() == before + 2 and absf(a.surface_t - old_t) > 0.1 and is_equal_approx(a.surface_t, b.surface_t), "Redrag moves both existing eyes between joints")
		var decoded := CreatureDNA.from_base64_code(lab.working_dna.to_base64_code())
		check(absf(decoded.parts[before].surface_t - a.surface_t) < 0.0001 and decoded.parts[before].placement == a.placement, "Portable DNA retains continuous placement")
		lab._on_undo_part_pressed()
		check(lab.working_dna.parts.size() == before, "Undo removes the complete pair")
	for title in lab.palette.CATEGORIES:
		lab.palette.open_category(title)
		for kind in lab.palette.CATEGORIES[title]:
			lab.palette.choose(kind)
			var definition: Dictionary = CreatureDNA.PART_CATALOG[kind]
			check(lab.palette.details.text.contains(str(definition.name)) and lab.palette.details.text.contains("ATP/s"), "Tile exposes energy and build costs for " + kind)
			var point_on_side: Vector3 = lab.rig.surface_point(0.5, 0.32)
			lab.symmetry_check.button_pressed = true
			var start_stats: Dictionary = lab.working_dna.compute_derived_stats()
			lab.place_surface(kind, point_on_side)
			var stats: Dictionary = lab.working_dna.compute_derived_stats()
			check(stats.ep_cost - start_stats.ep_cost == 2 * definition.cost and is_equal_approx(stats.sprint_atp - start_stats.sprint_atp, 2.0 * definition.sprint_atp), "Pair matches both catalog costs for " + kind)
			var left: Vector3 = lab.rig.skeleton.get_node("PartAttach_%d_%s" % [before, kind]).get_child(0).position
			var right: Vector3 = lab.rig.skeleton.get_node("PartAttach_%d_%s" % [before + 1, kind]).get_child(0).position
			check(Vector3(-left.x, left.y, left.z).is_equal_approx(right), "Opposite sockets for " + kind)
			lab._on_undo_part_pressed()
			lab.place_surface(kind, lab.rig.surface_point(0.5, PI / 2))
			check(lab.working_dna.parts.size() == before + 1, "Centerline places one " + kind)
			lab._on_undo_part_pressed()
			lab.symmetry_check.button_pressed = false
			lab.place_surface(kind, point_on_side)
			check(lab.working_dna.parts.size() == before + 1, "Single mode places one " + kind)
			lab._on_undo_part_pressed()
	lab._select_part(0)
	check(lab._selection.size() == 2, "Original mirrored eyes remain linked when selected")
	_check_displayed_energy(lab)
	lab.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	seed(812)
	var world := WORLD.instantiate()
	add_child(world)
	await ticks(3)
	var player := world.get_node("Players/1") as CharacterBody3D
	pinch("World")
	var point := get_viewport().get_visible_rect().size * Vector2(0.33, 0.65)
	var delta := Vector2(90, 0)
	var start := player.position
	# A gesture beginning on a HUD button must never steer the creature.
	var guide := world.find_child("GuideButton") as Button
	var ui_point := guide.get_global_rect().get_center()
	touch(5, ui_point, true)
	drag(5, point, point - ui_point)
	await ticks(12)
	check(Vector2(player.velocity.x, player.velocity.z).length() < 0.1, "HUD drag does not steer")
	touch(5, point, false)
	touch(5, point, true)
	drag(5, point + delta, delta)
	await ticks(20)
	check(player.position.x > start.x + 0.2, "World drag moves the player horizontally")
	touch(9, point + delta * 2, true)
	await ticks(45)
	check(Vector2(player.velocity.x, player.velocity.z).length() < 0.1, "Second finger suspends steering")
	touch(9, point + delta * 2, false)
	touch(5, point + delta, false)
	touch(5, point, true)
	drag(5, point + delta, delta)
	await ticks(12)
	check(Vector2(player.velocity.x, player.velocity.z).length() > 0.2, "Fresh drag resumes steering")
	touch(5, point + delta, false, true)
	await ticks(45)
	check(Vector2(player.velocity.x, player.velocity.z).length() < 0.1, "Canceled drag stops movement")
	world.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	await TestSuiteBase.drain_audio(get_tree())
	print("=== MOBILE TOUCH SUMMARY: %d failed ===" % failures)
	get_tree().quit(1 if failures else 0)
