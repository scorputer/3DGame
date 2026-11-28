extends Node3D
## Automated Visual QA Screenshot Capture Bench for Biome Elements.
## Captures reproducible PNG screenshots of all Devonian biome stages & interactive props
## into user://qa_screenshots/biome_bench/ and ./qa_screenshots/biome_bench/,
## asserts measurable camera-view contrast & distinctness, and exits cleanly.

@onready var qa_cam: Camera3D = $QACamera
@onready var status_lbl: Label = $CanvasLayer/StatusLabel

var output_dir: String
var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	var root := OS.get_environment("LUCA_QA_OUTPUT")
	if root.is_empty():
		root = ProjectSettings.globalize_path("user://qa_screenshots")
	output_dir = root.path_join("biome_bench")
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		printerr("[BiomeQA FAIL] Cannot create ", output_dir)
		get_tree().quit(1)
		return
	call_deferred("_run_capture_sequence")


func _pixel_variance_score(img: Image) -> float:
	if img == null:
		return 0.0
	var w := img.get_width()
	var h := img.get_height()
	var mean := Vector3.ZERO
	var samples: Array[Vector3] = []
	for y in range(0, h, 8):
		for x in range(0, w, 8):
			var c := img.get_pixel(x, y)
			var v := Vector3(c.r, c.g, c.b)
			samples.append(v)
			mean += v
	if samples.is_empty():
		return 0.0
	mean /= float(samples.size())
	var variance := 0.0
	for v in samples:
		variance += (v - mean).length_squared()
	return variance / float(samples.size())


func _run_capture_sequence() -> void:
	print("=== LUCA Biome Elements Visual QA ===")
	var geyser := get_node_or_null("ShowcaseGeyser") as Node3D
	if geyser:
		geyser.position.y = DevonianTidalShore.get_terrain_height(geyser.position.x, geyser.position.z) - 0.10

	# Allow NoiseTexture2D threads & shaders time to finish uploading to GPU
	for _i in range(6):
		await RenderingServer.frame_post_draw

	var shots := [
		{"name": "01_creature_macro_closeup.png", "pos": Vector3(-3.3, 0.55, 2.2), "look": Vector3(-5.5, 0.05, 0.0)},
		{"name": "02_devonian_shoreline_wide.png", "pos": Vector3(-13.0, 8.8, 16.5), "look": Vector3(2.0, 0.4, 0.0)},
		{"name": "03_underwater_reef_mood.png", "pos": Vector3(-14.5, 1.4, 5.5), "look": Vector3(-8.5, -0.5, -1.5)},
		{"name": "04_dry_mudflat_cooksonia.png", "pos": Vector3(13.5, 3.2, 7.5), "look": Vector3(7.0, 1.1, 0.0)},
		{"name": "05_hydrothermal_geyser_closeup.png", "pos": Vector3(-5.2, 2.2, 2.4), "look": Vector3(-8.6, 0.3, -2.5)},
	]

	var previous_views := {}
	for s in shots:
		status_lbl.hide() # Compare the world, excluding the changing shot caption.
		qa_cam.global_position = s["pos"]
		qa_cam.look_at(s["look"], Vector3.UP)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if img == null or img.is_empty():
			_failed += 1
			printerr("[BiomeQA FAIL] Empty frame: ", s["name"])
			continue
		if img.save_png(output_dir.path_join(s["name"])) != OK:
			_failed += 1
			printerr("[BiomeQA FAIL] Could not write ", s["name"])
		# Compare small versions of every pair to detect a stuck camera.
		var thumbnail := img.duplicate() as Image
		thumbnail.resize(32, 18, Image.INTERPOLATE_BILINEAR)
		for label in previous_views:
			var prior: Image = previous_views[label]
			var metrics := thumbnail.compute_image_metrics(prior, false)
			if float(metrics["mean"]) < 0.015:
				_failed += 1
				printerr("[BiomeQA FAIL] Indistinguishable views: ", label, " and ", s["name"])
		previous_views[s["name"]] = thumbnail
		var var_score := _pixel_variance_score(img)
		if var_score >= 0.005:
			_passed += 1
			print("[BiomeQA PASS] %s -> variance %.4f" % [s["name"], var_score])
		else:
			_failed += 1
			printerr("[BiomeQA FAIL] %s -> flat/blank render (variance %.5f)" % [s["name"], var_score])

	status_lbl.text = "Biome Visual QA Complete! Saved 5 PNGs."
	print("=== BIOME VISUAL QA SUMMARY: %d passed, %d failed ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
