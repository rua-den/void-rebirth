# Main character R04 — compact armored form, boot-cover review

**Review-only, not a runtime candidate.** Owner rejected R03 silhouette and specifically noted exposed stickman feet in shoes. R04 makes a smaller, better-covered visual concept. Source fit uses the unchanged near-black stock body silhouette and existing reviewed R03-derived armor; no ImageGen call, no product code/assets/default changes. **Do not import/activate the proposed atlas or the four review-only mounts.** The original R01/R02/R03 candidates remain separate and unchanged.

## Exact inputs and reproducibility

- Stock body and original wearable inputs: original main-character handoff commit `f40699b10ff8026294005ba0b287cdbfd1692499`, current main runtime unchanged from `5e67177c1b58232b9446be2e445285ce2522a6de`. R01 headless actual stock pose evidence and source attribution are in `../fit_r01` (pinned Godot 4.8.6b1d9928). Source body alpha/rim masks are unchanged. Original weapon artwork, atlas region, transform basis, and local pivot unchanged.
- R03 retained checkpoint `457c6f7c88079a83296216f499befc308d77e9ba`, `../fit_r03/armor_r03_compact_material.png`, SHA256 `57c7c760d7096777c8a4ab581a6639705eed4fe02cc2011c3024fda9f77030d5`. Its artist-space projection JSON and fit manifest are the A control.
- R04 B is **another artist-space projected pose**, calculated from the original R01 headless joints and mounts, not a stock Godot skeleton. R04 rendering is offline compositing using those references. Four new virtual segment anchors are derived from projected shoulder/elbow and knee/ankle; these are not new runtime bones, sockets, gear slots, or equipment mechanics.
- `armor_r04_compact_coverage.png` is 1600×960 RGBA. Existing 11 R03 alpha and regions retained; added four separate projected source-derived greave/upper-arm plates. Derivatives reference the specific prior forearm and thigh cutouts in the manifest. No new generated source; original sheets and existing cuts retained. Greaves are proposed boots-owned and cuff plates chest-owned. Existing 5 visible equipment slots and two icon-only slots are untouched.
- Reproduce with Python/Pillow/SciPy/NumPy by copying `fit_r04.py.txt` to a temporary Python script and providing original checkout, R01/R02 work packet paths, new output directory, R03 packet directory. All source paths and size/pivot mappings are in `fit_manifest.json` and upstream review. No repository project mutation.

## R04 visual design / metrics

Same floor, both left/right facings, enlarged and 0.32× actual target display scale, authored idle0/run.2/slash_1.225 sampled pose references. At 0.32×, excluding weapon:

| Measure (idle both sides) | R03 A | R04 B |
|---|---:|---:|
| Drawable body+armor height | 90 px | **83 px** |
| Head width | 26 px | 24 px |
| Chest+shoulder width | 19 px | 21 px |
| Waist width | 12 px | 14 px |
| Hip to floor approximate | 37.12 px | 32.80 px |
| Vertical apparent neck gap approximate | 1.29 px | 1.59 px |

Run and slash sampled R03 H 87 / 84 px versus R04 80 / 78 px. Leg/torso/head proportions changed intentionally (review-only), torso armor widened, thighs/greaves/boots coherent bold masses and upper-arm/cuffs now separate; old body still near-black seamless rather than graphite capsule joints. Head reduced modestly to control bobblehead look. Neck is still short, but measured gap increased slightly from R03, so do not claim further reduction. Upper-arm and leg plates retain modest exposed articulated seams/stock rim at elbow/knee; not a final armor redesign. Source details are reused rather than reinvented.

R04 preserves original headless ankle/heel/toe and boot mount origin/basis in both facings and each planted/lifted pose. The new greave plate rotates separately with projected shin direction and scales only to its actual projected segment length (not a vertically stretched boot). Existing boot art is fitted using fixed pivot and dimensions. Existing weapon source, basis and local offset are unchanged; projected wrist socket origin equals weapon sprite origin for all six samples; projected tip delta equals grip delta. No fake hand adjustment; projected shoulder shifts both entire arm chains; actual visual reach vs original authoritative pose differs and remains HOLD. The proposed R04 bracer center at all 12 wrist samples is alpha0, so no covered central hand socket. Each proposed shoulder/head and shoulder/helmet alpha32 overlap is zero across six visual samples.

## Equipped foot mask — owner feedback checkpoint

The stock body uses a shin capsule with a distal endcap, not an authored standalone foot sprite. Old visual composition leaves a dark/bright outline under or behind the actual boot. R04 review-only policy applies exactly to the distal source shin cap (local Y≥88 within the authored 128×128 shin mask; proximal Y<88 unmodified). It is **slot-conditional**: when that side's boot is equipped, distal body fill and rim omitted; on unequip unchanged original bare-cap pixels restore. It is not a permanent body texture erase, not the whole shin, and does not modify the authoritative character geometry. Greaves and shoes are distinct, the upper shin body is retained under the separate plates.

Six pose/facing pairs × two feet each, integer logical-resolution projected raster (alpha ≥32):
- R03 A: 1,968 original cap pixels outside the boot cover over 12 paired samples (sum, not union).
- R04 B before conditional cap mask: 900 original cap pixels outside boot+greave cover over 12 samples.
- **R04 B equipped: 0 exposed cap pixels on the old-foot cap footprint outside the actual combined clothing overlay; 0 full masked-shin alpha32 pixels below the shared floor** across all 12 samples. This tests the full composed masked shin against old distal footprint and cover, not just the intentionally omitted cap layer.
- Boot sole maximum alpha32 Y=0 relative to floor for both idle+slash boots and planted near running boot; raised running far boot Y=−42. All 12 keep the original ankle/boot anchor; original bare off rendering restores full stock cap and upper rows are unchanged. The clip visualization is limited to these reference samples.
- Each greave intersects cuisse (60–153 alpha32 pixels across sampled feet) and boot (290–387), confirming close layered coverage instead of ankles as floating pads. Some proximal knee rim remains visible by design; this is not a guarantee of zero exposed body everywhere or final production clip fit.

Open `foot-coverage-closeup.png` to inspect R03 boots on, R04 boots on, and R04 boots off, both facings and all three pose samples. `comparison-{idle,run,slash_1}.png` includes enlarged and .32× versions. All are **offline review composites**, not framebuffer screenshots or gameplay.

## Gates / next

- Art concept reviewed by owner next; no approval asserted.
- Native framebuffer, actual all-15-families/35 legal weapon×tier mount combinations, gameplay scale animation continuity/occlusion over full clips, gameplay hit/edge parity, equip/unequip in actual Godot and performance: **NOT_RUN/HOLD** for R04. Existing native stock/R02 Dev/QA harness is separate and does not validate R04.
- Actual body projection differs; explicit owner art decision + production geometry/projection design and native validation required before any change to the shared 13 parts, 15-bone/17-mount rig, animation library, gameplay bounds, hit/aim/cue relationships or slot visibility. No new slots or tier/class content. No integration or merge main.
