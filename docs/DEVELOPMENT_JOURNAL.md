# LUCA development journal

Record one dated entry per work batch. Label evidence **Verified**, **Unverified**, or **Planned** and link the commit, CI run or playable artifact. Never equate a passing synthetic gesture test with a physical-device playtest.

## 2026-12-05 — Integration and multiscale baseline

- **Verified:** [integration PR #8](https://github.com/scorputer/3DGame/pull/8) brings the existing gameplay line from `qa/shoreline-encounter` at `c0922ea` into the then-current main at `68442a5`. The [previous QA run](https://github.com/scorputer/3DGame/actions/runs/46796098031) passed on a different base. Track the [fresh integrated QA run](https://github.com/scorputer/3DGame/actions/runs/47557062567) for PR #8.
- **Verified:** [divergent PR #6](https://github.com/scorputer/3DGame/pull/6) replaces parts of setup/persistence and gameplay rather than simply adding features. Retain its branch; decide feature-by-feature.
- **Verified locally:** the additive ten-scale scaffold passes 15 checks in Godot 4.7.2: deterministic replay, snapshot restore, rejected invalid state, and downstream blocking when chemistry is unavailable. It is not wired into current gameplay. The same check is now wired into the regression runner for this candidate.
- **Unverified:** equivalence of the owner-reported 1.0.17 download to any GitHub SHA; physical-phone gestures; production readiness of any scale module. A new playable milestone has not been published.
- **Next:** get fresh integrated GitHub QA; split physical-environment and living-systems prototypes at the same contract; keep the current gameplay path unchanged.

Local scaffold check: `godot --headless --path . --script tests/test_multiscale_simulation.gd`.
