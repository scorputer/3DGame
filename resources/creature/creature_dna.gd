class_name CreatureDNA
extends Resource
## Portable, deterministic genome resource for LUCA: Genesis to Cosmos.
## Reconstructs the exact 3D CreatureRig, Skeleton3D BoneAttachment3D parts,
## and PBR skin shader on any peer. Derived stats are never trusted from disk.

const DNA_VERSION := 2
const MIN_SPINE_SEGMENTS := 2
const MAX_SPINE_SEGMENTS := 24
const LAND_GRIP_REQUIRED := 24.0
const LAND_DRYING_RESISTANCE := 0.70
const BASIC_DIET := {"spores": 0.75, "tissue": 0.25}

const PART_CATALOG := {
	"thermal_pit": {"sprint_atp": 0.20, "name": "Thermal Pit", "cost": 8, "thrust": 0.0, "grip": 0.0, "armor": 0.0, "bite": 0.0, "social": 0.0, "drag": 0.01},
	"filter_mouth": {"sprint_atp": 0.30, "name": "Filter Mouth", "cost": 10, "thrust": 0.0, "grip": 0.0, "armor": 0.0, "bite": -1.0, "social": 0.0, "drag": 0.02, "diet": {"spores": 1.00, "tissue": 0.15}},
	"paddle_fin": {"rig_kind": "fin", "sprint_atp": 0.85, "name": "Paddle Fin", "cost": 18, "thrust": 26.0, "grip": -2.0, "armor": 0.0, "bite": 0.0, "social": 0.0, "drag": 0.03},
	"fin": {"sprint_atp": 0.5, "name": "Hydro-Fin", "cost": 10, "thrust": 16.0, "grip": 2.0, "armor": 0.0, "bite": 0.0, "social": 2.0, "drag": -0.04},
	"limb": {"sprint_atp": 1.0, "name": "Ossified Limb", "cost": 15, "thrust": 5.0, "grip": 22.0, "armor": 4.0, "bite": 2.0, "social": 0.0, "drag": 0.05},
	"mandible": {"sprint_atp": 0.55, "name": "Serrated Mandible", "cost": 15, "thrust": -2.0, "grip": 0.0, "armor": 2.0, "bite": 24.0, "social": -5.0, "drag": 0.03, "diet": {"spores": 0.50, "tissue": 0.95}},
	"siphon": {"sprint_atp": 0.35, "name": "Resonance Siphon", "cost": 12, "thrust": 2.0, "grip": 0.0, "armor": 0.0, "bite": 0.0, "social": 24.0, "drag": 0.01},
	"eye": {"sprint_atp": 0.15, "name": "Compound Eye", "cost": 8, "thrust": 0.0, "grip": 0.0, "armor": -2.0, "bite": 4.0, "social": 8.0, "drag": 0.01},
	"plate": {"sprint_atp": 0.65, "name": "Dorsal Ridge Plate", "cost": 14, "thrust": -4.0, "grip": 0.0, "armor": 18.0, "bite": 8.0, "social": -3.0, "drag": 0.08},
	"veil_fin": {"rig_kind": "fin", "sprint_atp": 0.45, "name": "Pleated Veil Fin", "cost": 13, "thrust": 12.0, "grip": 0.0, "armor": 0.0, "bite": 0.0, "social": 9.0, "drag": -0.06},
	"web_leg": {"rig_kind": "limb", "sprint_atp": 0.9, "name": "Webbed Foot", "cost": 17, "thrust": 13.0, "grip": 15.0, "armor": 1.0, "bite": 0.0, "social": 0.0, "drag": 0.04},
	"stilt_leg": {"rig_kind": "limb", "sprint_atp": 1.2, "name": "Reef Strider", "cost": 19, "thrust": 1.0, "grip": 29.0, "armor": 2.0, "bite": 0.0, "social": 0.0, "drag": 0.07},
	"stalk_eye": {"rig_kind": "sensor", "sprint_atp": 0.22, "name": "Turquoise Stalk Eye", "cost": 10, "thrust": 0.0, "grip": 0.0, "armor": -1.0, "bite": 2.0, "social": 14.0, "drag": 0.02},
	"feelers": {"rig_kind": "sensor", "sprint_atp": 0.12, "name": "Swept Feelers", "cost": 7, "thrust": 0.0, "grip": 1.0, "armor": 0.0, "bite": 1.0, "social": 10.0, "drag": 0.01},
	"lure": {"rig_kind": "sensor", "sprint_atp": 0.5, "name": "Lantern Lure", "cost": 16, "thrust": -1.0, "grip": 0.0, "armor": 0.0, "bite": 4.0, "social": 22.0, "drag": 0.04},
	"beak": {"rig_kind": "mouth", "sprint_atp": 0.78, "name": "Hooked Beak", "cost": 18, "thrust": -1.0, "grip": 0.0, "armor": 1.0, "bite": 30.0, "social": -4.0, "drag": 0.04, "diet": {"spores": 0.28, "tissue": 1.0}},
	"sucker": {"rig_kind": "mouth", "sprint_atp": 0.36, "name": "Suction Disc", "cost": 12, "thrust": 0.0, "grip": 5.0, "armor": 0.0, "bite": 8.0, "social": 2.0, "drag": 0.03, "diet": {"spores": 0.8, "tissue": 0.74}},
	"grazer": {"rig_kind": "mouth", "sprint_atp": 0.24, "name": "Bristle Grazer", "cost": 9, "thrust": 0.0, "grip": 3.0, "armor": 0.0, "bite": 3.0, "social": 4.0, "drag": 0.02, "diet": {"spores": 0.98, "tissue": 0.32}},
	"proboscis": {"rig_kind": "mouth", "sprint_atp": 0.33, "name": "Reef Proboscis", "cost": 13, "thrust": 0.0, "grip": 0.0, "armor": 0.0, "bite": 11.0, "social": 3.0, "drag": -0.01, "diet": {"spores": 0.88, "tissue": 0.62}},
	"shell": {"rig_kind": "shell", "sprint_atp": 1.1, "name": "Arched Carapace", "cost": 22, "thrust": -7.0, "grip": 2.0, "armor": 32.0, "bite": 0.0, "social": 0.0, "drag": 0.15},
	"quills": {"rig_kind": "guard", "sprint_atp": 0.45, "name": "Crown of Quills", "cost": 11, "thrust": -2.0, "grip": 0.0, "armor": 12.0, "bite": 6.0, "social": -2.0, "drag": 0.04},
	"scute": {"rig_kind": "guard", "sprint_atp": 0.55, "name": "Overlapping Scutes", "cost": 16, "thrust": -2.0, "grip": 2.0, "armor": 20.0, "bite": 0.0, "social": 0.0, "drag": 0.05},
	"horns": {"rig_kind": "guard", "sprint_atp": 0.74, "name": "Crescent Horns", "cost": 17, "thrust": -3.0, "grip": 0.0, "armor": 11.0, "bite": 16.0, "social": -4.0, "drag": 0.06},
	"ruff": {"rig_kind": "guard", "sprint_atp": 0.52, "name": "Warning Frill", "cost": 12, "thrust": -1.0, "grip": 0.0, "armor": 8.0, "bite": 0.0, "social": 14.0, "drag": 0.07},
	"fork_tail": {"rig_kind": "tail", "sprint_atp": 0.68, "name": "Forked Fluke", "cost": 16, "thrust": 21.0, "grip": 0.0, "armor": 0.0, "bite": 0.0, "social": 0.0, "drag": -0.02},
	"fan_tail": {"rig_kind": "tail", "sprint_atp": 0.55, "name": "Sunburst Tail", "cost": 13, "thrust": 14.0, "grip": 0.0, "armor": 0.0, "bite": 0.0, "social": 9.0, "drag": 0.01},
	"whip_tail": {"rig_kind": "tail", "sprint_atp": 0.28, "name": "Whip Tail", "cost": 9, "thrust": 8.0, "grip": 1.0, "armor": 1.0, "bite": 3.0, "social": 0.0, "drag": -0.03},
	"leaf_tail": {"rig_kind": "tail", "sprint_atp": 0.42, "name": "Leaf Rudder", "cost": 12, "thrust": 11.0, "grip": 0.0, "armor": 3.0, "bite": 0.0, "social": 4.0, "drag": -0.05},
	"club_tail": {"rig_kind": "tail", "sprint_atp": 0.95, "name": "Knobbed Tail", "cost": 18, "thrust": 4.0, "grip": 0.0, "armor": 19.0, "bite": 7.0, "social": 0.0, "drag": 0.09},
	"streamers": {"rig_kind": "tail", "sprint_atp": 0.44, "name": "Swallowtail Streamers", "cost": 14, "thrust": 9.0, "grip": 0.0, "armor": 0.0, "bite": 0.0, "social": 17.0, "drag": 0.02},
	"octo_arm": {"rig_kind": "tentacle", "sprint_atp": 0.55, "name": "Sucker-lined Arm", "cost": 14, "thrust": 7.0, "grip": 8.0, "armor": 0.0, "bite": 9.0, "social": 2.0, "drag": 0.03},
	"jelly_trail": {"rig_kind": "tentacle", "sprint_atp": 0.24, "name": "Jellyfish Filaments", "cost": 10, "thrust": 4.0, "grip": 0.0, "armor": 1.0, "bite": 0.0, "social": 12.0, "drag": 0.04},
	"coil_arm": {"rig_kind": "tentacle", "sprint_atp": 0.63, "name": "Spiral Grasper", "cost": 16, "thrust": 3.0, "grip": 12.0, "armor": 1.0, "bite": 12.0, "social": 0.0, "drag": 0.05},
	"ribbon_arm": {"rig_kind": "tentacle", "sprint_atp": 0.42, "name": "Rippling Ribbon", "cost": 12, "thrust": 12.0, "grip": 0.0, "armor": 0.0, "bite": 0.0, "social": 7.0, "drag": 0.01},
	"club_arm": {"rig_kind": "tentacle", "sprint_atp": 0.74, "name": "Paddle-tipped Arm", "cost": 15, "thrust": 15.0, "grip": 3.0, "armor": 0.0, "bite": 5.0, "social": 0.0, "drag": 0.05},
	"plume_arm": {"rig_kind": "tentacle", "sprint_atp": 0.35, "name": "Feathered Tendril", "cost": 11, "thrust": 6.0, "grip": 0.0, "armor": 0.0, "bite": 0.0, "social": 15.0, "drag": 0.04},
	"boss": {"rig_kind": "guard", "sprint_atp": 0.5, "name": "Knobbed Buckler", "cost": 12, "thrust": -2.0, "grip": 3.0, "armor": 15.0, "bite": 1.0, "social": 0.0, "drag": 0.035},
	"spiral_shell": {"rig_kind": "shell", "sprint_atp": 0.85, "name": "Coiled Nautilus", "cost": 20, "thrust": -4.0, "grip": 1.0, "armor": 24.0, "bite": 0.0, "social": 3.0, "drag": 0.11},
	"bivalve": {"rig_kind": "shell", "sprint_atp": 0.6, "name": "Scallop Valves", "cost": 16, "thrust": -2.0, "grip": 2.0, "armor": 20.0, "bite": 0.0, "social": 2.0, "drag": 0.08},
	"conch": {"rig_kind": "shell", "sprint_atp": 0.9, "name": "Spired Conch", "cost": 21, "thrust": -5.0, "grip": 0.0, "armor": 26.0, "bite": 3.0, "social": 1.0, "drag": 0.13},
	"limpet": {"rig_kind": "shell", "sprint_atp": 0.45, "name": "Limpet Cap", "cost": 13, "thrust": -1.0, "grip": 7.0, "armor": 15.0, "bite": 0.0, "social": 0.0, "drag": 0.04},
	"turtle": {"rig_kind": "shell", "sprint_atp": 1.3, "name": "Mosaic Shell", "cost": 26, "thrust": -6.0, "grip": 3.0, "armor": 36.0, "bite": 0.0, "social": 0.0, "drag": 0.17},
}

