# LUCA: Genesis to Cosmos — Godot 4.7.2 `v1.0.2-alpha`

Modular parallel-track vertical slice for **Godot 4.7.2-stable**, uniting 6 decoupled specialist modules over a typed `GameEventBus`.

## Modular Architecture (`v1.0.2-alpha`)
- **Shared Backbone:** `scripts/core/game_event_bus.gd` (`GameEventBus` Autoload), `resources/biomes/biome_profile.gd`, `resources/creature/creature_dna.gd`, and `resources/ecology/ecology_ruleset.gd`.
- **Track 2 · Biome Creator (`modules/biomes/`):** `DevonianTidalShore` sloped heightmap coastline, `tidal_water.gdshader` animated water surface, `MultiMeshInstance3D` instanced *Cooksonia* flora, stromatolite domes, and standalone `test_biomes.tscn` QA harness.
- **Track 3 · Game Interactions (`modules/interactions/`):** `HydrothermalGeyser` slingshot state machine, `NutrientSpore` foraging loop, `AICreatureAgent` emergent ecology AI (adapts to *Darwinian Crucible* vs. *Sanctuary*), and standalone `test_interactions.tscn` QA harness.
- **Track 5 · UX & Onboarding (`modules/ux/`):** `DiegeticHUD` event-driven 60-second action-gated quest tracker.
- **Track 6 · Procedural Audio (`modules/audio/`):** `BioAcousticSynth` zero-asset `AudioStreamGenerator` foley responding to `GameEventBus`.

## Quickstart in Godot 4.7.2
1. Unzip and import `project.godot` in **Godot 4.7.2-stable**.
2. Press **F5** to launch the lobby, create a world (*Darwinian Crucible* or *Sanctuary*), and play the vertical slice (`WASD`, `Space` Sprint, `C` Social Call, `F` Bio-Flash).
3. Open `modules/biomes/test_biomes.tscn` or `modules/interactions/test_interactions.tscn` (press **F6**) to QA each specialist module in isolation.
