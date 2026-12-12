# LUCA: Genesis to Cosmos — Godot 4.7.2

Modular parallel-track vertical slice for **Godot 4.7.2-stable**, uniting 6 decoupled specialist modules over a typed `GameEventBus`.

## Modular Architecture (`v1.0.2-alpha`)
- **Shared Backbone:** `scripts/core/game_event_bus.gd` (`GameEventBus` Autoload), `resources/biomes/biome_profile.gd`, `resources/creature/creature_dna.gd`, and `resources/ecology/ecology_ruleset.gd`.
- **Track 2 · Biome Creator (`modules/biomes/`):** `DevonianTidalShore` sloped heightmap coastline, `tidal_water.gdshader` animated water surface, `MultiMeshInstance3D` instanced *Cooksonia* flora, stromatolite domes, and standalone `test_biomes.tscn` QA harness.
- **Track 3 · Game Interactions (`modules/interactions/`):** `HydrothermalGeyser` slingshot state machine, `NutrientSpore` foraging loop, `AICreatureAgent` emergent ecology AI (adapts to *Darwinian Crucible* vs. *Sanctuary*), and standalone `test_interactions.tscn` QA harness.
- **Track 5 · UX & Onboarding (`modules/ux/`):** `DiegeticHUD` event-driven 60-second action-gated quest tracker.
- **Track 6 · Procedural Audio (`modules/audio/`):** `BioAcousticSynth` zero-asset `AudioStreamGenerator` foley responding to `GameEventBus`.

## Quickstart in Godot 4.7.2
1. Unzip and import `project.godot` in **Godot 4.7.2-stable**.
2. Press **F5** to launch the lobby, create a world (*Darwinian Crucible* or *Sanctuary*), and play the vertical slice (`WASD`, `Space` Sprint, `C` Call mate or greet when budding, `F` Bio-Flash).
3. Open `modules/biomes/test_biomes.tscn` or `modules/interactions/test_interactions.tscn` (press **F6**) to QA each specialist module in isolation.

### Android editor

Run `python3 tools/package_android_editor.py LUCA-Android.zip` in a checkout to package the committed game. The ZIP contains project.godot at the root with Compatibility rendering selected, all game scripts and assets, and no desktop import cache. Extract into a fresh folder, select **Import** in the Android editor, open **project.godot**, wait for the first import and press **Play** in landscape orientation.

## Try a body plan

Open the free Creature Lab from the lobby. Under **Try a body plan**, pick **Tide snail**, **Octopus**, **Moon jelly** or **Sea star**. Switch between drafts freely during this Lab visit. **Return to my creature** restores your original draft. Save the design you want to keep before leaving. The examples stay out of Discovery to preserve lineage costs and unlocks.

- **Preview swim** animates the draft. Touch the creature to pause and sculpt.
- Open **Shells** and try a spiral, dome, mosaic, conch, scallop or limpet cap. Compare armor, thrust and energy use. Choose **Defense** for smaller plates and spines.
- **Tentacles** has six flexible options, including a sucker-lined arm and a cluster of fine trails. Drag one onto the body. Mirror pairs share an edit.
- **Sea star** starts with five rays. Adjust the two sliders for 3–9 arms and reach. Attach parts on the center or on an arm. **Moon jelly** uses a pulsing bell. These two radial plans use surface controls in place of spine handles.

## Early Ocean

Choose **Early Ocean** in the lobby and press **Play or Resume Discovery (Solo)**.
A new name starts a seeded, fully submerged basin. A saved name resumes its
original habitat. The Lab preview also uses the selected starting habitat.
Choose **Devonian Shore** for the amphibious terrain.

The hatchling starts in a current that leads through a small feeding patch.
WASD or a one-finger drag steers. Desktop controls work in both habitats.

- **Left-drag** in the world to move. Release to coast.
- **Left-click your creature** to show mint brackets, then **right-click the
  seabed or shore** to travel to the gold marker. Right-click again to redirect.
  The creature keeps its swimming depth and slows on approach. Orders limit
  the current to half of swim speed so even a hatchling can make headway.
  Full drift resumes on arrival. The creature looks for a short detour on
  either side of a rock. If both sides are blocked, it stops and stays
  selected. Right-click a closer waypoint to guide it through tighter spaces.
- **WASD or left-drag** takes over while keeping the creature selected.
  **Esc** or a click on empty ground cancels the order and clears selection.
- **Right-click with nothing selected** to steer from behind the creature.
  Move the mouse to turn and hold the left button to travel. **W/S** moves
  forward/backward and **A/D** strafes. Keys combine for diagonal movement.
  **Esc** or another right-click releases the cursor. Scroll to zoom.

Hold **R** or **V**, or the on-screen arrows,
to rise or descend. Collecting food increases physical size, swimming speed and
resistance to drift. **Save World** stores growth and depth along with position
and DNA. Swim away from the opening to find more seafloor, food and foragers.
The basin's rounded basalt outcrops and fine sediment are an early-ocean art
direction. Growth and current response use gameplay scales.