const SKIN_CATALOG := {
	"mucous": {
		"name": "Mucous Membrane", "skin_mode": 0, "cost": 0,
		"armor": 6.0, "friction": 0.12, "desiccation_res": 0.15,
		"roughness": 0.14, "scale_density": 8.0, "biolum": 0.25,
		"base_hex": "#1890ad", "highlight_hex": "#70e1f5", "biolum_hex": "#2cf5d8",
	},
	"scales": {
		"name": "Overlapping Scales", "skin_mode": 1, "cost": 12,
		"armor": 20.0, "friction": 0.28, "desiccation_res": 0.75,
		"roughness": 0.34, "scale_density": 30.0, "biolum": 0.25,
		"base_hex": "#146b66", "highlight_hex": "#52b8a8", "biolum_hex": "#2cf5d8",
	},
	"chitin": {
		"name": "Segmented Chitin", "skin_mode": 2, "cost": 18,
		"armor": 38.0, "friction": 0.42, "desiccation_res": 0.94,
		"roughness": 0.26, "scale_density": 12.0, "biolum": 0.15,
		"base_hex": "#5c2e14", "highlight_hex": "#c47a44", "biolum_hex": "#f59e0b",
	},
	"biolum": {
		"name": "Bioluminescent Pores", "skin_mode": 3, "cost": 15,
		"armor": 12.0, "friction": 0.18, "desiccation_res": 0.40,
		"roughness": 0.22, "scale_density": 18.0, "biolum": 1.35,
		"base_hex": "#121d47", "highlight_hex": "#334b8a", "biolum_hex": "#38bdf8",
	},
	"feathers": {
		"name": "Plumed Feathers", "skin_mode": 4, "cost": 16,
		"armor": 14.0, "friction": 0.22, "desiccation_res": 0.68,
		"roughness": 0.56, "scale_density": 20.0, "biolum": 0.15,
		"base_hex": "#7c2d12", "highlight_hex": "#e09f3e", "biolum_hex": "#fbbf24",
	},
}

