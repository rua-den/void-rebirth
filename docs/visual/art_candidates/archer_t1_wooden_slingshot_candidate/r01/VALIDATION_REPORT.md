# Validation report — Slingshot R01

- Review disposition: **REVIEW_ONLY**; NEW_GEOMETRY registration candidates only.
- Current pinned vocabulary/rig/export reference: `c3dc43ffde18727b6369dd94c065bf68a0f69021`; original delivery was checked against `912f2f72ddf4334425fbc7a8aa1f1facea68af88`.
- Provenance: same-thread original game assets independently recovered. Generated source SHA-256 verified. No source photo redistributed.
- Structure: **PASS**. The recovered manifest matches all binary hashes; a deterministic fresh pack reproduces the complete 234×164 atlas pixel-for-pixel from the original registered cells. The actual atlas is the recovered original bytes. All four PNGs are RGBA8 and sRGB-tagged; atlas remains the original untagged RGBA8 pack. Minimum transparent margins: fork 8 px, elastic 5 px, pouch 5 px, icon 11 px; atlas rectangles are nonoverlapping and in bounds.
- Registration evidence: fork grip at (52,119), alpha 253; fork anchors (21,27)/(83,27), alpha 253 each. Elastic endpoints (12,13)/(68,13), alpha 255 each. Pouch pivot (24,18), alpha 255. These are painted pixels on virtual art, not approved world-space constraints.
- Boundary: both current main and the art parent have `docs/.gdignore` and a `docs/*` export exclusion. Package only under `docs/visual/art_candidates/`. No runtime registration, IDs, save, rig, combat timing or gameplay references changed.
- Offline read: Y silhouette, bronze highlights and no baked attack effect. At 32px the icon has a compact readable fork shape; the thin elastic and dark grip are watchpoints against the actual HUD/arena.
- Style, Godot import, both-facing fit, movement/action/recovery, physical performance, owner visual approval, and runtime integration: **NOT_RUN**. Offline preview is explicitly labeled; neither historical references nor pixel tests establish the current candidate's game appearance.

Run the exact v3.4 validators from the pinned main checkout:

```sh
python3 -m unittest discover -s "$PINNED_MAIN/.claude/skills/void-production-art/scripts" -p 'test*.py'
python3 "$PINNED_MAIN/.claude/skills/void-production-art/scripts/validate_handoff.py" "$CANDIDATE"
python3 "$PINNED_MAIN/.claude/skills/void-production-art/scripts/validate_handoff.py" "$CANDIDATE" --publish --reference-root "$PINNED_MAIN" --base-sha c3dc43ffde18727b6369dd94c065bf68a0f69021
(cd "$CANDIDATE" && sha256sum -c SHA256SUMS.txt)
```
