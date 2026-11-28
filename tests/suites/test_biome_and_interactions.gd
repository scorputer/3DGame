extends TestSuiteBase
## Regression Test: Devonian coastline slope invariant, HydrothermalGeyser state machine, & PBRTextureFactory.


func run_all() -> void:
	# 1. Devonian coastline slope: submerged reef on X < -8, dry land on X > 8
	var submerged_y := DevonianTidalShore.get_terrain_height(-12.0, 0.0)
	var land_y := DevonianTidalShore.get_terrain_height(12.0, 0.0)
	assert_true(submerged_y < 0.25, "Devonian reef at X=-12 must be below water_level_y (0.25)")
	assert_gt(land_y, 0.25, "Devonian mudflat at X=+12 must be above water_level_y (0.25)")

	# 2. HydrothermalGeyser phase cycling
	var g := HydrothermalGeyser.new()
	g.telegraph_sec = 2.0
	g.erupt_sec = 3.0
	g.cooldown_sec = 3.0
	g._timer = 0.5
	assert_eq(g.current_phase(), HydrothermalGeyser.Phase.TELEGRAPHING, "Geyser at t=0.5s must be TELEGRAPHING")
	g._timer = 3.0
	assert_eq(g.current_phase(), HydrothermalGeyser.Phase.ERUPTING, "Geyser at t=3.0s must be ERUPTING")
	g._timer = 6.5
	assert_eq(g.current_phase(), HydrothermalGeyser.Phase.COOLDOWN, "Geyser at t=6.5s must be COOLDOWN")
	g.free()

	# 3. PBRTextureFactory generates valid NoiseTexture2D normal maps
	var ntex := PBRTextureFactory.get_noise_normal_map("ci_scales", FastNoiseLite.TYPE_CELLULAR, 0.06, 7.0, 64)
	assert_true(ntex != null and ntex.as_normal_map, "PBRTextureFactory must return a normal-mapped NoiseTexture2D")