@export var dna_version: int = DNA_VERSION
@export var species_name: String = "Proto-LUCA"
@export var creator_id: String = "local_player"
@export var genome_hash: String = ""
## Discovery follows the founding genome across subsequent edits.
@export var lineage_id: String = ""
@export var budding := false
@export var parent_hashes: PackedStringArray = PackedStringArray()
## Pedigree is kept outside the expressed genome, like lineage_id.
@export var generation := 1
@export var recessive: Dictionary = {}
@export var shell_pattern := 0
@export var adaptation := ""
const ADAPTATIONS := {
	"streamlined": ["Streamlined", "10% faster swimming"],
	"stamina": ["Endurance", "15% less ATP per sprint"],
	"seal": ["Moisture seal", "25% less water loss on land"],
}
const SHELL_NAMES := ["Amber", "Lagoon", "Plum", "Ember"]
const SHELL_COLORS := [
	["#deb06e", "#85342b"], ["#8fe5ce", "#194e6d"],
	["#f1bcde", "#682e74"], ["#ffdb89", "#b83435"],
]

@export_group("Morphology")
@export var body_plan := "spine"
@export_range(3, 9) var arm_count := 5
@export_range(0.25, 1.25) var arm_reach := 0.8
@export_range(2, 24) var spine_segment_count: int = 4
@export_range(0.5, 2.5) var spine_length_scale: float = 1.0
@export_range(-0.45, 0.45) var spine_arch: float = 0.0
@export_range(0.4, 2.2) var body_girth_scale: float = 1.0
## Optional per-segment radius multipliers (0.35..2.5) for sculpted heads, waists, and tails
@export var segment_radii: Array = []
## X/Y bend the cross-section. Z is longitudinal displacement as a fraction of body length.
@export var segment_offsets := PackedVector3Array()
## Array of Dictionaries: {part_id, bone_name, offset: [x,y,z], rot_deg: [x,y,z], scale: float, side: int}
@export var parts: Array = []

