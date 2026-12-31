# W24 Frontier5 independent QA — final PR79 technical GO
**Candidate:** `1ded231c557f29c734d1acc71da629c0f237457f` · tree `e4a748d28aa8697b2d2bdc64665028cc769278ff` · parent main `f001cdea1475bcb74ca1d6dbea77044452a03dc0`. This is an isolated evidence-only branch; do not merge its diagnostic files to runtime. Native source engine **Godot 4.8.stable.official.6b1d9928d**.

| Independent gate | Result |
|---|---|
| Real stock/integrated mount/cue/left/right/portal lifecycle | RED on prior main: 2,147 checks, 356 expected texture/count failures only; GREEN exact candidate 5,164/5,164 |
| Actual all-profile observer (headless diagnostic) | 78/78; stock 33, actual integrated 33; rejects false atlas claim |
| Original artwork/fit | Five archived originals and prep checkpoint byte-identical; 70 source mask components, 67 nonoverlap default mounts; twice deterministic extraction + packing |
| Legal actual A08 fixed routes | 8/8 (baseline stock/clarity and candidate stock/clarity for each W10 and W21), full raw start/ticks/final/oracle and W21 boss-state bytes equal. W10 tick1038, 16 receipts; W21 tick2739, one receipt |
| New profiles' native staged proof | 5×32 original 1920×1080 Godot framebuffer PNGs decoded and raw per-crop receipts validated; 5×660 mode-equal motion rows, final fade equal |
| Whole roster CI native matrix | [33/33 official successful stage jobs](https://github.com/rua-den/void-rebirth/actions/runs/52936424498); complete index of 33 artifact IDs + digests, independent raw new 5 only |
| Canonical bootstrap | [4/4 success](https://github.com/rua-den/void-rebirth/actions/runs/52936424522); 131 unique suites, 2,966/2,966 actual XML tests, 210,565 assertions, 28/28 negative controls; raw ZIP digest matches official metadata on each of 4 shards |
| Quarry camera | [4/4 official success](https://github.com/rua-den/void-rebirth/actions/runs/52936424515); no separate raw camera review here |

**Render-specific observations:** Rift Keeper retains original visible Eye, Haft and MaulHead, intentionally not included in atlas. Its plain black rectangular maul contrasts with the painted armor; optional split remains HOLD. Herald's original Eyes/CoreGlow remain live and hidden Scaffold remains unmounted. Both portals are exactly three root paints, hidden body stays hidden; they retain distinct scales and zero walking movement. W10 actual Lesson actor 15 existed at snapshot ticks338–346 with one position and no typed death (administrative despawn). W21 Encounter 3/4 appeared at794 and died at resulting snapshot935/1250, one position each; typed events preserve actual authority. These are fixed route checks, not fabricated combat.

**Performance:** NOT_RUN. No benchmark, no actual live-game video, no claim of quarter-speed native, real Windows/GPU performance, F00-AC04 hardware gate or full-product qualification. Canonical feature verdict remains BLOCKED. Exact PR79 candidate is technically GO for independent art gate and OC decision; final-main native artifacts must be regenerated on the actual merged SHA (do not relabel these). The single consolidated timed campaign is deferred until true exact-main 33 proof. W10 Lesson lives only nine logical ticks in standard STR45; legal STR15/25/35 non-timed scouts never spawned it. Exact cohort coverage may be insufficient; do not relax thresholds.

## Receipts and reproducing
- `independent_w24_frontier_mounts.gd` and `independent_w24_observer_33.gd`: copy into an isolated checkout root and run with pinned Godot using `--headless --path <checkout> --script res://<script>`. These diagnostics are deliberately excluded from normal resource import via .gdignore here.
- `red-receipt.json`, `mounts.log`, `observer33.log`, `repack-receipt.json`: pre/post observed receipts. Runtime files unchanged by QA.
- `verify_fixed.py <baseline-root> <candidate-root>`: compares genuine legal fixed route outputs (8-10/8-21 × stock/clarity). `fixed-route-receipt.json` identifies raw hashes, mode, endpoints and typed observations. `lesson-non-timed-scout.json` documents bounded alternative fixtures.
- `native/*-receipt.json`: full native artifact sources/digests, motion and raw crop confirmation using exact candidate validator. Artifacts are actual hosted Godot stage outputs. `frames/` contains selected original unedited framebuffer PNGs; their exact digests in `selected-frame-digests.json`. Some examples are stage samples rather than actual gameplay captures.
- `canonical-receipt.json`: official canonical IDs, individual raw archive/JUnit hashes, negative controls, framework acceptance statuses, exact candidate-to-tested synthetic merge delta empty; whole native metadata index.

No changes to product, acceptance thresholds, or CI in this QA proof.
