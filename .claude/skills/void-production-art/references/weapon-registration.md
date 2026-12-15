# Weapon registration gate v3.4

Before generation pin main and retrieve `docs/v1.0.1/ASSET_ANIMATION_LOCK.md`, `docs/visual/CHARACTER_BASE_LOCK.md`, `tools/visual/warrior_atlas_pilot/lock/gear_lock.json`, its `templates/*.png` and actual gameplay screenshots. Read runtime rig and equipment transforms; do not treat the old lab as runtime approval. The source of truth is the pinned repository, not this snapshot. Use a fresh revision for every changed asset; never overwrite r01.

## Exact lab variant route (default for the existing Warrior Sword pilot; other lab cells only for explicit compatible skins)

| Part | Cell px | Pivot px | Rotation deg | Scale | Mount |
|---|---|---|---|---|---|
| sword | 125x305 | 65,237 | 90 | 0.32,0.523 | main_hand |
| bow | 111x300 | 30,154 | 0 | -0.4,0.47 | main_hand |
| glove_r | 165x213 | 66,58 | -90 | 0.16,0.17 | main_hand |
| glove_l | 165x213 | 92,58 | -90 | 0.16,0.17 | off_hand |

Use the actual template silhouette and grip for ImageGen, then normalize into its cell without stretching or moving mounts. Use the lock's authored render scale (which may be anisotropic); do not replace it with uniform scale. Keep bowstring separate, blank corridor from the actual lock, exact endpoints from lock. Explicit paired gloves, anatomical R/L, mirror exactly once. Preserve shape at alpha threshold 64, bbox delta <=5 px and IoU >=0.78; apply new atlas padding separately, never crop a locked cell to fit. Run `python scripts/check_weapon_lock.py CANDIDATE_DIR PINNED_LOCK_DIR` and the upstream lock validator when claiming exact compatibility. If the design cannot fit, revise the art or declare NEW_GEOMETRY / REVIEW_ONLY, not a compatible skin. Record command, result and lock/template hashes. Offline exact compatibility is not native fit.

## New geometry (new class designs or families without an approved production master)

Owner direction: rework the existing Warrior Sword to the exact lab geometry; retain Archer Woodcrest Bow, Brawler Emberguard Gauntlets, Wizard Emberwood Wand and Assassin Shadow Dagger r01 as new-geometry review candidates. The Bow/Gloves lab cells are optional compatibility references, not an approval of those new designs. Do not regenerate these assets solely because they differ from legacy geometry. When a family gains an approved production master, use its exact geometry contract for subsequent skins; do not silently change it. Do not invent approved registrations. Use current named mount, measured opaque grip and world footprint relative to locked hand/body; record cell, transform, source and rationale as provisional. At root render scale 0.32, estimate projected opaque extent using the registered scale, then inspect against actual normal camera (1080p and 720p). Wand: thicker readable shaft, compact contrasting violet/metal focus, no aura or oversized staff. Dagger: distinct short blade and legible grip, restrained Tier 1 detailing. Bow: retain readable limb width and separate string; Bow is Rank I family, not Base Slingshot. Preserve dark outline and broad material planes, controlled warm metal and violet accents, no photoreal textures. Do not impose these aesthetic recommendations as approved gameplay tuning.

## Required preview and disposition

Review sprite/icon at native size and 32px UI; compare both facings with locked body at normal camera, idle and attack/cast contact, grip/layer/alpha and silhouette. Label any composite OFFLINE; do not call it a Godot capture. Record observed risks (thin geometry, tiny icon, clipped grip); correct obvious visual defects before sealing revision. If actual template pixels, rig comparison or engine unavailable, record the corresponding NOT_RUN/BLOCKED; candidate publication can still proceed with honest metadata, but runtime promotion is HOLD. A new geometry registration requires independent fit and owner approval before becoming a lock. No automatic merge, no rig changes, no asset ZIP by default.

## Machine gate
Every new weapon publication declares `handoff.weapon_geometry`: `route` (`EXACT_LAB_VARIANT` or `NEW_GEOMETRY`) and `rationale`. Exact variants record `lock_sha256` and `parts` from `check_weapon_lock.py` output; the publish validator reruns the check on pinned reference bytes. For a legacy family deliberately using new geometry (including new Archer/Brawler designs) set `legacy_deviation: true`, preserve candidate registration, and never mark it runtime-integrated. Do not use the deviation route as a shortcut for failed exact-skin work. New geometry needs measured fit before promotion. Existing sealed revisions are historical; do not rewrite them.