@export_group("Integument")
@export var skin_archetype: String = "scales"
@export var base_color_hex: String = "#0284c7"
@export var highlight_color_hex: String = "#7dd3fc"
@export var biolum_color_hex: String = "#38bdf8"


static func create_default() -> CreatureDNA:
	var dna := CreatureDNA.new()
	dna.species_name = "Benthic Pioneer"
	dna.skin_archetype = "scales"
	dna.apply_skin_defaults("scales")
	dna.parts = [
		{"part_id": "eye", "bone_name": "spine_0", "offset": [0.22, 0.16, 0.28], "rot_deg": [0.0, 0.0, 0.0], "scale": 1.0, "side": 1},
		{"part_id": "eye", "bone_name": "spine_0", "offset": [-0.22, 0.16, 0.28], "rot_deg": [0.0, 0.0, 0.0], "scale": 1.0, "side": -1},
		{"part_id": "siphon", "bone_name": "spine_0", "offset": [0.0, 0.02, 0.42], "rot_deg": [0.0, 0.0, 0.0], "scale": 1.0, "side": 0},
		{"part_id": "fin", "bone_name": "spine_1", "offset": [0.42, 0.0, 0.0], "rot_deg": [0.0, 0.0, 0.0], "scale": 1.0, "side": 1},
		{"part_id": "fin", "bone_name": "spine_1", "offset": [-0.42, 0.0, 0.0], "rot_deg": [0.0, 0.0, 0.0], "scale": 1.0, "side": -1},
	]
	dna.recompute_hash()
	return dna


func apply_skin_defaults(archetype_id: String) -> void:
	if not SKIN_CATALOG.has(archetype_id):
		return
	skin_archetype = archetype_id
	var s: Dictionary = SKIN_CATALOG[archetype_id]
	base_color_hex = str(s.get("base_hex", "#146b66"))
	highlight_color_hex = str(s.get("highlight_hex", "#52b8a8"))
	biolum_color_hex = str(s.get("biolum_hex", "#2cf5d8"))


