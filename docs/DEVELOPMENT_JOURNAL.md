# LUCA development journal

Record one dated entry per work batch. Label evidence **Verified**, **Unverified**, or **Planned** and link the commit, CI run or playable artifact. Never equate a passing synthetic gesture test with a physical-device playtest.

## 2026-12-05 — Integration and multiscale baseline

- **Verified:** [integration PR #8](https://github.com/scorputer/3DGame/pull/8) brings the existing gameplay line from `qa/shoreline-encounter` at `c0922ea` into the then-current main at `68442a5`. The [previous QA run](https://github.com/scorputer/3DGame/actions/runs/46796098031) passed on a different base. Track the [fresh integrated QA run](https://github.com/scorputer/3DGame/actions/runs/47557062567) for PR #8.
- **Verified:** [divergent PR #6](https://github.com/scorputer/3DGame/pull/6) replaces parts of setup/persistence and gameplay rather than simply adding features. Retain its branch; decide feature-by-feature.
- **Verified locally:** the additive ten-scale scaffold passes 15 checks in Godot 4.7.2: deterministic replay, snapshot restore, rejected invalid state, and downstream blocking when chemistry is unavailable. It is not wired into current gameplay. The same check is now wired into the regression runner for this candidate.
- **Unverified:** equivalence of the owner-reported 1.0.17 download to any GitHub SHA; physical-phone gestures; production readiness of any scale module. A new playable milestone has not been published.
- **Next:** get fresh integrated GitHub QA; split physical-environment and living-systems prototypes at the same contract; keep the current gameplay path unchanged.

Local scaffold check: `godot --headless --path . --script tests/test_multiscale_simulation.gd`.

### Integration outcome

- **Verified:** [fresh PR #8 gameplay, visual and replay QA passed](https://github.com/scorputer/3DGame/actions/runs/47557062567) on the integration test merge `6490ea2` with head `c0922ea` and base `68442a5`. PR #8 was then merged to `main` as [`4476b45`](https://github.com/scorputer/3DGame/commit/4476b452c55f9ea65482946519f4160c342d235e). The divergent `godot472` branch and its PR remain intact.
- **Verified locally on the scaffold candidate:** project import, 180-file static validation, normal startup, 42 baseline unit tests, mobile touch, 15 Discovery route checks, 26 editor gesture checks, and 15 multiscale checks. Full CI for this scaffold is separate from PR #8.

### Scaffold merge

- **Verified:** [PR #9](https://github.com/scorputer/3DGame/pull/9) passed [full Godot QA #36](https://github.com/scorputer/3DGame/actions/runs/47558345299) on the exact test merge `4823664` (`3f820f6` into `4476b45`). The multiscale gate reported 15 passed, 0 failed, and the regression, replay and evidence steps succeeded. Merged to `main` as [`0281054`](https://github.com/scorputer/3DGame/commit/0281054f9d099c878d0e087f35a1086bb685fa12).
- **Next:** advance environment and living-systems modules independently under the scaffold. No new playable mode or physical-phone verification is claimed.
