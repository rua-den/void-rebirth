# Production asset acceptance

## Deliverables
- Actual owner reference or immutable evidence, source and derived hashes, provenance and usage authorization; proposed versus approved registration.
- Original prompt/source (if available), transparent RGBA PNG cells, icon where applicable, deterministic atlas and manifest, offline preview and validation report. Keep editable source and non-runtime guide separately. Candidate package is not an automatic import or promotion.
- For a new body or motion task: rig/pose manifest, approved bone/part IDs, rest transforms, pivots, anchors, layer order, motion IDs and phase mapping; isolated preview scene only as authorized.
- For VFX: ordered frames, cue key, anchor, layer, scale, durations and phase binding; no implied hitbox or damage.

## Gates

Candidate intake to art/production-assets requires source/provenance, structure, pinned vocabulary, export boundary and binary verification. Fidelity, engine, performance and owner approval are promotion gates, not intake blockers. Mark missing or failed checks honestly. All candidates are REVIEW_ONLY; do not wait for prior candidates to pass before generating new ones.
1. Source: exact reference accessible where required; art rights/provenance documented. Original design rather than unauthorized reuse of another game's asset.
2. Structure: strict PNG RGBA, dimensions and alpha margins, valid pivots/mounts, nonoverlapping in-bounds rectangles and no dangling paths. For new production atlas review extrusion/filtering; existing lock validators remain required for legacy registrations. Geometry does not prove painted grip or style.
3. Fidelity: compare locked silhouette/palette/pose/grip at actual game size and close-up. Verify paired pieces, semantic grip, clipping and layering. No unsupported claim of exact fidelity.
4. Engine: pinned Godot import and real preview with idle/run/attack/cast/recovery/cancel and both facings; no foot slip, detached hands, occluded eyes, mismatched contact. Check 1080p/720p and actual cue trace. Native performance separate, not implied by offline preview.
5. Boundary: no gameplay changes or scene/default-renderer change in art-only task. Validate changed-path allowlist. Preserve shared rig and action authority; don't copy legacy lab into runtime.
6. Handoff: base/head when applicable, hashes, tool versions, commands/exits, PASS/FAIL/BLOCKED/NOT_RUN per gate, evidence and limitations. When web has no Godot or repo, return structural candidate with native fit and owner approval NOT_RUN. Explicit owner approval of the displayed preview is sufficient for appearance approval, not fit or runtime promotion. Owner approval and exact-revision native checks are required before promotion, not before batching candidates.