func food_efficiency(food: String) -> float:
	var best := -1.0
	for part in parts:
		var diet: Dictionary = PART_CATALOG.get(part.get("part_id", ""), {}).get("diet", {})
		if diet.has(food):
			best = maxf(best, float(diet[food]))
	return best if best >= 0.0 else float(BASIC_DIET.get(food, 0.0))


func upgrade_quote(parent: CreatureDNA) -> Dictionary:
	# Count newly expressed parts by type. Moving, resizing or removing an
	# inherited part is free, and removals cannot finance different additions.
	var counts := {}
	for part in parent.parts:
		var kind: String = part.part_id
		counts[kind] = int(counts.get(kind, 0)) + 1
	var added := {}
	var cost := maxi(0, int(SKIN_CATALOG[skin_archetype].cost) - int(SKIN_CATALOG[parent.skin_archetype].cost))
	for part in parts:
		var kind: String = part.part_id
		if int(counts.get(kind, 0)) > 0:
			counts[kind] -= 1
		else:
			added[kind] = true
			if PART_CATALOG.has(kind):
				cost += int(PART_CATALOG[kind].cost)
	return {"cost": cost, "added": added.keys()}


func compute_derived_stats() -> Dictionary:
	var skin: Dictionary = SKIN_CATALOG.get(skin_archetype, SKIN_CATALOG["mucous"])
	var thrust := 20.0
	var grip := 8.0
	var armor: float = float(skin.get("armor", 6.0))
	var bite := 5.0
	var social := 10.0
	var sprint_atp := 22.0
	var total_ep: int = int(skin.get("cost", 0))
	var drag: float = float(skin.get("friction", 0.2))
	var com_bias := 0.0

	for p in parts:
		var pid: String = p.get("part_id", "")
		if not PART_CATALOG.has(pid):
			continue
		var def: Dictionary = PART_CATALOG[pid]
		thrust += float(def.get("thrust", 0.0))
		grip += float(def.get("grip", 0.0))
		armor += float(def.get("armor", 0.0))
		bite += float(def.get("bite", 0.0))
		social += float(def.get("social", 0.0))
		drag += float(def.get("drag", 0.0))
		sprint_atp += float(def.sprint_atp)
		total_ep += int(def.get("cost", 0))
		var off: Array = p.get("offset", [0.0, 0.0, 0.0])
		if off.size() >= 1:
			com_bias += float(off[0])

	var water_speed_mult := clampf(1.15 - maxf(0.05, drag) * 0.65, 0.55, 1.35)
	var resistance := float(skin.get("desiccation_res", 0.15))
	match adaptation:
		"streamlined": water_speed_mult *= 1.10
		"stamina": sprint_atp *= 0.85
		"seal": resistance = 1.0 - 0.75 * (1.0 - resistance)
	var land_speed_mult: float = clampf(0.38 + (grip / 52.0) + float(skin.get("friction", 0.2)) * 0.4, 0.4, 1.45)

	return {
		"thrust": maxf(10.0, thrust),
		"grip": maxf(5.0, grip),
		"armor": clampf(armor, 0.0, 88.0),
		"bite": maxf(5.0, bite),
		"social": maxf(0.0, social),
		"desiccation_resistance": resistance,
		"ep_cost": total_ep,
		"sprint_atp": sprint_atp,
		"water_speed_mult": water_speed_mult,
		"land_speed_mult": land_speed_mult,
		"com_asymmetry": absf(com_bias),
		"terrestrial_viable": grip >= LAND_GRIP_REQUIRED and resistance >= LAND_DRYING_RESISTANCE,
	}


func _canonical_segment_radii() -> Array:
	var count := clampi(int(spine_segment_count), MIN_SPINE_SEGMENTS, MAX_SPINE_SEGMENTS)
	var out: Array = []
	for i in range(count):
		var val := 1.0
		if i < segment_radii.size():
			val = clampf(float(segment_radii[i]), 0.35, 2.5)
		out.append(snappedf(val, 0.01))
	return out


