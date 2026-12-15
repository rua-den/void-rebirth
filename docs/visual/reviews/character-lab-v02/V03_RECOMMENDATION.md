# V0.3 recommendation: B

**B. Redraw high-resolution modular production assets while preserving the current rig contract and original concept.**

V0.2's Godot output proves the current architecture can express a distinct strike without effects, keep a fixed floor origin and replay mirrored poses. It does not hide the main bottleneck: reused low-resolution front cutouts separate visually around the shoulders and knees, and a genuine side head exposes the front-view torso mismatch. Keep the structural wins rather than redo the rig or add a second animation pipeline.

1. Build **one** Main Stickman production asset proof: clean front and directional body parts from the exact owner reference, with editable source, transparent lossless RGBA, overlap under cuffs/shoulders/knees and padded atlas edges. Preserve the 15-bone topology, 14 body roles, 8 named anchors, rest coordinate frame and pivot meaning.
2. Validate one Run contact cycle and one Attack at 0.22/0.34/0.48 s, in both directions. At 98 px, require a clean silhouette, a readable leading fist, and visibly planted support during its declared phase; at close-up require no obvious seam gap, harsh border or pose-dependent detachment. Retain V0.2's Death/UI clearance and focused-Space checks.
3. Repeat independent checks on the new exact SHA, record native Windows motion before calling device readiness, and obtain explicit owner approval. Do not add classes, gameplay mechanics or merge as part of this proof.

The existing cutout is useful as a known-good test fixture for the motion/rig contract. Replace its art only after private side-by-side review; don't mistake the reference redraw for a sprite implementation or the test marker for real equipment.
