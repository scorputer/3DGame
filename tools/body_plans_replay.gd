extends Node
## Turntable capture of the actual Free Play drafts and swim preview.
const FRAMES := 96
const SPECIES := ["Tide snail", "Octopus", "Moon jelly", "Sea star"]
@onready var lab := $CreatureSculptingLab
@onready var camera: Camera3D = $CreatureSculptingLab/StudioCamera
var caption := Label.new()
var frame := 0


func _ready() -> void:
	process_priority = 10
	$CreatureSculptingLab/CanvasLayer.hide()
	var overlay := CanvasLayer.new()
	add_child(overlay)
	overlay.add_child(caption)
	caption.position = Vector2(36, 28)
	caption.add_theme_font_size_override("font_size", 30)
	caption.add_theme_color_override("font_color", Color("#e5fbf8"))
	caption.add_theme_color_override("font_outline_color", Color("#0a2330"))
	caption.add_theme_constant_override("outline_size", 6)
	camera.fov = 24


func _process(_delta: float) -> void:
	var index := floori(float(frame) / FRAMES)
	var tick := frame % FRAMES
	if index == SPECIES.size():
		print("=== BODIES REPLAY: PASS ===")
		get_tree().quit(0)
		return
	if tick == 0:
		lab.swim_button.button_pressed = false
		lab.examples.choose(SPECIES[index])
		lab.turntable.rotation = Vector3.ZERO
		lab.swim_button.button_pressed = true
		$CreatureSculptingLab/StudioStage/Pedestal.hide()
		caption.text = SPECIES[index]
	if tick == 18 and (lab.working_dna.species_name != SPECIES[index] or lab.rig.gait_phase <= 0.0):
		push_error("Preview did not animate " + SPECIES[index])
		get_tree().quit(1)
		return
	var progress := float(tick) / (FRAMES - 1)
	var tilt := 1.21 if index == 3 else (0.04 if index == 2 else 0.35)
	camera.basis = Basis(Vector3.UP, 0.08 + 1.75 * progress) * Basis(Vector3.RIGHT, -tilt)
	var rig: CreatureRig = lab.rig
	var basis := rig.global_basis.inverse() * camera.global_basis
	var slopes := CreatureRig.Framing.slopes_for(camera, Vector2(0.76, 0.75))
	camera.global_position = rig.to_global(rig.framing.camera_position(basis, slopes, 2.5))
	frame += 1
