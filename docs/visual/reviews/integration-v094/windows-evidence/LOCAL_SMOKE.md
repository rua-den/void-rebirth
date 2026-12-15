# Owner Windows editor smoke and metadata cleanup

## Evidence and scope

- Owner submitted [godot.log](godot.log) in commit `9e832b30be6b5200e74af6748be5f7c6d9deded5` (message `log`); keep the original log in Git. The owner reported running the game from Godot Editor (F5).
- The log identifies Godot **4.7.stable.official.5b4e0cb0f**, OpenGL Compatibility 3.3, NVIDIA driver 596.72, NVIDIA RTX A1000 Laptop GPU. This is not the approved Godot 4.7.2 export runtime and not proof of Win64 executable execution.
- The log records normal startup, Warrior/Mage menu profile selection, repeated Warrior equipment changes, Warrior attempt 8, a successful focus-loss checkpoint at tick 3533, player death at tick 24998, a FAILED-to-MENU transition, and successful focus-loss/quit checkpoints at tick 24999. No actual Mage combat session is established by the log.
- No FPS samples, individual frame times, actual framebuffer dimensions, measured CPU/GPU utilization or audio observations are recorded. Default project resolution is 1920x1080 but this file does not establish the rendered resolution. Native 1080p60 and exported Win64 device acceptance remain NOT_RUN.

## Runtime finding requiring follow-up before release

The owner log contains **6** `Invalid polygon data, triangulation failed.` errors (three pairs), each with `FxPainter._diamond` at line 81, called by `_death` at line 291, then `paint` and `FxLayer._paint_pass`. The session continued and quit checkpoint succeeded. These are actual renderer errors on the owner's Windows editor session, not an established crash or simulation failure.

Source inspection suggests an expired/nearly-expired shrinking death-burst particle may produce a degenerate diamond: `shrink = pow(1.0 - p, 0.8)` approaches zero when progress approaches one. Exact failing polygon coordinates/progress were not captured; this is a hypothesis, not a proven root cause. Reproduce on the pinned 4.7.2 runtime, inspect nondegenerate vertex/area criteria, then make a separately reviewed presentation-only fix if confirmed. Do not change combat, character, floor, FX budget, or suppress unrelated errors to pass. Add endpoint/near-endpoint coverage and repeat real 1080p playback; keep owner laptop device gate separate.

## Repository hygiene

The submitted commit added 307 files and rewrote project.godot formatting without changing configuration values. Keep all 33 script UID files, three runtime texture import sidecars, and the submitted log (37 files). Remove only the 270 newly committed documentation-generated files (263 .import and seven CSV-derived .translation), totaling 265438 bytes in the Git tree; none are original review media. Restore project.godot to the previous reviewed bytes at `9602806c66e5be8fc2e9c672ace06e7b7dc4a4f4`. Mark docs/ with .gdignore, plus scoped Git ignore rules for generated docs metadata. Existing .godot/, artifacts/ and tool/cache exclusions remain. Do not globally ignore Godot .uid or .import files or reviewed logs. No history rewrite and no merge to main.

The cleanup is not a runtime fix. A fresh import and package verification on the final candidate remain necessary; the prior independently verified package is still identified by its own SHA.
