# LUCA prioritized backlog

| Priority | Track | Next independently actionable work |
| --- | --- | --- |
| P0 | Integration | [PR #8](https://github.com/scorputer/3DGame/pull/8) is merged and passed integrated QA. Preserve the divergent godot472 branch and PR #6; audit completed Dec 9. Keep current saves, touch and wildlife. Consider only isolated ports, starting with creator-geometry QA; no wholesale replacement. |
| P0 | Simulation core | Deterministic ticks, replay and versioned snapshots landed in [PR #9](https://github.com/scorputer/3DGame/pull/9). Define and test cross-scale contracts before connecting to live saves or spawning gameplay entities. |
| P0 | Discovery route QA | [PR #10](https://github.com/scorputer/3DGame/pull/10) added bounded scene waits and logs. The original run passed on retry; investigate only if the failure recurs. The original cause is not established. |
| P0 | Release evidence | Combined preview source ZIP has an exact commit, checksum, clean import and launch evidence. Automate a standalone Windows export and launch smoke; 1.0.17 provenance remains unverified. |
| P1 | Environment module | Expand the first seeded environment rules with clearer inputs and range tests. Keep a naturally unsuitable fixture. |
| P1 | Life module | Habitat competition fixture locally demonstrates contrasting winners and finite food. Verify full CI, then expose a small optional preview; avoid fixed skeleton tiers. |
| P1 | Social and space module | State-driven gates are merged. The merged timeline explains stalls using the same requirements that drive growth. Keep progress dependent on conditions, not elapsed ticks. |
| P1 | Playable prototype | The optional scenario timeline is merged. Rendered navigation passed. Offer the versioned Godot source playtest; do not call it a standalone release. |
| P1 | QA and distribution | Pass the existing game gates plus the exact candidate's isolated/integrated checks. Publish changelog, SHA, artifact checksum, launch evidence, and device limitations. |

Defer detailed culture/language, calibrated cosmology and chemistry, networked simulation, and high-fidelity procedural galaxies until the first slice is repeatable and playable.

## Separate creative track

- [The Echo, cinematic and audience QA](https://github.com/scorputer/3DGame/issues/11): compare two 2D animatics first. Prototype an optional seated 360° scene only after that; look freely while paused and replay a short deterministic clip, not the entire simulation. This does not gate the December playable milestone.
- Origins: show multiple plausible beginnings, including RNA-world-inspired heredity, without presenting a particular origin setting as fact. LUCA is a shared ancestor, not the first life.
