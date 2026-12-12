extends Control
## A brief non-modal receipt for a completed encounter. It sits below the subjects.
var title := Label.new()
var detail := Label.new()
var _age := 0.0
var _accent := Color("#91f6d2")
const LIFE := 3.5


func _ready() -> void:
	name = "EncounterBanner"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_CENTER_BOTTOM)
	offset_top = -168
	offset_bottom = -64
	offset_left = -295
	offset_right = 295
	for label in [title, detail]:
		label.mouse_filter = MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.add_theme_font_size_override("font_size", 27 if label == title else 20)
		label.position = Vector2(54, 11) if label == title else Vector2(16, 49)
		label.size = Vector2(482, 38) if label == title else Vector2(558, 40)
		add_child(label)
	hide()
	set_process(false)


func celebrate(headline: String, reward: String, birth := false) -> void:
	title.text = headline
	detail.text = reward
	detail.add_theme_font_size_override("font_size", 17 if reward.length() > 45 else 20)
	_accent = Color("#ffdc86") if birth else Color("#92f8d8")
	title.add_theme_color_override("font_color", _accent)
	_age = 0
	modulate.a = 0
	show()
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	_age += delta
	modulate.a = smoothstep(0.0, 0.14, _age) * (1.0 - smoothstep(LIFE - 0.42, LIFE, _age))
	pivot_offset = size * 0.5
	scale = Vector2.ONE * lerpf(0.9, 1.0, smoothstep(0.0, 0.23, _age))
	if _age >= LIFE:
		hide()
		set_process(false)
	elif _age < 1.3:
		queue_redraw()


func _draw() -> void:
	var card := StyleBoxFlat.new()
	card.bg_color = Color("#061e2cf5")
	card.border_color = _accent
	card.set_border_width_all(2)
	card.set_corner_radius_all(23)
	card.shadow_color = Color("#00091159")
	card.shadow_size = 9
	draw_style_box(card, Rect2(Vector2.ZERO, size))
	for side in [-1, 1]:
		var origin := size * 0.5 + Vector2(side * (size.x * 0.5 - 39), -18)
		var burst := smoothstep(0.0, 1.0, _age)
		for j in range(4):
			var center := origin
			var r := 12.0
			var color := _accent
			if j > 0:
				center += Vector2(side, 0.0).rotated((j - 2) * 0.88) * lerpf(14.0, 58.0, burst)
				color.a = 1.0 - burst
				r = 5
			draw_colored_polygon(PackedVector2Array([center + Vector2.UP*r, center + Vector2.RIGHT*r*0.54,
				center + Vector2.DOWN*r, center + Vector2.LEFT*r*0.54]), color)