### Finding a swimmer and reading its pace

Two wild foragers feed within sight of a fresh ocean hatch. In an existing
ocean, tap **Greet**. A pale ripple follows the closest animal
that answers. At the edge of the view, a chevron points toward it. The
respondent swims toward you. A frightened or courting animal can decline.
The blue-white ring on the thermal sense dial still indicates your home vent.

Ordinary swimming is measured through the water in torso lengths per second.
A default adult cruises near 0.9 lengths/s. A hatchling travels less distance
per stroke and the current carries it farther. Steering rotates the body into
a turn. Hold **Space** while swimming for an ATP-funded sprint.

Modern plankton provide a scale reference. Nielsen and Kiørboe observed
0.6–11 body lengths/s across the dinoflagellates they filmed. Van Duren and
Videler measured 2–6 mm/s during foraging and peaks of 80 mm/s during escape
in a copepod. The game's cruise, turn rate and burst duration are playtest
choices for its fictional body plans. [Dinoflagellate measurements](https://pmc.ncbi.nlm.nih.gov/articles/PMC4579469/).
[Copepod measurements](https://doi.org/10.1242/jeb.00079).

### Thermal pits and ocean encounters

In the **Creature Lab**, open **Senses**, select **Thermal pit**, and tap the body.
In the ocean, an amber arc strengthens as you near a vent. The hollow pale bead
points back to your original ocean vent field, even if you fitted the organ
after drifting away. It moves to the center when you reach the familiar chimney. The original field and the more widely
spaced chimneys farther out retain their locations when you return.

In **Co-Evolutionary Web** and **Darwinian Crucible**, look for a plated hunter
turning toward a nearby swimmer and the forager breaking away. **Sanctuary**
is the quieter habitat for watching families. Use **Greet** near a forager. Give it time to finish its response before calling again. On a later
visit, a familiar animal swims up to greet you.

Watch a food patch. Two well-fed wild foragers can approach and circle before
a smaller swimmer appears. The filter-mouthed budding lineage can produce a
young after three meals on its own. Young feed to grow. **Save World** keeps
these individuals, their inherited DNA, and their memories. The player currently
observes these wild births. Scroll or pinch to see small animals up close.

## Automated QA

Run `python tools/verify_qa.py` from the project directory with Godot 4.7.2 on
your PATH, or set `GODOT_BIN` to its executable. On Windows, the existing
`tools/verify_all.ps1` entry point runs the same checks. The visual tests need
a display. GitHub Actions supplies one through Xvfb and uses Mesa software rendering.

The runner checks project references, imports resources, runs the headless tests,
launches the configured main scene, then exercises the creator and biome scenes.
Each run prints a fresh evidence directory. On a pull request targeting
`godot472`, open the **Godot 4.7.2 regression and visual QA** run and download
**godot-qa-evidence** for the stage logs, the before/after skin selection and
the biome views. The process exits with code 1 for a failed check or missing capture.

On a touchscreen, spread two fingers over the creature preview or world to zoom
in and pinch them together to zoom out. In the world, drag one finger across
the play area and hold to walk. Lift to stop. A second finger switches from
walking to zooming. Lift both fingers to start walking again.

The mobile-touch regression scene sends indexed touch and drag events through
Godot input, checks the active camera's projection and measures the spawned
player's movement. Run it alone after importing the project with
`godot --headless --fixed-fps 60 res://tests/mobile_touch.tscn`.

In the creator, select a pictured category, then a part. Drag it to the torso
or tap the tile and then an open spot. The inspector shows per-part EP cost,
added ATP per second of sprinting under the world's rules, and biomechanical
modifiers. Mirror new placements applies to every part option. It creates two
linked parts off-center or one on the midline. Existing pairs stay linked when
the toggle changes. Double-click, double-tap, or hold a placed part to show its
outline. Drag inside to move the socket. Grab a mint arrow and pull outward to
stretch one axis or inward to shrink it. A corner changes two axes together.
Grab the gold circular arrow and sweep around the center dot to twist the part.
Its inspector also has six axis sliders and a reset. The finger on the handle
owns that edit. The camera stays still when a second finger lands and after
you lift. Start a pinch on open stage to zoom while keeping your selection.

Tap bare torso skin or choose **Sculpt torso** to reveal the spine. Drag a dot
to bend the body in the current viewing plane. Pull the selected section's gold
arrow out or in to change its thickness. **Side view** separates the dots in
profile. Orbit to bend from another angle, or use the inspector arrows to select
closely spaced segments. **Reset segment** restores only the selected section.
Tap empty space to clear the selection. Undo removes the last placement together with
its mirror. Use Camera zoom if your device does not deliver pinch gestures.
New DNA stores surface coordinates, so changing spine joint count, girth or
skin retains the placement. The Lab holds the creature still for precise placement. In the world, legs alternate between planted and swinging phases, fins stroke in water, and skin-covered parts inherit the torso texture.


### Meeting and mating

Tap **Greet** to invite a different species. The first close meeting with each
swimmer earns **6 EP** once per lineage in that world. A friendly forager
remembers you. A close-up and banner show the result. Pinch or scroll to
return to your camera. When a donor has a new pigment, the two of you
exchange markings. Choose a collected swatch in **Skin → Exchanged pigments**.
A paddle carrier can also teach that specialization in Discovery.

Tap **Call mate** or press **C**. A related adult with the same body plan
answers when available. Once **Mate** appears, tap it and stay close for
0.7 seconds. For asexual reproduction, select **Bud alone** when starting a
new Discovery world or **Budding** in the Free Play Creator. **Bud** then
takes 0.55 seconds and needs no partner. **C** greets other swimmers in this mode.

**An offspring has arrived!** announces a saved visit. The Creator opens
automatically. Watch the cells divide and your inherited body emerge, or tap
to edit immediately. A paired child inherits the other parent's glow and
both parental hashes. A bud records one parent. **Hatch** continues play as
your customized youngster. **Return to world** keeps the parent and the visit,
discarding any draft edits. Select **Evolution Lab** to try again.

In Discovery, **Hatch** shows upgrade costs and available EP. Each added
part costs its listed price, including each member of a mirrored pair.
A more expensive skin costs the difference. Reshaping and recoloring
are free. Free Play edits cost no EP and its regular Lab is always available.

### Family traits

The family panel appears beside the offspring when the parts grid shows its
categories. Tap the swatches below each parent to choose body pigment,
markings, glow, girth, star reach, shell pattern or tentacle length. Only
different, compatible traits appear. Switching traits costs no EP. Parts,
mounts and symmetry stay on the player's original body plan.

One alternative per trait can skip a generation. A third column appears
when a grandparent contributed a trait neither adult displays. The initial
mix is saved at conception. Leaving the editor and returning restores that
same mix. A bud copies a single parent.

When neither adult has an adaptation, each birth has a one-in-five chance
of a new one. Keep or decline it before hatching. Streamlined increases
swimming speed by 10%, Endurance lowers sprint ATP costs by 15%, and
Moisture seal reduces water loss on land by 25%. A retained adaptation
passes to the next child. Effects never stack.

### Wildlife and gentle chases

Look for jellies, shelled grazers, tentacled scouts, sea stars and orange
Ember darts. A world's seed determines which visitors you meet as you travel.
In Balanced and Darwinian worlds, a predator can give chase. In Free Play
Sanctuary, enable **Chases** to try this. Swim away at ordinary speed or change
depth. Only one pursues you at a time. It breaks off after 3.6 seconds at most
or one harmless bump, with at least ten seconds before another pursuit.

**Music** switches on *First Waters*, a looping ambient score. The setting
carries between the Lab and the world. Calls, replies and exchange chimes play
independently of music.

### Discovery

Choose **Play or Resume Discovery (Solo)** in the lobby. The world name selects
the save. Twelve cumulative seconds of active swimming open the paddle fin in
**Movement** for that lineage in that world. Walking and passive drifting do
not count. Skin changes, renaming and further sculpting retain the discovery.
Wild shelf paddlers already carry the fin. Swim alongside a visible paddler
in the same direction for three cumulative seconds, or observe it eating a
spore and eat a spore yourself within 30 seconds. In worlds with predation,
press **E** or tap **Feed** within biting distance of a carrier to acquire
its fin through dietary DNA. The discovery opens the part for that lineage.
Fit it in the Lab. The paddle fin trades extra thrust for greater drag and sprint energy use.
The lobby's regular Creature Lab has every part available for experimentation.

The **Skin** square opens pictured texture samples. Choose **Body**, **Markings**
or **Glow**, then use a swatch or **Custom color**. Custom pigments carry over to
other textures and portable DNA. The Chief Scientist in **Creature totals**
compares your current grip and drying resistance with the requirements for life on land.

**Mouths** shows efficiency for spores and animal tissue. A Filter Mouth
extracts 100% and 15%, respectively. A Serrated Mandible extracts 50% and
95%. A creature with both uses its most efficient mouth for each food. A
creature without a fitted mouth uses its basic 75% and 25% ratings. Efficiency
determines the EP gained from the meal.

### Shoreline encounter

In Sanctuary, two foragers feed near the central vent. Its bubbles narrow and
its rumble rises before an eruption. A stationary creature with planted legs
can brace. Swimming or moving into the column catches the current. Skip the
guide to experience the encounter through sound and motion.

An individual must sense the warning and be launched to learn firsthand.
Another can learn by seeing an experienced animal retreat and then seeing
the same vent erupt. Rock geometry blocks sight. Save World preserves the
individuals, their positions and their vent memories in this world.

Run `tools/shoreline_replay.tscn` for a repeatable turn and water entry, or
`tools/vent_replay.tscn` for a twenty-second observation of the shelf.
The QA workflow records both clips and exercises the scene with sound muted,
obstructed sight, bracing, launch, save/load, and different limb sizes.
