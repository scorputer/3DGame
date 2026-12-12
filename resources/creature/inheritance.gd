extends RefCounted
## A pair can pass on one unexpressed alternative per trait. Each generation
## replaces that set, so long lineages never contain a recursive family tree.
const LABELS := {
	"base_color_hex": "Body", "highlight_color_hex": "Markings",
	"biolum_color_hex": "Glow", "shell_pattern": "Shell",
	"tentacles": "Tentacles", "body_girth_scale": "Girth", "arm_reach": "Arms",
}
const MUTATION_ODDS := 5


static func profile(dna: CreatureDNA) -> Dictionary:
	var traits := {
		"base_color_hex": dna.base_color_hex,
		"highlight_color_hex": dna.highlight_color_hex,
		"biolum_color_hex": dna.biolum_color_hex,
	}
	var arms := []
	for part in dna.parts:
		match CreatureDNA.rig_kind(part.part_id):
			"shell": traits.shell_pattern = dna.shell_pattern
			"tentacle": arms.append([part.part_id, CreatureDNA.part_stretch(part).z])
	if not arms.is_empty() and arms.size() <= 128:
		traits.tentacles = arms
	if dna.body_plan == "star":
		traits.arm_reach = snappedf(dna.arm_reach, 0.01)
	elif dna.body_plan == "spine":
		traits.body_girth_scale = snappedf(dna.body_girth_scale, 0.01)
	return traits


static func compatible_arms(first: Array, other: Array) -> bool:
	if first.size() != other.size():
		return false
	for i in range(first.size()):
		if first[i][0] != other[i][0]:
			return false
	return true


static func express(dna: CreatureDNA, gene: String, value: Variant) -> void:
	if gene == "tentacles":
		# Transfer local length only. Each socket keeps its angle, mirror,
		# width, thickness, scale, tint and animation attachments.
		if not compatible_arms(profile(dna).get("tentacles", []), value):
			return
		var index := 0
		for part in dna.parts:
			if CreatureDNA.rig_kind(part.part_id) == "tentacle":
				var axes := CreatureDNA.part_stretch(part)
				part.stretch = [axes.x, axes.y, value[index][1]]
				index += 1
	elif LABELS.has(gene):
		dna.set(gene, value)


## Each row contains the parent's, the mate's and the skipped trait, in order.
## A skipped trait must actually be absent from both visible parents.
static func options(parent: CreatureDNA, mate: CreatureDNA) -> Dictionary:
	var choices := {}
	var first := profile(parent)
	var second := profile(mate)
	for key in first:
		if not second.has(key):
			continue
		if key == "tentacles" and not compatible_arms(first[key], second[key]):
			continue
		var row := [first[key], second[key]]
		for adult in [parent, mate]:
			if not adult.recessive.has(key):
				continue
			var latent = adult.recessive[key]
			if key == "tentacles" and not compatible_arms(first[key], latent):
				continue
			if latent not in row:
				row.append(latent)
				break
		if row.size() > 2 or row[0] != row[1]:
			choices[key] = row
	return choices


static func carry(child: CreatureDNA, choices: Dictionary) -> void:
	var shown := profile(child)
	child.recessive.clear()
	for key in choices:
		if not shown.has(key):
			continue
		var row: Array = choices[key]
		if key == "tentacles" and not compatible_arms(shown[key], row[0]):
			continue
		# Only a direct parent's trait can reappear as a grandparent trait.
		var spare = row[1] if shown[key] == row[0] else row[0]
		if shown[key] != spare:
			child.recessive[key] = spare.duplicate(true) if spare is Array else spare


static func conceive(parent: CreatureDNA, mate: CreatureDNA, birth_seed: int) -> CreatureDNA:
	var child := parent.duplicate(true) as CreatureDNA
	child.generation = mini(parent.generation + 1, 1000000)
	child.parent_hashes = PackedStringArray([parent.recompute_hash()])
	var rng := RandomNumberGenerator.new()
	rng.seed = birth_seed
	if mate:
		child.parent_hashes.append(mate.recompute_hash())
		var choices := options(parent, mate)
		for key in choices:
			var row: Array = choices[key]
			var source := rng.randi_range(0, 1)
			if key == "base_color_hex":
				source = 0
			elif key in ["biolum_color_hex", "shell_pattern", "tentacles"]:
				source = 1
			if row.size() == 3 and rng.randi_range(0, 2) == 0:
				source = 2
			if source != 0:
				express(child, key, row[source])
		carry(child, choices)
		if child.adaptation.is_empty():
			child.adaptation = mate.adaptation
	if child.adaptation.is_empty() and rng.randi_range(1, MUTATION_ODDS) == 1:
		var possible := CreatureDNA.ADAPTATIONS.keys()
		child.adaptation = possible[rng.randi_range(0, possible.size()-1)]
	child.recompute_hash()
	return child


static func individualize(dna: CreatureDNA, key: String, world_seed: int) -> void:
	# Create a related adult with their own markings and morphology. This
	# changes the actual swimmer the player meets, before courtship begins.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, key, "mate"])
	var accent := Color.from_hsv(rng.randf(), 0.74, 1.0)
	dna.base_color_hex = "#" + Color(dna.base_color_hex).lerp(accent, 0.42).to_html(false)
	dna.highlight_color_hex = "#" + accent.lightened(0.18).to_html(false)
	dna.biolum_color_hex = "#" + accent.to_html(false)
	dna.parent_hashes = PackedStringArray()
	dna.generation = 1
	dna.recessive.clear()
	dna.adaptation = ""
	var traits := profile(dna)
	if traits.has("shell_pattern"):
		dna.shell_pattern = (dna.shell_pattern + rng.randi_range(1, 3)) % CreatureDNA.SHELL_NAMES.size()
	if traits.has("body_girth_scale"):
		var factor := 1.18 if dna.body_girth_scale < 1.15 else 0.82
		dna.body_girth_scale = snappedf(dna.body_girth_scale * factor, 0.01)
	if traits.has("arm_reach"):
		dna.arm_reach = snappedf(dna.arm_reach + (0.21 if dna.arm_reach < 0.95 else -0.21), 0.01)
	if traits.has("tentacles"):
		var factor := 1.32 if float(traits.tentacles[0][1]) < 1.8 else 0.74
		for arm in traits.tentacles:
			arm[1] = snappedf(clampf(arm[1] * factor, 0.35, 2.5), 0.01)
		express(dna, "tentacles", traits.tentacles)
	dna.recompute_hash()
