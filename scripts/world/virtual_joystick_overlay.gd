extends Control
class_name VirtualJoystickOverlay
## Subtle on-screen virtual joystick ring rendered while dragging to move on Android.
## Uses MOUSE_FILTER_IGNORE so it never blocks HUD buttons or 3D touch input.

var target_rig: CreatureRig = null
var ring_radius: float = 64.0
var knob_radius: float = 20.0

var _alpha: float = 0.0
var _last_origin: Vector2 = Vector2.ZERO
var _last_vec: Vector2 = Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	var is_active: bool = false
	if target_rig != null:
		var state: Dictionary = target_rig.get_touch_joystick_state()
		is_active = bool(state.get("active", false))
		if is_active:
			_last_origin = state.get("origin", Vector2.ZERO) as Vector2
			_last_vec = state.get("vec", Vector2.ZERO) as Vector2

	var prev_alpha: float = _alpha
	if is_active:
		_alpha = move_toward(_alpha, 1.0, delta * 10.0)
	else:
		_alpha = move_toward(_alpha, 0.0, delta * 6.0)

	if is_active or _alpha > 0.005 or prev_alpha > 0.005:
		queue_redraw()


func _draw() -> void:
	if _alpha <= 0.005:
		return

	var knob_pos: Vector2 = _last_origin + _last_vec * ring_radius
	var fill_col := Color(0.18, 0.72, 0.85, 0.12 * _alpha)
	var ring_col := Color(0.55, 0.92, 1.0, 0.48 * _alpha)
	var line_col := Color(0.75, 0.96, 1.0, 0.35 * _alpha)
	var knob_col := Color(0.75, 0.96, 1.0, 0.58 * _alpha)
	var dot_col := Color(0.85, 0.98, 1.0, 0.40 * _alpha)

	draw_circle(_last_origin, ring_radius, fill_col)
	draw_arc(_last_origin, ring_radius, 0.0, TAU, 48, ring_col, 2.5, true)
	draw_circle(_last_origin, 4.0, dot_col)
	if _last_vec.length() > 0.05:
		draw_line(_last_origin, knob_pos, line_col, 2.0, true)
	draw_circle(knob_pos, knob_radius, knob_col)
