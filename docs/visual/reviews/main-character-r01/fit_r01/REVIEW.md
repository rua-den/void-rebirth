# Main Character R01 — first constrained visual fit

**Source/material candidate: GO to preserve and iterate. Native/runtime admission: HOLD.** This is a review-only art branch checkpoint, not a game build. Product base `5e67177c1b58232b9446be2e445285ce2522a6de`, exact source branch `f40699b10ff8026294005ba0b287cdbfd1692499`. No ImageGen call, game/runtime code, item, combat, save, default or main change.

## View the comparison

- [Idle, both facings: stock atlas / graphite / stock T2 / R01](fit-comparison-idle.png)
- [Run pose, both facings](fit-comparison-run.png)
- [Wearable material masks and two proposed caps](wearable-fit-comparison.png)

![Deterministic idle fit preview (NOT FRAMEBUFFER)](fit-comparison-idle.png)

All previews are deterministic Python compositing of actual stock atlas masks, source-derived candidates, and transforms exported from the **real pinned Godot 4.8.6b1d9928 headless rig**. They are **not Godot framebuffer screenshots** or proof of default vector-rig/native quality. The comparison retains the exact registered Tier-II decorative sword image in both bare and dressed states, with stock body mask geometry on both sides, and includes a 0.32× inset. The body-only control means no worn armor, not a new gameplay state. Existing vector ink and some registered foreground compositor details are not replicated. Historical frame is a reference only. Native 720p/1080p, gameplay, per-slot swap/reload, animation/terminal, performance and physical hardware checks remain NOT_RUN. Local dummy Xorg display failed to create listening sockets; the headless renderer cannot supply framebuffer pixels.

## Geometry and material

- `body_fill_material_r01.png`: 512×1024 existing opt-in atlas layout unchanged, all 13 rects/pivots/distal lengths preserved. **Every alpha byte matches stock and entire lower 512×512 rim RGBA equals stock.** Source paint is remapped within the exact existing masks, near/far separation follows fixed graphite base offsets. No skeleton, sole, grip or mount movement.
- Do not drop this RGB atlas into today's opt-in live body without adapting the material in a separate lab: existing texture uses white masks multiplied by dark near/far colors; the new fill is already colored and would be double-tinted. Rim remains as existing stock white mask + rim tint. Stock default untouched.
- Five Tier II wearable atlas candidates: **all nine registered stock part alpha masks and existing regions/pivots/rotations/scales/z remain exact**. Armor paint comes from existing original source, with stock edge preservation, not regenerated. Actual stock T2 registration has **nine parts**, not eleven: helmet1 + chest shell1 + pants3 + bracers2 + boots2. Necklace and ring icon-only.
- Helmet source contains a baked black face; selected source bounds [420,70,667,173] sample only the metallic top cap, with original stock open cap alpha. No second head/face layer. Waist source has hanging lamellae; belt-only material sample [1143,183,1386,245] prevents silently widening the registered waist. Additional skirt geometry is not admitted.
- Proposed `armor_shoulders_proposed_r01.png`: two source-material caps for existing shoulder_l/r mounts, chest-owned. The existing Tier-III near-shoulder cap alpha envelope/pivot/scale is only a conservative geometry reference, not runtime T2 registration. These remain explicitly unadmitted; both shoulder mount centers coincide at some poses, so their overlaps and layer order require actual visual review before any product use.

## Actual pose evidence

`pose_probe.json` comes from the unmodified live atlas rig and its existing locked library: three authored pose samples idle@0, run@0.2, slash_1@0.225 (just sampled clip times, not authoritative contact events), both facings, bare versus registered T2 display rows = 12. Each has 15 bones and 17 named mounts. Six paired bare/dressed states match exact solved coordinates, every mount basis/origin, weapon tip and registered sword sprite transform (max delta 0). Six mirror pairs match reflection of all 16 non-world-axis mount transforms and weapon tip (max delta 0); `vfx_feet` is intentionally world-axis identity and unchanged. This confirms the extracted baseline pose data only. **No candidate gameplay or renderer regression was run.**

## Visual verdict

Graphite gives real body volume while preserving the familiar stickman silhouette; close-up steel treatment is richer than flat stock. At 0.32×, silver still reads, but dark candidate bracers and boots are less immediately legible than brighter stock and the old wearable footprint limits resemblance to the full-body illustrated source. Both proposed pauldrons overlap near neck/shoulder when the arms share a center. The new art is not owner-ready gameplay visual yet. Next pass should increase restrained material highlight separation inside the same masks, keep candidate/reference shoulders explicitly distinct, confirm face/sole/grip at actual frame scale, and run isolated native A/B with the source-approved material override. Do not enlarge limbs, reassign bones, alter gameplay, or add class/tier definitions to solve the art issue.

## Reproduction and originals

Original bare and armor sources in the earlier `docs/visual/art_candidates/profession/` R01 directories remain byte-identical, SHA256 and exact target contracts recorded in [fit_manifest.json](fit_manifest.json). Source or fit PNGs aren't gameplay atlases until a separate native gate passes. Copy the review-only `pose_probe.gd.txt` to a temporary script outside the checked-out game and run the exact pinned engine with `--headless --path <isolated_checkout> --script <temporary_script> -- <output_dir>/pose_probe.json` after project import. `fit_preview.py.txt` can be copied and run with `python <script> <isolated_checkout> <output_dir>` (Pillow, NumPy, SciPy) to reproduce deterministic fit assets and offline boards. No game files need editing.