func get_segment_radius_mult(t: float) -> float:
	var count := clampi(int(spine_segment_count), MIN_SPINE_SEGMENTS, MAX_SPINE_SEGMENTS)
	if segment_radii.is_empty():
		return 1.0
	var f_idx := clampf(t, 0.0, 1.0) * float(count - 1)
	var i0 := int(floor(f_idx))
	var i1 := mini(count - 1, i0 + 1)
	var frac := f_idx - float(i0)
	var r0 := clampf(float(segment_radii[i0]) if i0 < segment_radii.size() else 1.0, 0.35, 2.5)
	var r1 := clampf(float(segment_radii[i1]) if i1 < segment_radii.size() else 1.0, 0.35, 2.5)
	return lerpf(r0, r1, frac)


func segment_offset(index: int) -> Vector3:
	return segment_offsets[index] if index >= 0 and index < segment_offsets.size() else Vector3.ZERO


func spine_offset(t: float) -> Vector3:
	if segment_offsets.is_empty():
		return Vector3.ZERO
	var last := spine_segment_count - 1
	var station := clampf(t, 0.0, 1.0) * last
	var i := mini(floori(station), last - 1)
	var f := station - i
	var a := segment_offset(i)
	var b := segment_offset(i + 1)
	var bend := a.cubic_interpolate(b, segment_offset(maxi(0, i - 1)), segment_offset(mini(last, i + 2)), f)
	# Linear longitudinal interpolation keeps stations ordered for picking and UVs.
	bend.z = lerpf(a.z, b.z, f)
	return bend


func set_segment_offset(index: int, value: Vector3) -> void:
	if index < 0 or index >= spine_segment_count or not value.is_finite():
		return
	segment_offsets.resize(spine_segment_count)
	var step := 1.0 / (spine_segment_count - 1)
	var upper := segment_offset(index - 1).z + 0.85 * step if index > 0 else 0.35
	var lower := segment_offset(index + 1).z - 0.85 * step if index < spine_segment_count - 1 else -0.35
	segment_offsets[index] = Vector3(clampf(value.x, -1.5, 1.5), clampf(value.y, -1.5, 1.5),
		clampf(value.z, lower, upper)).snappedf(0.0001)


func resample_segments(count: int) -> void:
	count = clampi(count, MIN_SPINE_SEGMENTS, MAX_SPINE_SEGMENTS)
	if count == spine_segment_count:
		return
	var radii := []
	var offsets := PackedVector3Array()
	for i in range(count):
		var t := float(i) / (count - 1)
		if not segment_radii.is_empty():
			radii.append(snappedf(get_segment_radius_mult(t), 0.01))
		if not segment_offsets.is_empty():
			offsets.append(spine_offset(t).snappedf(0.0001))
	spine_segment_count = count
	segment_radii = radii
	segment_offsets = offsets


static func part_stretch(part: Dictionary) -> Vector3:
	var axes = part.get("stretch", [])
	var result := Vector3.ONE
	if axes is Array:
		for axis in range(mini(3, axes.size())):
			result[axis] = snappedf(clampf(float(axes[axis]), 0.35, 2.5), 0.01)
	return result


static func rig_kind(kind: String) -> String:
	return PART_CATALOG.get(kind, {}).get("rig_kind", kind)


static func limb_knee_bend(part: Dictionary) -> float:
	if rig_kind(part.get("part_id", "")) != "limb":
		return 0.0
	var raw: Variant = part.get("knee_bend", 0.0)
	if not (raw is int or raw is float) or not is_finite(float(raw)):
		return 0.0
	return snappedf(clampf(float(raw), -1.0, 1.0), 0.01)


func _canonical_parts() -> Array:
	var norm: Array = []
	for p in parts:
		if typeof(p) != TYPE_DICTIONARY:
			continue
		var off: Array = p.get("offset", [0.0, 0.0, 0.0])
		var rot: Array = p.get("rot_deg", [0.0, 0.0, 0.0])
		norm.append({
			"bone_name": str(p.get("bone_name", "spine_1")),
			"offset": [
				snappedf(float(off[0]) if off.size() > 0 else 0.0, 0.001),
				snappedf(float(off[1]) if off.size() > 1 else 0.0, 0.001),
				snappedf(float(off[2]) if off.size() > 2 else 0.0, 0.001),
			],
			"part_id": str(p.get("part_id", "fin")),
			"rot_deg": [
				snappedf(float(rot[0]) if rot.size() > 0 else 0.0, 0.01),
				snappedf(float(rot[1]) if rot.size() > 1 else 0.0, 0.01),
				snappedf(float(rot[2]) if rot.size() > 2 else 0.0, 0.01),
			],
			"color_hex": str(p.get("color_hex", "")),
			"scale": snappedf(float(p.get("scale", 1.0)), 0.01),
			"side": int(p.get("side", 0)),
		})
		var stretch := part_stretch(p)
		if not stretch.is_equal_approx(Vector3.ONE):
			norm.back()["stretch"] = [stretch.x, stretch.y, stretch.z]
		var bend := limb_knee_bend(p)
		if not is_zero_approx(bend):
			norm.back()["knee_bend"] = bend
		if p.has("surface_t"):
			norm.back()["surface_t"] = snappedf(clampf(float(p.surface_t), 0.0, 1.0), 0.00001)
			norm.back()["surface_angle"] = snappedf(float(p.get("surface_angle", 0.0)), 0.00001)
			norm.back()["placement"] = int(p.get("placement", 0))
	return norm


