# V0.9.6 — final independent V08 verification

**Local canonical gate PASS.** Exact clean candidate `8b6336ad7762d9256e4b19044fb36bffab8d5f92`, test-only implementation `4415b885792d79a9f2d57cbb07928b344bfaf42f`; current main and candidate ancestor `029915647a2eb513ce675f76816e5087f088eeca`. No production code, assets, settings or Windows log changed. No main merge or V1.0 tag was performed.

| Criterion | Result |
|---|---|
| Exact V08 | **18/18 PASS** on pinned Godot 4.7.2 `ed1daf0bf` / GUT 9.7.1. Closed count and focus, first-open loot, queued equip then committed equipment, visible attached replacement panel, immediate close and deferred free all passed. The test now checks the active panel instead of guessing its name. |
| Standard unfiltered bootstrap | **721/721 PASS** in one clean run, including the headless 30-wave Warden/Farm scenario, UIs and negative wrapper controls. This is a local result; not a claim of integration PR CI or complete release acceptance. |
| Combat and presentation parity | **8/8 PASS**: byte-equal traces vs V0.9.4 `3a832b0` for both classes at 1×/2×/4× and both instantiated ArenaView traces at 4×. |
| Win64 package and actual PCK | **EXPORT/AUDIT PASS**. Exact-head ZIP SHA-256 `8f0d9f049f9f22b083efcc9c0e3f6e44bff04b8b13a679bf639d0a2696984252`. Actual packaged PCK started in pinned Linux Godot, and isolated write/read through Quit/relaunch passed. This does not execute the Windows EXE. |
| Windows device acceptance | **OPEN / NOT_RUN for exact EXE.** Latest log is still the owner Mage F5 run (actual window 1860×1046, about 58.2 FPS at 4×, longest interval 106.6 ms). No new target-device data. |

[Execution summary](V08_FINAL_EXECUTION.json). The previous failing reports remain historical.

The test/packaging blocker is closed for the reviewed branch. Open or update the integration PR and obtain checks from its exact candidate. Before release, verify the exported Win64 EXE on the RTX A1000 at physical 1920×1080, with both classes, late dense 4×, Warden and Farm; record any hitch/fallback and explicit owner acceptance of deviations. Verify the final main SHA and rebuild before a V1.0 tag. UI/art freeze remains in place.
