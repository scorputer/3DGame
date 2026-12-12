extends RefCounted
## Editable starting points use the same DNA and sockets as player creations.
const NAMES := ["Octopus", "Moon jelly", "Sea star", "Tide snail"]


static func make(title: String) -> CreatureDNA:
	var dna := CreatureDNA.new()
	dna.species_name = title
	dna.spine_segment_count = 8
	dna.apply_skin_defaults("mucous")
	match title:
		"Octopus":
			dna.base_color_hex = "#bc4939"
			dna.highlight_color_hex = "#ffa376"
			dna.body_girth_scale = 1.10
			dna.spine_length_scale = 0.71
			dna.segment_radii = [0.86,1.07,1.15,1.17,1.1,1.32,1.45,1.6]
			for i in range(4):
				_pair(dna, "octo_arm", 0.57, -1.18 + i * PI / 4.0, 0.89 + i * 0.04)
			_pair(dna, "eye", 0.21, 0.29, 1.32)
			_add(dna, "beak", 0.11, -PI/2, 0.53)
		"Moon jelly":
			dna.body_plan = "bell"
			dna.apply_skin_defaults("biolum")
			dna.base_color_hex = "#4157ab"
			dna.highlight_color_hex = "#e3a4ff"
			dna.biolum_color_hex = "#60efff"
			for i in range(4):
				_pair(dna, "jelly_trail", 0.58, -1.18 + i * PI/4.0, 0.64 + i * 0.065)
			_pair(dna, "ribbon_arm", 0.90, -0.6, 0.62)
			_add(dna, "filter_mouth", 1.0, -PI/2, 0.65)
		"Sea star":
			dna.body_plan = "star"
			dna.arm_count = 5
			dna.arm_reach = 0.82
			dna.apply_skin_defaults("scales")
			dna.base_color_hex = "#c34728"
			dna.highlight_color_hex = "#ffbd65"
			_add(dna, "sucker", 1.0, -PI/2, 0.43)
		"Tide snail":
			dna.base_color_hex = "#408b80"
			dna.highlight_color_hex = "#95df99"
			dna.spine_length_scale = 0.86
			dna.body_girth_scale = 0.84
			_pair(dna, "stalk_eye", 0.14, 0.84, 0.78)
			_add(dna, "grazer", 0.08, -PI/2, 0.68)
			_add(dna, "spiral_shell", 0.50, PI/2, 1.68)
	dna.recompute_hash()
	return dna


static func _add(dna: CreatureDNA, kind: String, t: float, angle: float, size: float) -> void:
	dna.parts.append({"part_id": kind, "surface_t": t, "surface_angle": angle,
		"side": 0, "scale": size, "placement": dna.parts.size() + 1})


static func _pair(dna: CreatureDNA, kind: String, t: float, angle: float, size: float) -> void:
	_add(dna, kind, t, angle, size)
	dna.parts.back().side = 1
	var twin: Dictionary = dna.parts.back().duplicate()
	twin.surface_angle = PI - angle
	twin.side = -1
	dna.parts.append(twin)