func to_canonical_dict() -> Dictionary:
	var result := {
		"dna_version": int(dna_version),
		"species_name": str(species_name),
		"creator_id": str(creator_id),
		"parent_hashes": Array(parent_hashes),
		"spine_segment_count": clampi(int(spine_segment_count), MIN_SPINE_SEGMENTS, MAX_SPINE_SEGMENTS),
		"spine_length_scale": snappedf(clampf(float(spine_length_scale), 0.5, 2.5), 0.01),
		"spine_arch": snappedf(clampf(float(spine_arch), -0.45, 0.45), 0.01),
		"body_girth_scale": snappedf(clampf(float(body_girth_scale), 0.4, 2.2), 0.01),
		"segment_radii": _canonical_segment_radii(),
		"skin_archetype": str(skin_archetype),
		"base_color_hex": str(base_color_hex),
		"highlight_color_hex": str(highlight_color_hex),
		"biolum_color_hex": str(biolum_color_hex),
		"parts": _canonical_parts(),
	}

	# Omit the default so existing paired lineages and purchased visits still match.
	if budding:
		result.budding = true
	if shell_pattern != 0:
		result.shell_pattern = shell_pattern
	if ADAPTATIONS.has(adaptation):
		result.adaptation = adaptation
	# Keep legacy genome hashes stable for the default body plan.
	if body_plan in ["star", "bell"]:
		result.body_plan = body_plan
		if body_plan == "star":
			result.arm_count = clampi(arm_count, 3, 9)
			result.arm_reach = snappedf(clampf(arm_reach, 0.25, 1.25), 0.01)
	# Keep existing hashes for creatures with a neutral spine.
	var offsets := []
	var bent := false
	for value in segment_offsets:
		offsets.append([value.x, value.y, value.z])
		bent = bent or not value.is_zero_approx()
	if bent:
		result["segment_offsets"] = offsets
	return result


func recompute_hash() -> String:
	var canonical := JSON.stringify(to_canonical_dict(), "", true)
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(canonical.to_utf8_buffer())
	genome_hash = ctx.finish().hex_encode()
	return genome_hash


func to_dict() -> Dictionary:
	recompute_hash()
	var d := to_canonical_dict()
	if not lineage_id.is_empty():
		d["lineage_id"] = lineage_id
	if generation > 1:
		d["generation"] = generation
	if not recessive.is_empty():
		d["recessive"] = recessive.duplicate(true)
	d["genome_hash"] = genome_hash
	return d


