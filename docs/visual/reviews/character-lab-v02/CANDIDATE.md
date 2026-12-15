# Character Lab V0.2 — candidate implementation, not approval

Role: Developer. Base: `0414607a146c06dca4ef57783cdb272aa038e5f9` (Milo review tip). Scope: lab assets, scripts, validator, and documentation only. Preserve all concept-v1 files, original reference, normal launch and gameplay. The owner specifically asked to upgrade and test before replacing the concept.

## Findings addressed in candidate
| Prior finding | Implementation | Verification |
|---|---|---|
| P1 directed strike | Retarget run/attack/dash; profile head from original; rear-depth layers and main-hand extension | Offline key and FK checks PASS; engine/visual NOT_RUN |
| P1 floor and UI | Opaque-texel support projection, fixed ground marker, constant 1.75x stage fit | Offline support envelope PASS; exact Godot visual NOT_RUN |
| P2 run | Alternating directional stride, grounded treadmill, flipped far boot | Offline run foot contact PASS; side-body/seams still OPEN |
| P2 focus | Consume Space press/release before GUI | Expanded engine regression implemented; NOT_RUN |
| P2 schema | Manifest v2 root, parent/layers, slots, variants and hashes; keyed motion JSON | Static schema/clip checks PASS; expanded Python validator/engine retest required |
| P3 provenance | Correct detected WebP source and keep 98px compact scale | Documented |

## Executed author-side evidence
- Repository data static checks using the staged manifest/motion: 14 disjoint regions, 15 bone IDs, eight slots, six clips, 30 keys. All finite keys, parent order, valid offsets, increasing times, loop closure and adjacent rotation deltas <=180 degrees. An earlier rejected key set exceeded 180; adjusted before staging.
- Forward-kinematic key checks from staged data: main-hand X travel wind-up to strike **138.84 logical units**, main-hand X ahead of off-hand at strike **126.67**, opposite foot-joint X separations at run contacts A/B **141.42 / 81.41**. These are presentation geometry, not damage/range.
- Author-side Pillow check on exact-hash committed atlas and profile: all 14 pivots covered by visible alpha; all support regions nonempty; bytes match declared SHA-256. Independent offline reconstruction of the same pose recipes (not the Godot scene), sampled 390 frames at 60 Hz: max grounded height 326.38, max horizontal half-extent 228.97, max run foot-support gap 0.000000. Safe fixed close-up cap selected 1.75x; margin relative to 592x502 stage.
- Godot executable absent from author container; git/curl network DNS blocked and pinned archive unavailable through permitted download. **Engine import, smoke, graphical capture, focus, actual floor render, full regression and owner approval NOT_RUN**. No claim that the new code has run. Run the checked-in expanded validator and smoke against exact candidate before approval.

## Retest
1. Run the checked-in validator on the committed WebP and optional exact-hash PNG if available.
2. Clean import with repository's pinned Godot; execute the expanded smoke script; inspect exit codes and errors. Verify both focused and unfocused Space, exact strike poses, ground marker, contact, mirrored view, death and constant zoom.
3. Capture continuous live animation at 98px and close-up. Compare against the original owner master, not a new concept. Assess visible joint seams, side-body silhouette and strike force separately from math checks.
4. Independent tester records exact candidate SHA; owner approves actual result. If FAIL, iterate on this branch. No concept replacement, class expansion, integration or merge until owner decision.

## Remaining blockers
Compressed front-body cutouts retain hard seams and limited resolution. V0.2 adds a real side head, not side/back body art, and does not satisfy the full production artwork gate. The candidate is REVIEW, not VERIFIED.
