extends Node3D
## Automated Visual QA Screenshot Capture Bench.
## Run this scene (F6 in Godot, or via CLI without --headless) to capture reproducible
## PNG screenshots of all 5 visual benchmark stages into user://qa_screenshots/.

const OUT_DIR := "user://qa_screenshots"

@onready var qa_cam: Camera3D = $QACamera
@onready var status_lbl: Label = $CanvasLayer/StatusLabel


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	_run_capture_sequence()


func _run_capture_sequence() -> void:
	# Allow NoiseTexture2D threads & shaders 4 frames to finish uploading to GPU
	for _i in range(4):
		await get_tree().process_frame

	var shots := [
		{"name": "01_creature_macro_closeup.png", "pos": Vector3(-3.8, 1.35, 2.6), "look": Vector3(-5.5, 0.85, 0.0)},
		{"name": "02_devonian_shoreline_wide.png", "pos": Vector3(-12.0, 9.5, 16.0), "look": Vector3(2.0, 0.5, 0.0)},
		{"name": "03_underwater_reef_mood.png", "pos": Vector3(-15.0, 1.2, 6.0), "look": Vector3(-9.0, -0.4, -2.0)},
		{"name": "04_dry_mudflat_cooksonia.png", "pos": Vector3(14.0, 4.2, 8.0), "look": Vector3(8.0, 1.5, 0.0)},
	]

	for s in shots:
		qa_cam.global_position = s["pos"]
		qa_cam.look_at(s["look"], Vector3.UP)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var out_path := "%s/%s" % [OUT_DIR, s["name"]]
		img.save_png(out_path)
		print("[VisualQA] Saved %s" % out_path)

	status_lbl.text = "Visual QA Complete! Saved 4 PNGs to user://qa_screenshots/ (Project -> Open User Data Folder)"
	print("[VisualQA] All benchmark captures complete.")
