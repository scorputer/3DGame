# LUCA: Genesis to Cosmos roadmap

**December 31, 2026 target:** a playable, rudimentary multiscale prototype, not a scientifically calibrated universe or a finished civilization game. One deterministic run should trace a causal path from cosmology through stellar systems, planets, chemistry, biology, ecology, cognition, societies, civilizations, and cosmic exploration. Preserve Discovery and Free Play. Keep the simulation opt-in until it earns integration.

| Target | Deliverable |
| --- | --- |
| Dec 5–8 | [PR #8](https://github.com/scorputer/3DGame/pull/8) and the [seeded simulation scaffold](https://github.com/scorputer/3DGame/pull/9) are merged. Remaining: audit unique changes on the divergent godot472 branch. |
| Dec 9–15 | Advance independent environment (cosmology, stars, planets, chemistry) and life (biology, ecology, cognition) modules to the common contract. |
| Dec 16–22 | Connect both tracks; add state-driven societies, civilizations, and exploration. Expose a readable, lightweight timeline in an opt-in prototype. |
| Dec 23–27 | Exercise deterministic replay, persistence, mobile smoke tests, bounded performance, and unchanged existing gameplay. |
| Dec 28–31 | Fix blockers and publish a versioned playable candidate with a changelog, commit, platform, and fresh QA evidence. |

## Acceptance

- The same seed, inputs and schema reproduce the same milestone sequence. A different input can change downstream outcomes, and a blocked prerequisite stops dependent transitions. Passage of time alone does not unlock all scales.
- The game still starts and preserves touch/pinch, stable part manipulation, Discovery courtship and hatching, save compatibility, and ocean/shoreline behavior.
- Choose mobile-friendly simulation bounds. Distinguish automated gestures and viewport checks from physical-phone playtesting.
- Use separate branches for independent modules; land only tested, small changes. The first kernel's signals are ordinal fixtures, not calibrated metrics or proof of emergent gameplay.
