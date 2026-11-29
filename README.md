# LUCA: Genesis to Cosmos (v1.0.15 — Complete Godot 4.7.2 Distribution)

Standalone 3D Creature Sculpting Lab, procedural PBR skin shader suite (5 archetypes including Plumed Feathers), stretched-skin joint sleeves, biome-aware aquatic/terrestrial procedural gait, Devonian shoreline world, and automated 4-stage QA/CI suite.

## Quick Start (Windows / PowerShell)
1. Extract this archive into a clean folder (or over your `3DGame` repo).
2. Ensure Godot 4.7.2 is available as `godot` in `PATH` or set `$env:GODOT_BIN`.
3. Run the 4-stage verification gate:
   ```powershell
   powershell -ExecutionPolicy Bypass -File tools/verify_all.ps1
   ```
4. Open `project.godot` in Godot 4.7.2 and press **F5** to launch the Lobby -> Sculpting Lab -> Devonian Shoreline World.
