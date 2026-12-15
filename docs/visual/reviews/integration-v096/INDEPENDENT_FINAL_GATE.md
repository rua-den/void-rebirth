# V0.9.6 independent release gate

**Verdict: HOLD merge and V1.0 tag.** This is a credible release candidate. Keep the owner's UI/art freeze; the blockers are one inconsistent regression test and target-device evidence, not a call to redesign or rebalance the game.

- Handoff reviewed: `91e0adba981495a77f1bcfcf7ad40c8d544d095f`. Its three changed files are documents only.
- Executed source and submitted Windows log: `42bec974cdaa207b1cd1ece8159e87608cf3ed48`. Implementation: `f7cbd4fbae12c056701aa1c8e7d2326a89a94409`.
- Integration base: `029915647a2eb513ce675f76816e5087f088eeca` (ancestor). No product change, merge, tag, or release was performed.

| Gate | Result | Independent evidence |
|---|---|---|
| Clean import and pinned automated gate | **FAIL** | Godot 4.7.2 `ed1daf0bf` / GUT 9.7.1. Clean import passed. The standard bootstrap wrapper stopped at V08: 632/633 reached tests passed. The five omitted suites passed 87/87 under a separate suite filter (normal/MVP launch and wrapper controls also passed in that supplemental run). Combined discovery: **719/720**, not a green canonical run. |
| Combat replay parity | **PASS** | Warrior and Mage at 1×/2×/4× plus both instantiated ArenaView traces at 4×: eight byte-identical traces against reviewed V0.9.4 `3a832b0`. This does not measure animation or real-time display pacing. |
| Hit/death presentation | **PASS on scripted fixtures; native late-wave not verified** | Actual Godot screenshots for Warrior/Mage at 1×/4×: lead holds the victim, impact key is shown, then death and FX release. No fallback in these fixtures, including a synthetic long frame. This does not clear rare fallbacks, enemy-to-player timing, or the player's reported ordering issue in crowded Windows gameplay. See [capture](evidence/contact-key-1080.jpg) and [measurements](evidence/contact-statistics.json). |
| Static cache display | **PASS on matched Linux fixtures** | Same 1920×1080 Compatibility/llvmpipe output at the sampled layout: normal Warrior 1× (1,909 → 416 draw calls) and a Warden-sized Mage 4× fixture (2,116 → 623). The fixture set wave 30 directly; it is not an earned playthrough. Stable bake while moving the canvas; explicitly switching off/on rebuilt once. Native captures show no gross lost/misaligned layers. This is not a pixel-identical AA claim or a Windows FPS benchmark. See [actual Godot A/B](evidence/cache-1080-ab.jpg) and [measurements](evidence/cache-statistics.json). |
| Win64 export and PCK | **PASS for export/audit; NOT_RUN on Windows** | Exact source exported using pinned templates, packaging policy 6/6, 413 staged inputs and 422 same-preset audit entries. Actual packaged PCK booted under pinned Linux Godot; both classes moved through Slash/Cast and gear persisted across Quit/relaunch in an isolated profile. Win64 ZIP SHA-256: `e165e210a1f1476facc6df17ed599c723fc252a2a2dd0313618f273613bfc2ad`. |
| Owner experience / target-device performance | **Owner says both classes acceptable; native 1080p EXE gate OPEN** | The supplied Windows playtest is an F5 run; Mage reached wave 23. It is not evidence for sustained 60 FPS on both classes, late Warrior, Warden/Farm or the exact Windows executable. |

[Execution summary](evidence/execution.txt). Additional scope not fully verified: native Windows editor log replacement, cold-cache first frame and full invalidation matrix, audible playback, long-duration soak and normal late-game progression. No scripted fixture is promoted to a full device playthrough.

## P1: align the V08 test with intentional lazy inventory

`tests/unit/V08/test_combat_hud.gd:242`, `test_layout_signature_ignores_ticking_values_but_not_structure`, changes loot while the combat bag is closed and expects a different layout signature. The current UI intentionally omits the hidden bag from the signature. The new F14 closed/open assertions passed, as did the V08 real-node visibility checks. The conflict demonstrates a stale test expectation, not a proven stale first-open row.

Minimal patch: assert that loot while closed updates the HUD count but does **not** rebuild the hidden bag or steal focus; assert on real controls that the newly arrived item is visible on first open and that a committed equip updates the bag while open. Retain other ticking/structural assertions. Do not restore hidden rebuilds, delete coverage, or bypass V08. Re-run the complete canonical wrapper and exact integration CI before merge.

## Windows residual and the next run

[Exact submitted F5 log](../../../playtests/latest.log): RTX A1000 Laptop, NVIDIA 596.72, Godot 4.7 stable (`5b4e0cb0f`, not the pinned export build), OpenGL Compatibility. The client window was **1860×1046**, though logical viewport was 1920×1080. Mage 4×: **58.22 FPS weighted** over 144.22 s, 34 intervals over 33.33 ms, longest **106.58 ms**, worst window P99 **49.08 ms**; the simulation sustained about 240 steps/s. Six contact fallbacks before returning to menu, not zero (the counter resets). The 1× evidence is only 1.82 s. No script error or death was seen in this log. [Parse summary](evidence/windows-summary.json).

The old ~14.62 FPS masked very different conditions (late-wave Warrior, different gear and window sizes), so this comparison is encouraging but is not a controlled cache speedup. The A/B draw-call fixture above is independent technical evidence, not a target-hardware extrapolation.

After the test fix, use the exported Win64 EXE from the exact release candidate on the RTX A1000 target. Verify the physical drawable is 1920×1080; record per-class 1× and dense 4× runs, including late-wave Warrior, Mage, Warden and Farm. Include gear changes and exit/relaunch. Capture performance telemetry without recording overhead separately from video evidence for contact/readability. If the measured pacing still misses the agreed target, document the residual and let the owner explicitly decide whether to accept it. Rebuild and audit at the exact final main SHA before tagging. UI/art polish stays out of scope.
