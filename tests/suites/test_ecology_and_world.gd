extends TestSuiteBase
## Module Test: Dual-Mode Ecology presets (Darwinian vs Sanctuary) & Minecraft-style world saves.


func run_all() -> void:
	var darwin := load("res://resources/ecology/darwinian_crucible.tres") as EcologyRuleset
	var sanctuary := load("res://resources/ecology/sanctuary_diversity.tres") as EcologyRuleset

	assert_true(darwin != null and sanctuary != null, "EcologyRuleset .tres presets must load cleanly")
	if darwin and sanctuary:
		assert_true(darwin.lethal_starvation, "Darwinian Crucible must enforce lethal starvation")
		assert_true(darwin.allow_predatory_extraction, "Darwinian Crucible must allow predatory extraction")
		assert_true(not sanctuary.lethal_starvation, "Sanctuary must disable lethal starvation")
		assert_true(sanctuary.zero_punishment_sandbox, "Sanctuary must enable zero_punishment_sandbox")
		assert_gt(sanctuary.nutrient_abundance, darwin.nutrient_abundance, "Sanctuary must have higher nutrient abundance")

	var wm_script: Resource = load("res://scripts/persistence/world_save_manager.gd")
	var wm: Node = wm_script.new()
	wm._ready()

	var wid: String = wm.create_world("CI_Test_World", "res://resources/ecology/sanctuary_diversity.tres", 12345)
	assert_eq(wid, "ci_test_world", "World ID should be normalized slug")
	wm.save_player_state("peer_1", {"ep": 120, "hydration": 95.0})
	var pstate: Dictionary = wm.load_player_state("peer_1")
	assert_eq(int(pstate.get("ep", 0)), 120, "Player state EP persisted in world directory")

	wm.free()
