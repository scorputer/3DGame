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

## 2026-12-06 — Discovery route QA

- **Verified:** the scaffold merge passed [post-merge QA #37](https://github.com/scorputer/3DGame/actions/runs/47560819996). [Run #38](https://github.com/scorputer/3DGame/actions/runs/47560838630) on a journal-only commit hit the 240-second timeout in the Discovery route; the artifact had no transition or seed details. The multiscale, simulated touch, editor gesture and replay checks still passed.
- **Change:** the Discovery route test logs its reproducible fixture and world seeds, uses a bounded wait for each expected scene, and reports the failed step instead of silently waiting for a transition that did not occur. The default fixture can be overridden with `LUCA_DISCOVERY_TEST_SEED` for exploratory runs. No gameplay scripts changed.
- **Unverified:** the underlying cause of run #38 is unknown. A successful retry does not explain the timed-out run; no physical-device verification or playable release is implied.
- **Local QA:** the default fixture and exploratory fixtures 123, 456, 789 and 42 each passed all 15 assertions. Fixture 42 required a longer local budget; progress tracing showed the swim still advancing. A separate negative check suppressed the lobby action and exited with status 1 and the named failed transition.

- **Verified in GitHub:** [run #38](https://github.com/scorputer/3DGame/actions/runs/47560838630) passed on retry; [run #39](https://github.com/scorputer/3DGame/actions/runs/47616756535) passed for the exact PR #10 merge candidate, including all 15 Discovery assertions. [PR #10](https://github.com/scorputer/3DGame/pull/10) is merged. The original cause remains unknown.

## 2026-12-06 — Environment and living-systems candidate

- **Verified locally with Godot 4.7.2:** 14 environment, 17 living-systems, and 27 integrated checks passed. One seed advances from cosmology through all ten scales; another forms stars and planets but never reaches chemistry suitability or biology. The same trait score reverses across wet/dry playtest fixtures. This is a habitat check, not a full predator or population model.
- The two modules only read the prior tick. Snapshot schema v2 rejects v1 simulation fixtures rather than changing their replay silently. The game uses neither schema for live saves; existing gameplay and controls are untouched.
- **Unverified:** a physical-phone playtest and a player-facing simulation build. Societies, civilizations, and exploration still use placeholder rules.
- **Next:** turn those three signals into state-driven gates, then put the resulting history in a lightweight, optional timeline. The cinematic research is tracked in [The Echo brief](https://github.com/scorputer/3DGame/issues/11) separately.

### Environment and living-systems merge and ZIP rehearsal

- **Verified:** [PR #12](https://github.com/scorputer/3DGame/pull/12) passed [full QA #41](https://github.com/scorputer/3DGame/actions/runs/47676011654) on the exact test merge `cc012ac`. Main merge `085fa47` then passed [post-merge QA #42](https://github.com/scorputer/3DGame/actions/runs/47683168906).
- **Verified internally:** a source project ZIP from `085fa47` passed archive integrity, a clean import and normal headless startup on Linux x86-64 with Godot 4.7.2, plus 15 Discovery and 27 simulation assertions from the extracted ZIP. Size: 5,091,250 bytes; SHA-256: `5113b928b51b83e425c5f1ff2762240817ca631a1f3257af8b9fadb4b46d5ada`.
- **Unverified:** Windows/Android standalone exports, rendered launch of the rehearsal archive, and physical devices. This was not a published build.

## 2026-12-07 — State-driven progression and timeline candidate

- **Implemented in the candidate:** ecology and cognition permit society; additional environmental support gates civilization and exploration. The rules read the prior tick, not a date. The milestone scores are authored game rules, not scientific predictions. Snapshot v3 rejects older simulation fixtures; existing player saves are separate.
- **Verified locally:** Godot 4.7.2 passed 22 society/exploration assertions, 28 integrated assertions, 23 narrow-viewport and timeline assertions, and six lobby-route assertions. Three scenarios give different outcomes: stalled chemistry (0), a planet-bound civilization (1), and exploration (42).
- **Player path:** open **Explore Simulation Timeline (Preview)** from the existing lobby. Choose a seed, step or advance in batches, and return to the lobby without changing the active world or player DNA. This is an inspection prototype, not a new creature campaign.
- **Pending:** full GitHub visual/replay QA, device testing, and a versioned shareable build. Next, explain the blockers in the timeline and package the verified preview for a playtest.

### Timeline merge and clearer stalls

- **Verified:** [PR #13](https://github.com/scorputer/3DGame/pull/13) passed [full QA #43](https://github.com/scorputer/3DGame/actions/runs/47869062303) on test merge `6d3f8a0`. Main `2efe594` passed [post-merge QA #44](https://github.com/scorputer/3DGame/actions/runs/47884208843), including movement replay comparison and evidence upload.
- **Verified locally in the next candidate:** the timeline reads the same gates used by the simulation. Seed 0 reports its chemistry requirement (18 of 28 planet suitability); seed 1 reports its exploration requirement (73 of 78). Seed 42 still first reaches exploration on tick 43. Neutral seed labels leave the ending for the player to discover.
- **QA:** 29 integrated, 28 timeline, and six lobby pointer-route assertions passed locally. Added a separate rendered pointer-route gate and image capture to GitHub QA; [QA #45](https://github.com/scorputer/3DGame/actions/runs/47888921163) passed against `2efe594`, including seven rendered lobby checks. The updated candidate must pass both input gates against the newer main before integration. No device checks or public build yet.

## 2026-12-08 — Desktop mouse steering

- **Merged and verified:** [PR #15](https://github.com/scorputer/3DGame/pull/15) passed [candidate QA #46](https://github.com/scorputer/3DGame/actions/runs/47961694459). Main `c18e999` passed [post-merge QA #47](https://github.com/scorputer/3DGame/actions/runs/47974029947), including 15 desktop checks, simulated touch, Discovery, and movement replays.
- Right-click in the world to steer with the mouse. W/S move forward and backward, and A/D strafe; keys combine. Escape, a second right-click, or focus loss releases the mouse. Physical Windows and phone playtests and a new downloadable build are pending.

### Timeline explanations and first combined playtest ZIP

- **Verified:** [combined QA #48](https://github.com/scorputer/3DGame/actions/runs/48000093359) passed on test merge `d14a098`: 15 desktop movement checks, 7 rendered lobby checks with the timeline screenshot gate, simulated mobile touch, 15 Discovery route checks, and movement replays. [PR #14](https://github.com/scorputer/3DGame/pull/14) merged as `6bd4484`, with the identical Git tree `06b6d6718439b6b88b5501eb62b59a2070bf1f2c`.
- **Playtest source package:** `LUCA-2026.12.08-preview.1-6bd4484-Godot-source.zip` (5,104,367 bytes; SHA-256 `e6377a12cc35f7e8659088b6796295e57e3711ac50265d88d9caf6a7c029c061`). Tested archive integrity, clean Godot 4.7.2 import and headless normal startup, and reran 15 desktop, 6 lobby, and 28 timeline checks from the extracted ZIP. The package label is `2026.12.08-preview.1`; the in-game version string has not changed.
- **Limits and next:** source package requires Godot 4.7.2. Native Windows launch and mouse feel, physical-phone controls, and standalone Windows/Android exports are unverified. Next, establish a native Windows export and launch smoke test without changing the simulation or gameplay scope.

### Post-merge contact-reward timeout

- [Post-merge QA #49, attempt 1](https://github.com/scorputer/3DGame/actions/runs/48103210897/attempts/1) hit the 240-second limit in `contact_rewards.tscn`. Its artifact contains only the Godot banner and timeout, not a failing assertion. Desktop movement, Discovery route and rendered timeline checks passed; the previous-build comparison was skipped. Candidate #48 passed on the identical tree.
- Exact `6bd4484` passed eight isolated contact-reward runs (17/17 each) after a fresh Godot 4.7.2 import. [The exact main CI retry](https://github.com/scorputer/3DGame/actions/runs/48103210897/job/147693661851) passed in full, including 17/17 contact-reward checks, seven rendered lobby checks, the baseline movement comparison, and evidence upload. The timeout did not recur; its cause remains unknown. If it recurs, add bounded phase diagnostics before changing the test budget.
- For Windows playtesting, an extracted folder alone does not isolate existing Godot saves. Use a distinct Discovery world for feel checks, and a disposable profile for automated verification.

## 2026-12-09 — Habitat competition fixture and branch audit

- An isolated, seeded fixture lets streamlined and armored body plans compete for the same food stock. Streamlining wins in open water; armor wins in the sheltered reef fixture. These are authored game scores, not biological predictions. No player-facing view, progression, AI, save format or mobile controls changed.
- **Local Godot 4.7.2:** 42 habitat checks, 29 integrated, 28 timeline, 6 lobby and 17 living-systems checks passed. [PR #17](https://github.com/scorputer/3DGame/pull/17) passed [combined QA](https://github.com/scorputer/3DGame/actions/runs/48366560466) and merged as `1def0cfc`. [Exact-main QA](https://github.com/scorputer/3DGame/actions/runs/48369608305) passed the 42 habitat checks, rendered timeline, regression and replay evidence.
- **Branch audit:** [godot472 / PR #6](https://github.com/scorputer/3DGame/pull/6/files) was 6 unique commits ahead and 47 behind `5f6a6c9`. Keep main saves, gestures, wildlife and existing QA. The donor save manager is session-only; its gameplay rewrite removes existing suites and systems. Only consider isolated ports: ignore generated files without removing tracked caches, adapt geometry checks to count failures, and consider a visual-only joystick indicator after device testing. No donor branch was changed.

### Standalone Windows x64 playtest

- **Verified:** [PR #18](https://github.com/scorputer/3DGame/pull/18) packaged candidate `d35e01f4e206`. [Windows run #3](https://github.com/scorputer/3DGame/actions/runs/48348293482) launched the extracted executable headlessly with isolated saves, loaded the normal lobby, and exited cleanly. [Full Godot QA #57](https://github.com/scorputer/3DGame/actions/runs/48348293764) passed on the same candidate. Main merge `64cf36d` has the identical tree.
- **Delivered Dec 9:** `LUCA-windows-x64-playtest-d35e01f4e206.zip` (39,650,065 bytes, SHA-256 `02b615f059abadaca6e2b98f918a5dae02b58f8aad8712162d1b570e4c042d41`). Unsigned, no editor required, not a GitHub Release. The ZIP predates the habitat merge. Visible graphics and physical Windows mouse feel and phone testing remain unverified.

## 2026-12-10 — Habitat Sandbox

- The optional lobby route compares equal starting body plans with one habitat switch. Open water favors streamlining; sheltered reef favors armor. Rankings are written out, not color-only. The experiment is not world history and does not change save or progression state.
- **Local Godot 4.7.2:** 15 lobby-route checks passed at desktop and a simulated 320-pixel-wide portrait viewport. The route test also opens the separate Genesis Timeline and checks that seed 0 still has no life. Existing timeline route (6), habitat model (42), integrated simulation (29), and static project validation passed. Added a rendered CI check and required portrait screenshot.
- **Merged and verified:** [PR #19](https://github.com/scorputer/3DGame/pull/19) merged as `e0fae9b`. [Exact-main Godot QA #63](https://github.com/scorputer/3DGame/actions/runs/48615676439) passed with the required rendered portrait evidence. Physical-device playtesting remains unverified.

## 2026-12-11 — Habitat Sandbox Windows playtest and touch coverage

- **Verified:** [Windows packaging PR #20](https://github.com/scorputer/3DGame/pull/20) passed [native Windows x64 smoke](https://github.com/scorputer/3DGame/actions/runs/48725627375) and [full Godot QA](https://github.com/scorputer/3DGame/actions/runs/48725627284) on candidate `97308398e2a4`. Merged as `362ca28f01b6` with the identical tree `46c7fe2eb00fb195d155138862a0359c98c330de`.
- **Package:** `LUCA-windows-x64-playtest-97308398e2a4.zip`, 39,657,660 bytes, SHA-256 `4923f336b9d5b71b05d9df954cdf749f94baa14d63fafcf47692a10900dab211`. Unsigned standalone playtest, not a GitHub Release. Extract the whole folder and launch `LUCA.exe`; select **Open Habitat Sandbox** in the lobby.
- **Verified on hosted Windows:** the extracted EXE started headlessly with isolated saves; a separate Compatibility-rendered capture shows the ordinary lobby and Sandbox button. The default-renderer probe was not verified because the runner lacked a required Vulkan extension. Physical-device graphics, audio, and input feel remain unverified.
- **Merged:** [PR #21](https://github.com/scorputer/3DGame/pull/21) passed [full regression](https://github.com/scorputer/3DGame/actions/runs/48728612847) for exact candidate `7b04df3` and merged as `397be27`. It adds touch checks at 640×360 and letterboxed 852×393 using shipping canvas scaling. The Sandbox checks passed 25/25 headless and 26/26 rendered. The simulated taps open from the lobby, flip the body-plan ranking in both directions, and return to the lobby. This is test-only and does not alter the Windows build or verify a physical Android device.

## 2026-12-11 — Mouse travel playtest

- Left-drag to move in the world or hold left for thrust in rear view. Left-click the local creature to select it, then right-click a destination on the shore or seabed. A new order replaces the old one. Use WASD or left-drag to take over, or Esc to cancel and deselect.
- A fresh hatchling was swept away from its upstream target in the first test. During an order, drift is capped at half the swimmer's speed. Manual controls and passive drift retain the original current. Orders keep depth and use direct travel. After four seconds without progress the creature stops trying, leaving the player free to choose a way around the obstacle.
- Local Godot 4.7.2 headless checks passed 41/41 at both 1280×720 and 960×540, including terrain targeting, turning, manual takeover, camera changes, HUD input, a blocked path, and hatchling and adult arrival. The Windows packaging job now checks simulated desktop movement before export. Physical device feel still needs a playtest.
- A separate shoreline camera sweep caught nearby animals compressing the spring arm until the torso left the viewport. The camera now ignores creatures, including newly streamed arrivals. Terrain collision remains active. The same sweep went from 13 lost selections in 120 trials to zero. Two additional automated checks now cover a swimmer crossing the camera and selecting the player behind it.

## 2026-12-12 — Predator pressure and creature playtest follow-up

- **Verified:** [PR #23](https://github.com/scorputer/3DGame/pull/23) merged as `c9887ec`. [Exact-main regression](https://github.com/scorputer/3DGame/actions/runs/48940309746) passed, including 43 predator-pressure checks. With the same six-point budget, speed leads in open water while armor plus fictional venom leads in reef cover; mild threats can leave DNA unspent. Model only, with no playable predator encounter or save changes.
- **Verified:** [PR #24](https://github.com/scorputer/3DGame/pull/24) merged as `7c7830b` after [full regression](https://github.com/scorputer/3DGame/actions/runs/48946168850). The Discovery Early Ocean fixture had 7/168 initial and 3/168 relocated food intersections before the fix, zero after. This does not establish that other object or camera clipping is fixed.
- **Creator candidate:** [PR #25](https://github.com/scorputer/3DGame/pull/25) adds single centerline snapping, an optional knee-bend control, and visual tail motion behind the last leg or the rear torso of legless creatures. [First candidate QA](https://github.com/scorputer/3DGame/actions/runs/48946601447) passed 9 centerline, 34 editor gesture, and 33 motion checks. Fresh combined QA is required on top of #24 before merge or Windows delivery. No physical-device verification yet.

## 2026-12-12 — Body plans and travel around rocks

- Combined the Creator work and selected-creature navigation in one playtest. Free Play has 42 parts across seven grids plus Skin. Four editable drafts demonstrate shells, flexible appendages, radial arms and a bell. Preview swim freezes on input. Radial plans save their type, arm count and reach while ordinary spine designs retain their original serialization.
- Right-click travel checks clearance at the current depth, compares short paths on both sides and can replan after a stall. Manual steering stays direct. Enclosed destinations and complex mazes may need another click.
- The body-plan test scene covers draft switching, preview, radial placement and DNA round trips. The desktop tests include a successful detour and a wall too wide to pass. Visual QA captures every grid, the four example drafts and an animated turntable.

## 2026-12-12 · First hatch

Paired calls now seek a compatible member of the player's lineage. Asexual
lineages can bud. Other species offer one-tap greetings, shared pigmentation
and friendship. The birth banner leads directly to a skippable embryo
sequence using the editable rig. The visit is saved before the celebration,
and Hatch commits the new generation and any Discovery spending together.

Seeded visitors appear near the starting area and in neighboring ocean patches.
One predator at a time may briefly pursue the player. Swimming away, blocking
its view or taking one harmless bump sends it away. Free Play Sanctuary has
a Chases switch, off by default.

Regression coverage includes ordinary Discovery and Free Play buttons, mate
eligibility, interrupted courtship, skip and resume, inherited anatomy, stable
growth transforms, single-spend accounting, and a normal-speed hatchling
escape. The courtship and chase recordings exercise live game logic.

## 2026-12-12 · Family traits

The Creator opens the saved offspring genome, with real parent portraits
and touch controls for passing down colors, proportions, shell patterns
and compatible tentacle lengths. One alternate per trait permits a skipped
generation. A single adaptation affects speed, sprint drain or water loss.
Wild offspring use the same trait selection. Legacy visits retain their
original glow and prices. Portable DNA preserves the generation and hidden
traits without copying a recursive tree.

Test coverage includes a three-generation Tide snail replay, the original
budding and paid-upgrade paths, 50 generations of portable data and the
Android editor project package. The Android ZIP uses Compatibility rendering.
A physical phone playtest is still required to assess on-device performance.
