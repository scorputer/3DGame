# LUCA prioritized backlog

| Priority | Track | Next independently actionable work |
| --- | --- | --- |
| P0 | Integration | [PR #8](https://github.com/scorputer/3DGame/pull/8) is merged and passed integrated QA. Preserve the divergent godot472 branch and PR #6; audit the joystick, import/save, AI, and cleanup changes one by one rather than wholesale replacement. |
| P0 | Simulation core | Deterministic ticks, replay and versioned snapshots landed in [PR #9](https://github.com/scorputer/3DGame/pull/9). Define and test cross-scale contracts before connecting to live saves or spawning gameplay entities. |
| P0 | Discovery route QA | Investigate the intermittent [CI timeout](https://github.com/scorputer/3DGame/actions/runs/47560838630). Record the failed transition and seed instead of waiting for the job timeout. Do not claim that the underlying cause is resolved until reproduced or verified. |
| P0 | Release evidence | Trace artifact versions to commits, builds and platform; keep the reported 1.0.17 package unverified until available. Do not reuse ambiguous numbers. |
| P1 | Environment module | Generate coarse cosmology, star/planet properties and chemistry suitability from discrete seeded state. Include a failed suitability case. |
| P1 | Life module | Let biology, ecological population changes, and learned behavior respond to upstream state. Cap resource use and maintain separate regression fixtures. |
| P1 | Social and space module | Add minimal group formation, civilization and exploration gates driven by state, not date or an automatic stage treadmill. |
| P1 | Playable prototype | Add an optional timeline/inspection entry with an obvious exit. No change to existing controls or default startup. |
| P1 | QA and distribution | Pass the existing game gates plus the exact candidate's isolated/integrated checks. Publish changelog, SHA, artifact checksum, launch evidence, and device limitations. |

Defer detailed culture/language, calibrated cosmology and chemistry, networked simulation, and high-fidelity procedural galaxies until the first slice is repeatable and playable.
