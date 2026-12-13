# Production cutout acceptance

## Deliverables
- Original owner reference (or accessible immutable evidence), source and derived SHA-256, provenance and usage authorization; proposed vs approved visual lock.
- Editable art source, transparent RGBA PNG parts or atlas, layout manifest, neutral assembled preview, asset notes; optional explicitly marked compressed prototype variants.
- Rig scene with stable part IDs, bone hierarchy, rest transforms, pivots, anchors, layer order and animation state library; isolated preview scene.
- Evidence from actual engine: import/parse exit code, preview run, state controls, screenshots at neutral/attack/game scale, continuous animation recording, regression checks if gameplay integration occurred.

## Check gates
1. Source: exact reference accessible; art rights and provenance documented; no substitute stock or third-party character.
2. Structure: all part regions inside atlas, valid pivots, transparent pixels at silhouettes, no stale references, stable attachment IDs. For a production atlas require padding/extrusion and clean alpha edges; a prototype may disclose limitations.
3. Fidelity: compare head/body ratio, shape, palette, lighting, hand/foot design, eyes and silhouette to owner reference. Compare at final game size as well as zoom; do not promise pixel identity after pose changes.
4. Motion: cycle idle/run/attack/dash/hit/death; inspect elbows, knees, shoulders, wrist, ankle, overlap, silhouette, ground contact and recovery. No detached limbs, baked background, or motion only from translating a single static image.
5. Boundary: no change to project main scene, simulation, collisions, save, combat timing or balance in the isolated lab. Confirm exact changed-path list.
6. Handoff: record base/head, tool versions, commands, exit codes, PASS/FAIL/BLOCKED/NOT_RUN per criterion, evidence, limitations and owner decision. Owner approves actual appearance before expanding or merging.