static func from_dict(d: Dictionary) -> CreatureDNA:
	var dna := CreatureDNA.new()
	dna.dna_version = int(d.get("dna_version", DNA_VERSION))
	if d.get("body_plan") in ["star", "bell"]:
		dna.body_plan = d.body_plan
		dna.arm_count = clampi(int(d.get("arm_count", 5)), 3, 9)
		dna.arm_reach = clampf(float(d.get("arm_reach", 0.8)), 0.25, 1.25)
	dna.lineage_id = str(d.get("lineage_id", ""))
	dna.budding = d.get("budding", false) == true
	dna.generation = clampi(int(d.get("generation", 1)), 1, 1000000)
	dna.shell_pattern = clampi(int(d.get("shell_pattern", 0)), 0, SHELL_NAMES.size() - 1)
	var mutation := str(d.get("adaptation", ""))
	if ADAPTATIONS.has(mutation):
		dna.adaptation = mutation
	if d.get("recessive") is Dictionary:
		dna.recessive = _read_reserve(d.recessive)
	dna.species_name = str(d.get("species_name", "Imported Organism"))
	dna.creator_id = str(d.get("creator_id", "unknown"))
	var ph: Array = d.get("parent_hashes", [])
	dna.parent_hashes = PackedStringArray(ph)
	dna.spine_segment_count = clampi(int(d.get("spine_segment_count", 4)), MIN_SPINE_SEGMENTS, MAX_SPINE_SEGMENTS)
	dna.spine_length_scale = clampf(float(d.get("spine_length_scale", 1.0)), 0.5, 2.5)
	dna.spine_arch = clampf(float(d.get("spine_arch", 0.0)), -0.45, 0.45)
	dna.body_girth_scale = clampf(float(d.get("body_girth_scale", 1.0)), 0.4, 2.2)
	var raw_offsets = d.get("segment_offsets", [])
	if raw_offsets is Array and not raw_offsets.is_empty():
		var count := dna.spine_segment_count
		dna.segment_offsets.resize(count)
		var previous := -0.35
		for i in range(count):
			var entry = raw_offsets[i] if i < raw_offsets.size() else []
			var v := Vector3.ZERO
			if entry is Array and entry.size() == 3 and entry.all(func(n): return n is float or n is int):
				v = Vector3(float(entry[0]), float(entry[1]), float(entry[2]))
				if not v.is_finite():
					v = Vector3.ZERO
			var t := float(i) / (count - 1)
			var gap := 0.15 / (count - 1)
			var station := clampf(t - v.z, previous + (gap if i > 0 else 0.0), 1.35 - (count - 1 - i) * gap)
			dna.segment_offsets[i] = Vector3(clampf(v.x, -1.5, 1.5), clampf(v.y, -1.5, 1.5), t - station).snappedf(0.0001)
			previous = station
	var raw_radii = d.get("segment_radii", [])
	dna.segment_radii = raw_radii.duplicate(true) if typeof(raw_radii) == TYPE_ARRAY else []
	dna.skin_archetype = str(d.get("skin_archetype", "scales"))
	if not SKIN_CATALOG.has(dna.skin_archetype):
		dna.skin_archetype = "scales"
	dna.base_color_hex = str(d.get("base_color_hex", SKIN_CATALOG[dna.skin_archetype]["base_hex"]))
	dna.highlight_color_hex = str(d.get("highlight_color_hex", SKIN_CATALOG[dna.skin_archetype]["highlight_hex"]))
	dna.biolum_color_hex = str(d.get("biolum_color_hex", SKIN_CATALOG[dna.skin_archetype]["biolum_hex"]))
	var raw_parts = d.get("parts", [])
	dna.parts = raw_parts.duplicate(true) if typeof(raw_parts) == TYPE_ARRAY else []
	dna.recompute_hash()
	return dna


func to_base64_code() -> String:
	var raw := JSON.stringify(to_dict()).to_utf8_buffer()
	return "LUCA1:" + Marshalls.raw_to_base64(raw)


static func from_base64_code(code: String) -> CreatureDNA:
	var cleaned := code.strip_edges()
	if cleaned.begins_with("LUCA1:"):
		cleaned = cleaned.substr(6)
	var raw := Marshalls.base64_to_raw(cleaned)
	if raw.is_empty():
		return null
	var parsed = JSON.parse_string(raw.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		return null
	return CreatureDNA.from_dict(parsed)


## Accept only a flat set of alternative traits from a portable code. Never
## deserialize full ancestor genomes into the next generation.
static func _read_reserve(raw: Dictionary) -> Dictionary:
	var traits := {}
	for gene in ["base_color_hex", "highlight_color_hex", "biolum_color_hex"]:
		var color = raw.get(gene)
		if color is String and color.length() == 7 and color.begins_with("#") and Color.html_is_valid(color):
			traits[gene] = color
	for gene in ["body_girth_scale", "arm_reach", "shell_pattern"]:
		var value = raw.get(gene)
		if (value is int or value is float) and is_finite(value):
			match gene:
				"arm_reach": traits[gene] = snappedf(clampf(value, 0.25, 1.25), 0.01)
				"body_girth_scale": traits[gene] = snappedf(clampf(value, 0.4, 2.2), 0.01)
				"shell_pattern": traits[gene] = clampi(int(value), 0, SHELL_NAMES.size() - 1)
	var arms = raw.get("tentacles")
	if arms is Array and arms.size() > 0 and arms.size() <= 128:
		var clean := []
		for entry in arms:
			if not entry is Array or entry.size() != 2 or not entry[0] is String or rig_kind(entry[0]) != "tentacle":
				return traits
			if not (entry[1] is int or entry[1] is float) or not is_finite(entry[1]):
				return traits
			clean.append([entry[0], snappedf(clampf(entry[1], 0.35, 2.5), 0.01)])
		traits.tentacles = clean
	return traits
