# LUCA prioritized backlog

| Priority | Track | Next independently actionable work |
| --- | --- | --- |
| P0 | Integration | [PR #8](https://github.com/scorputer/3DGame/pull/8) is merged and passed integrated QA. Preserve the divergent godot472 branch and PR #6; audit completed Dec 9. Keep current saves, touch and wildlife. Consider only isolated ports, starting with creator-geometry QA; no wholesale replacement. |
| P0 | Simulation core | Deterministic ticks, replay and versioned snapshots landed in [PR #9](https://github.com/scorputer/3DGame/pull/9). Define and test cross-scale contracts before connecting to live saves or spawning gameplay entities. |
| P0 | Discovery route QA | [PR #10](https://github.com/scorputer/3DGame/pull/10) added bounded scene waits and logs. The original run passed on retry; investigate only if the failure recurs. The original cause is not established. |
| P0 | Release evidence | Standalone Windows x64 playtest export and native headless launch passed. The refreshed ZIP passed hosted Compatibility-rendered lobby capture; check device graphics, audio and mouse feel in a hands-on playtest. 1.0.17 provenance remains unverified. |
| P1 | Environment module | Expand the first seeded environment rules with clearer inputs and range tests. Keep a naturally unsuitable fixture. |
| P1 | Life module | [Habitat competition](https://github.com/scorputer/3DGame/actions/runs/48369608305) passed full QA. [Habitat Sandbox](https://github.com/scorputer/3DGame/pull/19) exposes tradeoffs without claiming world history. Next, prototype a bounded predator-pressure challenge where habitat, size and an explicit trait budget change which strategy wins. |
| P1 | Social and space module | State-driven gates are merged. The merged timeline explains stalls using the same requirements that drive growth. Keep progress dependent on conditions, not elapsed ticks. |
| P1 | Playable prototype | Optional timeline and standalone Windows x64 playtest verified; neither implies a formal GitHub Release. Keep Discovery, Free Play and saves separate. |
| P1 | QA and distribution | Pass the existing game gates plus the exact candidate's isolated/integrated checks. Publish changelog, SHA, artifact checksum, launch evidence, and device limitations. |

Defer detailed culture/language, calibrated cosmology and chemistry, networked simulation, and high-fidelity procedural galaxies until the first slice is repeatable and playable.

## Separate creative track

- [The Echo, cinematic and audience QA](https://github.com/scorputer/3DGame/issues/11): compare two 2D animatics first. Prototype an optional seated 360° scene only after that; look freely while paused and replay a short deterministic clip, not the entire simulation. This does not gate the December playable milestone.
- Origins: show multiple plausible beginnings, including RNA-world-inspired heredity, without presenting a particular origin setting as fact. LUCA is a shared ancestor, not the first life.
