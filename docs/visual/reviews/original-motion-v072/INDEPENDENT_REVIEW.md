# V0.7.2 Heroic Slash I — independent verification

- **Tested implementation:** `590a825965087db38c28578e8e5d0424156fc84a` in a detached checkout.
- **A/B control:** `89941f0b762814a8b11e6c2d269fa8f26ac6064b` (V0.7.1). The rolling handoff at `859c79d256aaeecfd583bf0fb6cbb054279edd83` adds only `docs/visual/MILO_HANDOFF.md` to the tested candidate.
- **Technical: PASS. Visual: PASS for the Heroic Slash I pose iteration, with a minor recovery note. Owner approval and production lock: PENDING.** This is not a verdict on Cast, gameplay responsiveness, or the Windows target.

## Visual verdict

**Keep V0.7.2 over V0.7.1.** The old block made the free arm disappear against the front side of the body, like a guard that happened to turn into a sword swing. In the new native 0.32× row, even without the sword, the off-arm opens behind the torso at **0.125 s**, the body extends through **0.225 s**, and the weight visibly settles at **0.340 s**. It reads as a chosen action, not a flinch. This works left and right. The original feet and exact ready endpoint were retained.

| Animation time | Godot observation | Verdict |
|---|---|---|
| **0.075–0.125 s**, load | Taller torso and separated arms are immediately visible; the front leg is less folded than before. The raised forearm briefly reads like a salute without the sword, but the next pose resolves the intention. | Improved |
| **0.125–0.165 s**, lead | Quick step in the *body shape* rather than a foot step: off-arm stays behind, planted feet do not shuffle. At quarter speed the extension accelerates sharply in the middle of this window, but consecutive frames do not show a teleport or hinge reversal. | Pass; keep contrast |
| **0.225–0.290 s**, extension | Clearer separation of free arm, torso and weapon side. The long torso/weapon silhouette and different knee shapes remain distinct in each facing. Sword stays out of the head and main hand stays attached. | Improved |
| **0.340 s**, settle | Silhouette compresses again after extension; body-only is still legible. The sword has an open path back to ready. | Improved |
| **0.383–0.400 s**, return | Tip still sweeps back briskly, and the free arm passes close to the trunk as it folds in. No visible attachment failure, elbow flip, or endpoint twitch at **0.520 s**. The return is the weakest beat, but does not undermine the strike. | Minor note; not a blocker |

Direct Godot rig sampling at 1 ms corroborates the visual judgment, rather than replacing it. At **0.125 s** projected wrist spacing was **30.0 → 175.8 logical px**, and at **0.225 s**, **120.3 → 189.1 px**. Tip peaks at about **3,529 px/s near 0.150 s** (old **3,409 px/s**), and runs **1,444 px/s near 0.390 s** (old **1,343 px/s**). These are speeds, not evidence of a discontinuity; no repeatable snap visible in the captured 60 FPS comparisons. The sampled main hand socket matched the gripping wrist. No Windows/input latency claim.

## Technical verification

| Check | Result |
|---|---|
| Clean Godot import; native lab scene opened as shipped | PASS — pinned `4.7.2.stable.official.ed1daf0bf`, Linux x86-64 X11, Compatibility / OpenGL, Mesa llvmpipe. |
| Three motion smokes | PASS — original 12,346 samples, polish 2,484 weapon samples, heroic zero failures, all exit 0. |
| Ground anchors, ready poses, grip, head clearance, elbow bending, body-only toggle, mirror | PASS for sampled/visible tests. Props were hidden by the existing lab toggle, not by altering the pose. |
| Scope and archived track integrity | PASS — V0.7.1 Run/Cast/Slash JSON matches A/B archive; only `slash_1` clip definition changed. Other 32 clips, both drill definitions, Slash key timestamps and source rig unchanged. No gameplay, combat, hitbox, save or menu changes. |
| Canonical gameplay | PASS — 428 gameplay cases across 17 suites, F00 GUT 2/2, F00 headless scene and F14 normal launch. |
| Native Windows, actual gameplay use of lab pose, final art lock | NOT_RUN / owner pending. |

## Evidence and next action

[Godot A/B MP4](VOID-V072-Heroic-Slash-Godot.mp4) · [Right native gameplay row](Slash-native-right.png) · [Left native gameplay row](Slash-native-left.png) · [Subphase keyframes](Slash-keyframes.jpg) · [Execution record](EXECUTION.txt)

MP4 starts: **0.000 s right 1×**, **0.967 s right 0.25×**, **3.483 s left 1×**, **4.450 s left 0.25×**. Each segment includes the entire one-shot and terminal hold; cut only between conditions. Video renders the complete two-scale lab; the native boards crop the true 0.32× row without resizing.

**Handoff:** Keep this Slash version for owner comparison. If the owner wants another Slash touch, tighten only the wrist/free-arm return at **0.383–0.400 s** rather than undoing the bigger pose contrast or changing strike timing. Otherwise, after owner acceptance, the next productive pass is Cast's off-hand separation at **0.317–0.350 s**; keep Run unchanged. No implementation modifications, authored assets, or main merge in this review.
