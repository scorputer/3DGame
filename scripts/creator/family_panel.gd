extends VBoxContainer
## Live choices use the two adults frozen at conception. The third column
## appears only when a trait skipped one generation.
const Genes := preload("res://resources/creature/inheritance.gd")
const Portraits := preload("res://scripts/creator/body_examples.gd")
const SOURCES := ["Parent", "Mate", "Grandparent"]
const GOLD := Color("#ffdf93")
const MINT := Color("#83ecd2")
signal chosen(gene: String, value: Variant, message: String)
var choices := {}
var buttons := {}
var mutation: CheckButton
var gift := ""
var _rows := GridContainer.new()


class Swatch extends Button:
	var gene: String
	var value: Variant

	func _draw() -> void:
		var center := size * 0.5
		var fill := Color("#2f4855")
		var tag := ""
		if gene.ends_with("_hex"):
			fill = Color.from_string(value, fill)
		elif gene == "shell_pattern":
			fill = Color(CreatureDNA.SHELL_COLORS[value][0])
		elif gene == "tentacles":
			var mean := 0.0
			for arm in value:
				mean += arm[1]
			tag = "%.2f×" % (mean / value.size())
		else:
			tag = "%.2f×" % value
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(7)
		box.bg_color = fill
		var rect := Rect2(Vector2(4, 4), size - Vector2(8, 8))
		draw_style_box(box, rect)
		if gene == "shell_pattern":
			var ink := Color(CreatureDNA.SHELL_COLORS[value][1])
			var repeat := int([6, 3, 5, 8][value])
			for i in repeat:
				var x := 8.0 + (size.x - 16.0) * (i + 0.5) / repeat
				if value == 2:
					for y in [12.0, 21.0, 30.0]:
						draw_circle(Vector2(x, y), 3, ink, true, -1, true)
				else:
					draw_line(Vector2(x+3,7),Vector2(x-3,size.y-7),ink,3,true)
		if not tag.is_empty():
			draw_string(get_theme_font("font"), Vector2(0, center.y + 5), tag,
				HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, Color.WHITE)
		if button_pressed:
			var p := Vector2(size.x-9, 9)
			draw_circle(p, 8, Color("#102933"), true, -1, true)
			draw_polyline(PackedVector2Array([p + Vector2(-4,0),p + Vector2(-1,3),p + Vector2(4,-3)]), Color("#a1ffe4"), 2.0, true)
		if disabled:
			draw_rect(Rect2(Vector2.ZERO, size), Color("#102933bd"))


func _label(words: String, color: Color, pixels := 15) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", pixels)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func setup(parent: CreatureDNA, mate: CreatureDNA, child: CreatureDNA, fresh: bool) -> void:
	name = "FamilyTraits"
	add_theme_constant_override("separation", 6)
	var title := _label("Generation %d" % child.generation, GOLD, 21)
	add_child(title)
	if mate:
		choices = Genes.options(parent, mate)
	var older := choices.values().any(func(row): return row.size() == 3)
	_rows.columns = 1 + (2 if mate else 1) + int(older)
	_rows.add_theme_constant_override("h_separation", 5)
	_rows.add_theme_constant_override("v_separation", 5)
	add_child(_rows)
	var caption := _label("Traits" if mate else "Budding", MINT)
	caption.custom_minimum_size.x = 79
	_rows.add_child(caption)
	var adults := [parent]
	if mate:
		adults.append(mate)
	for index in adults.size():
		var box := VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_rows.add_child(box)
		var picture := TextureRect.new()
		picture.custom_minimum_size.y = 53 if older else 64
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.texture = Portraits.portrait(self, adults[index])
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(picture)
		var label := _label(SOURCES[index], MINT, 14)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(label)
	if older:
		var ancestor := _label("Grand-\nparent", GOLD, 13)
		ancestor.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ancestor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ancestor.tooltip_text = "A hidden trait from one generation further back."
		_rows.add_child(ancestor)
	for key in choices:
		_rows.add_child(_label(Genes.LABELS[key], Color("#e2f2fc"), 14))
		var cells := []
		for i in range(_rows.columns - 1):
			var row: Array = choices[key]
			if i >= row.size():
				_rows.add_child(Control.new())
				continue
			var cell := Swatch.new()
			cell.gene = key
			cell.value = row[i]
			cell.accessibility_name = SOURCES[i] + " " + Genes.LABELS[key]
			if key == "shell_pattern":
				cell.accessibility_name += " · " + CreatureDNA.SHELL_NAMES[row[i]]
			cell.tooltip_text = cell.accessibility_name
			cell.toggle_mode = true
			cell.custom_minimum_size = Vector2(55, 42)
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.focus_mode = Control.FOCUS_NONE
			for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
				var style := StyleBoxFlat.new()
				style.set_corner_radius_all(9)
				style.set_border_width_all(2)
				style.bg_color = Color("#0c212a")
				style.border_color = MINT if state.contains("pressed") else Color("#315362")
				if state == "hover":
					style.border_color = Color("#78919a")
				cell.add_theme_stylebox_override(state, style)
			_rows.add_child(cell)
			cells.append(cell)
			cell.pressed.connect(_select.bind(key, i))
		buttons[key] = cells
	if not choices.is_empty():
		add_child(_label("Tap a trait to pass it on.", Color("#b7cfd8"), 14))
	else:
		add_child(_label("One parent · same body plan" if not mate else "Matching traits", MINT))
	gift = child.adaptation
	if not gift.is_empty():
		var gift_info: Array = CreatureDNA.ADAPTATIONS[gift]
		add_child(_label("New mutation" if fresh else "Inherited adaptation", GOLD, 16))
		mutation = CheckButton.new()
		mutation.text = gift_info[0]
		mutation.accessibility_name = "Keep " + str(gift_info[0])
		mutation.custom_minimum_size.y = 41
		mutation.button_pressed = true
		mutation.toggled.connect(_keep_mutation)
		add_child(mutation)
		add_child(_label(gift_info[1], Color("#c5e2ed"), 14))
	refresh(child)


func _keep_mutation(keep: bool) -> void:
	chosen.emit("adaptation", gift if keep else "", "Trait retained." if keep else "Trait set aside.")


func _select(key: String, index: int) -> void:
	chosen.emit(key, choices[key][index], SOURCES[index] + " · " + Genes.LABELS[key])


func refresh(child: CreatureDNA) -> void:
	var expressed := Genes.profile(child)
	for key in buttons:
		var selected := false
		for cell in buttons[key]:
			var fits := expressed.has(key)
			if fits and key == "tentacles":
				fits = Genes.compatible_arms(expressed[key], cell.value)
			cell.disabled = not fits
			var matches: bool = fits and expressed[key] == cell.value
			cell.set_pressed_no_signal(matches and not selected)
			selected = selected or matches
			cell.queue_redraw()
	if mutation:
		mutation.set_pressed_no_signal(child.adaptation == gift)
