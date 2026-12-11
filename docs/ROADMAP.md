# LUCA: Genesis to Cosmos roadmap

**December 31, 2026 target:** a playable, rudimentary multiscale prototype, not a scientifically calibrated universe or a finished civilization game. One deterministic run should trace a causal path from cosmology through stellar systems, planets, chemistry, biology, ecology, cognition, societies, civilizations, and cosmic exploration. Preserve Discovery and Free Play. Keep the simulation opt-in until it earns integration.

| Target | Deliverable |
| --- | --- |
| Dec 5–8 | [PR #8](https://github.com/scorputer/3DGame/pull/8) and the [seeded simulation scaffold](https://github.com/scorputer/3DGame/pull/9) are merged. Audit complete: preserve main saves, input, wildlife and QA. |
| Dec 9–15 | [Environment and living-systems rules](https://github.com/scorputer/3DGame/pull/12) landed early with full QA. [Seeded habitat competition](https://github.com/scorputer/3DGame/pull/17) also passed exact-main QA. The [optional Habitat Sandbox](https://github.com/scorputer/3DGame/pull/19) is playable from the lobby without touching saves. |
| Dec 16–22 | Landed early: societies, civilizations, exploration, and an opt-in timeline that explains distinct outcomes. A source ZIP and standalone Windows x64 playtest are verified. The [Sandbox Windows build](https://github.com/scorputer/3DGame/actions/runs/48725627375) loaded the ordinary lobby and captured a frame using the hosted Compatibility renderer. Physical-device checks are pending. |
| Dec 23–27 | Exercise deterministic replay, persistence, mobile smoke tests, bounded performance, and unchanged existing gameplay. |
| Dec 28–31 | Fix blockers and publish a versioned playable candidate with a changelog, commit, platform, and fresh QA evidence. |

## Acceptance

- The same seed, inputs and schema reproduce the same milestone sequence. A different input can change downstream outcomes, and a blocked prerequisite stops dependent transitions. Passage of time alone does not unlock all scales.
- The game still starts and preserves touch/pinch, stable part manipulation, Discovery courtship and hatching, save compatibility, and ocean/shoreline behavior.
- Choose mobile-friendly simulation bounds. Distinguish automated gestures and viewport checks from physical-phone playtesting.
- Use separate branches for independent modules; land only tested, small changes. The first kernel's signals are ordinal fixtures, not calibrated metrics or proof of emergent gameplay.
