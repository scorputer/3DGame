# LUCA prioritized backlog

| Priority | Track | Next independently actionable work |
| --- | --- | --- |
| P0 | Integration | [PR #8](https://github.com/scorputer/3DGame/pull/8) is merged and passed integrated QA. Preserve the divergent godot472 branch and PR #6; audit the joystick, import/save, AI, and cleanup changes one by one rather than wholesale replacement. |
| P0 | Simulation core | Deterministic ticks, replay and versioned snapshots landed in [PR #9](https://github.com/scorputer/3DGame/pull/9). Define and test cross-scale contracts before connecting to live saves or spawning gameplay entities. |
| P0 | Discovery route QA | [PR #10](https://github.com/scorputer/3DGame/pull/10) added bounded scene waits and logs. The original run passed on retry; investigate only if the failure recurs. The original cause is not established. |
| P0 | Release evidence | Trace artifact versions to commits, builds and platform; keep the reported 1.0.17 package unverified until available. Do not reuse ambiguous numbers. |
| P1 | Environment module | Expand the first seeded environment rules with clearer inputs and range tests. Keep a naturally unsuitable fixture. |
| P1 | Life module | Build on the first habitat fit rules with competing populations and resources. Test that different body plans can do better in open water vs sheltered reef; avoid fixed skeleton tiers. |
| P1 | Social and space module | Add minimal group formation, civilization and exploration gates driven by state, not date or an automatic stage treadmill. |
| P1 | Playable prototype | Add an optional timeline/inspection entry with an obvious exit. No change to existing controls or default startup. |
| P1 | QA and distribution | Pass the existing game gates plus the exact candidate's isolated/integrated checks. Publish changelog, SHA, artifact checksum, launch evidence, and device limitations. |

Defer detailed culture/language, calibrated cosmology and chemistry, networked simulation, and high-fidelity procedural galaxies until the first slice is repeatable and playable.

## Separate creative track

- [The Echo, cinematic and audience QA](https://github.com/scorputer/3DGame/issues/11): compare two 2D animatics first. Prototype an optional seated 360° scene only after that; look freely while paused and replay a short deterministic clip, not the entire simulation. This does not gate the December playable milestone.
- Origins: show multiple plausible beginnings, including RNA-world-inspired heredity, without presenting a particular origin setting as fact. LUCA is a shared ancestor, not the first life.
