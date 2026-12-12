extends Node
const Genes := preload("res://resources/creature/inheritance.gd")
const Examples := preload("res://resources/creature/creature_examples.gd")
var checks := TestSuiteBase.new()


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var founder := Examples.make("Tide snail")
	var baseline := founder.recompute_hash()
	var legacy := founder.to_dict()
	checks.assert_true(not legacy.has("generation") and not legacy.has("recessive") and not legacy.has("adaptation") and not legacy.has("shell_pattern"), "Default fields are omitted from legacy DNA")
	checks.assert_eq(CreatureDNA.from_dict(legacy).genome_hash, baseline, "Legacy hashes survive")
	var lagoon := founder.duplicate(true) as CreatureDNA
	lagoon.shell_pattern = 1
	lagoon.base_color_hex = "#6644bb"
	var parent := Genes.conceive(founder, lagoon, 9271)
	checks.assert_true(parent.generation == 2 and parent.shell_pattern == 1 and parent.recessive.shell_pattern == 0, "A shell pattern can skip the child")
	checks.assert_true(founder.to_dict() == legacy and founder.recessive.is_empty(), "Parents are immutable during inheritance")
	var code := parent.to_base64_code()
	var copy := CreatureDNA.from_base64_code(code)
	checks.assert_true(copy.recessive == parent.recessive and copy.generation == 2 and copy.genome_hash == parent.genome_hash, "Portable code keeps dormant traits")
	var card := DNAStorage.export_png_creature_card(copy, Image.create(8,8,false,Image.FORMAT_RGB8))
	var restored := DNAStorage.import_png_creature_card(card)
	checks.assert_true(restored.recessive == copy.recessive and restored.generation == 2 and restored.shell_pattern == 1, "PNG card keeps both shell alternatives")
	var plum := founder.duplicate(true) as CreatureDNA
	plum.shell_pattern = 2
	var choices := Genes.options(copy, plum)
	checks.assert_eq(choices.shell_pattern,[1,2,0],"Third column reflects an actual grandparent")
	var count := 0
	var observed := {}
	var stable := true
	for i in range(120):
		var child := Genes.conceive(copy,plum,i+100)
		if child.shell_pattern == 0:
			count += 1
		if not child.adaptation.is_empty():
			observed[child.adaptation] = true
		stable = stable and child.to_dict() == Genes.conceive(copy,plum,i+100).to_dict()
		stable = stable and child.upgrade_quote(copy).cost == 0 and child.generation == 3
	checks.assert_true(count > 0 and count < 120, "An ancestral trait returns naturally in some births")
	checks.assert_true(stable, "Matching parents and seed always reproduce the same free inheritance")
	checks.assert_true(observed.size() == 3, "All three adaptation outcomes occur in this sample")
	checks.assert_true(parent.recessive.shell_pattern == 0 and copy.recessive.shell_pattern == 0, "Sibling rolls cannot rewrite a parent's reserve")
	var stats := founder.compute_derived_stats()
	for key in CreatureDNA.ADAPTATIONS:
		var mutant := founder.duplicate(true) as CreatureDNA
		mutant.adaptation = key
		var changed := mutant.compute_derived_stats()
		match key:
			"streamlined": checks.assert_true(is_equal_approx(changed.water_speed_mult, 1.1 * float(stats.water_speed_mult)), "Swim speed is 10 percent higher")
			"seal": checks.assert_true(is_equal_approx(1.0 - changed.desiccation_resistance, 0.75 * (1.0 - stats.desiccation_resistance)), "Remaining water loss is reduced by a quarter")
			"stamina": checks.assert_true(is_equal_approx(changed.sprint_atp, 0.85 * float(stats.sprint_atp)), "Sprint costs fifteen percent less")
		var offspring := Genes.conceive(mutant, null, 22)
		checks.assert_true(offspring.adaptation == key and offspring.compute_derived_stats() == changed, "Inherited effect does not stack")
		checks.assert_true(offspring.parent_hashes.size() == 1, "No phantom mate")
	var star := Examples.make("Sea star")
	var other := star.duplicate(true) as CreatureDNA
	Genes.individualize(other, "star", 741)
	Genes.express(star, "arm_reach", other.arm_reach)
	checks.assert_true(star.arm_count == 5 and star.arm_reach == other.arm_reach and star.arm_reach != 0.82, "Radial reach changes without breaking the disc")
	for species in ["Moon jelly","Octopus"]:
		var original := Examples.make(species)
		var donor := original.duplicate(true) as CreatureDNA
		Genes.individualize(donor,"second",387)
		var original_parts := original.parts.duplicate(true)
		var young := Genes.conceive(original,donor,213)
		checks.assert_true(Genes.profile(young).tentacles == Genes.profile(donor).tentacles and Genes.profile(young).tentacles != Genes.profile(original).tentacles, species + " inherits real tentacle length")
		var same := original_parts.size() == young.parts.size()
		for i in young.parts.size():
			var part: Dictionary = young.parts[i].duplicate()
			part.erase("stretch")
			same = same and part == original_parts[i]
		checks.assert_true(same and original_parts == original.parts, species + " keeps all attachments, pairs, orientation and scales")
		var saved := CreatureDNA.from_base64_code(young.to_base64_code())
		checks.assert_true(saved.genome_hash == young.genome_hash and saved.recessive == young.recessive, "Tentacle length and alternate values survive export")
		donor.parts.remove_at(0)
		checks.assert_true(not Genes.options(original, donor).has("tentacles"), "Mismatched tentacle layouts cannot overwrite mounts")
	var bad := CreatureDNA.from_dict({"shell_pattern": -5, "generation": -99, "adaptation": "impossible", "recessive":{"tentacles": [["eye",1]], "alien": 5, "base_color_hex":"broken"}})
	checks.assert_true(bad.adaptation == "" and bad.generation == 1 and bad.recessive.is_empty() and bad.shell_pattern == 0, "Invalid portable traits are filtered")
	var long_line := founder
	for i in range(50):
		long_line = Genes.conceive(long_line,plum,i)
	checks.assert_true(long_line.generation == 51 and long_line.parent_hashes.size() == 2 and long_line.to_base64_code().length() < code.length() + 550, "Fifty generations stay bounded")
	for err in checks.failures:
		printerr(err)
	print("=== INHERITANCE: %d passed, %d failed ===" % [checks.passed, checks.failed])
	await TestSuiteBase.drain_audio(get_tree())
	get_tree().quit(int(checks.failed > 0))
