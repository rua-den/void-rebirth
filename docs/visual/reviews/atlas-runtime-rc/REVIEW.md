# Independent Runtime Atlas Trial

**Recommendation: HOLD V1.0 hardware signoff; keep Warrior and Grunt flags opt-in.** The Grunt atlas is the first optimization to validate on actual hardware. Use the Warrior atlas for a visual candidate, not a proven extra FPS gain. Do not turn everything into an atlas.

Code `1299fb06839ee5fb5b07dafd175c8822ce04c40c`; Linux source run used the equivalent exact Git tree `e87d949c21f13e6ce90e8e39f94d14f97cf26918`. Godot 4.7.2 Compatibility, llvmpipe (software only), 1280×720 client / 1920×1080 logical viewport, 60 FPS cap, existing floor cache and gear ink on. Actual production scene, isolated seeded level 23 Farm with the same Iron Falchion/Ironbound Mail/Ember Sigil. One real-time 12-second interval per condition after warm-up; order as below. Renders were serialized; no movie capture during timing. Warm-up, mixed mob composition and mean enemy counts were not frame-identical, especially at 4×.

A = default vector; B = Grunt only; C = Warrior body only; D = both flags (for Mage, Warrior flag is verified inactive). Nominal simulation rates are 60 (1×) and 240 (4×) steps/s.

| Run | FPS | P95 frame ms | Mean draws/frame | Sim steps/s | Mean enemies |
|---|---:|---:|---:|---:|---:|
| W4-A | 10.14 | 136.8 | 2124 | 195.3 | 6.75 |
| W4-B | 11.70 | 119.8 | 1126 | 211.2 | 5.80 |
| W4-D | 11.29 | 124.8 | 1032 | 207.0 | 6.03 |
| W4-C | 10.63 | 124.7 | 1974 | 201.3 | 6.47 |
| W1-D | 12.78 | 108.1 | 1253 | 57.9 | 10.00 |
| W1-A | 10.49 | 127.0 | 2482 | 52.2 | 10.00 |
| M4-A | 10.12 | 132.0 | 1896 | 196.4 | 6.73 |
| M4-D | 11.75 | 116.6 | 1148 | 213.3 | 6.68 |
| M1-D | 12.80 | 99.0 | 1258 | 58.4 | 9.98 |
| M1-A | 11.49 | 108.5 | 2409 | 55.9 | 9.96 |

- Warrior 1×: A→D, 10.49→12.78 FPS, 2,482→1,253 mean draws/frame with ten enemies on both runs, and 52.2→57.9 steps/s.
- Warrior 4×: B alone reduced roughly 47% of mean draw submissions compared with A. C alone reduced about 7%, with unequal live load. D gave the fewest draws, but this one D run did not beat B for FPS or throughput. The 0.41 FPS difference is not a demonstrated regression or performance benefit.
- Mage 4×: A→D reached 11.75 FPS and 213.3 steps/s; the Warrior skin was not active. Both classes remain below nominal 240 steps/s on this software renderer.
- The Warrior atlas replaces only body drawing, not skeleton updates, gear transforms, FX, floor, AI or simulation. The mute-rim texture adds about 2 MiB if expanded as base-level RGBA8, not measured residency. Re-rendering all assets as giant sprite sheets would trade RAM/VRAM and customization for calls; targets should be profiled individually.
- The Godot capture is a separately recorded fixed-timestep 30 fps 1× scene, not a performance measurement. New tier equipment artwork remains in the lab; the game capture is a Warrior body and Grunt test.

Next physical-device gate: retest equal settings with a real Windows iGPU (and target RTX if available), after warm-up, at least 120 seconds per baseline/atlas lane with both classes. Capture P95, FPS, simulation rate, same active load and visual/audio behavior. Keep the renderer that meets the agreed V1 target, not the one with the lowest draw count. Prior Win64 results are not a native run of this exact new build.
## Release package

Win64 x86-64 export and same-preset resource audit **PASS** from exact source SHA. Package SHA-256 `b5527d23273ce506748f56dc757701a2cec39e7b18049731ead36de82f282d52`; PCK `e4953149c82a4db438ca0bc85d8904c196117af74c2551b0dfbb6927b0ddd90d`. Verified the raw manifest plus the texture import and renderer remap in the audit ZIP; exact PCK loaded in pinned **Linux** Godot and both atlas flags were verified active in rendered Farm. This is **not** a Windows executable run, Windows performance test, or audio test.

Use an isolated test account/save. For a visual launch on Windows, run `VOID-REBIRTH.exe -- --warrior-body-atlas --grunt-part-atlas` in the extracted folder; omit both flags for baseline. The non-headless scripted fixture and baseline commands are in [README](README.md).

Default renderer: pinned GUT 9.7.1 ran 721/721 canonical cases across 29 suites plus 2/2 F00 normal cases; all PASS. These headless tests verify the stock path. Atlas opt-ins were exercised in rendered Farm lanes and the same package PCK smoke, not certified by all 721 tests.

Machine-readable results: [farm-metrics.json](farm-metrics.json).
