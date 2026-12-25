# VOID / R01 sprite review

**REVIEW_ONLY.** This is the R01 Kane and the eight R01 enemies used in the Wave 1 experiment, not the later Kane R2 design. It adds source, portable review scenes and evidence under export-excluded docs. Starting the actual game still uses its existing integration. No combat actors, saves, progression, encounter spawns, original motion clips or equipment damage were changed.

**Pictures:** [Attack lineup, native Godot](cast-attack.png) · [Walk lineup, facing left](cast-walk-left.png) · [Signature poses](cast-signature.png) · [Nine contact poses, 1:1](gallery-attack.jpg) · [Nine travel poses, 1:1](gallery-walk.jpg) · [Kane movement](kane/poses.jpg).

## What was needed and what exists now

Originally each enemy had a single R01 facing cell. Stock EnemyView movement and mirroring did not add drawn poses. Original R01 Kane mounted just the existing candidate face and core over its animated stock body. Required enemy states below come directly from the eight stock scenes on the Wave 1 branch (base 44e17ebeb173dcbf15f5d1c3fda150c5f479ac0b). The same eight scene files and locked rig/motion sources were unchanged on inspected main c6885eee2aead63ef62a58c78d97203f46551fb6.

| Actor | R01 rest height | Actual scene clips covered | Distinct body keys | New ImageGen keys | Visual proof |
|---|---:|---|---:|---:|---|
| Swarmer | 58 px | common 5 | 12 | 11 | [motion](swarmer/motion.mp4) |
| Grunt | 78 px | common 5 | 12 | 12 | [motion](grunt/motion.mp4) |
| Spitter | 85 px | common 5 + windup | 13 | 12 | [motion](spitter/motion.mp4) |
| Shieldbearer | 112 px | common 5 + windup | 13 | 13 | [motion](shieldbearer/motion.mp4) |
| Brute | 132 px | common 5 | 12 | 11 | [motion](brute/motion.mp4) |
| Mire Matron | 135 px | common 5 + windup | 13 | 12 | [motion](mire_matron/motion.mp4) |
| Hollow Warden | 175 px | common 5 + enrage | 13 | 13 | [motion](hollow_warden/motion.mp4) |
| Quarry Colossus | 210 px | common 5 + windup | 13 | 12 | [motion](quarry_colossus/motion.mp4) |
| **Enemy total** | | **45 actor/clip pairs** | **101** | **96** | [render receipt](validation.json) |

Common five are **idle, walk, attack, hurt, death**. Idle has two different body keys, walk has four and attack three (load/contact/settle). Hurt and death reuse a neutral where appropriate; there are one hurt key, two death keys and one special key only where the original scene calls for it. A mirrored facing, an output video frame, a repeated rest or a holder transform is **not** a newly drawn pose. Right/left share one texture via node mirror.

**Kane (≈96 px).** [Motion film](kane/motion.mp4) · [registered layout](kane/layout.json) · [native run](kane/native-run.png). Reuses the original R01 head and detachable chest-mark overlay; 12 individually generated accepted sources fill the other slots in the 512×512 atlas. Original 13 slot rects and axes, 15 bones and 17 mounts preserved; no equipment or activated effects in the body. The early torso draft with the duplicated chest mark is superseded and is not part of the accepted 12.

**112 accepted new ImageGen sources:** 96 monster body poses + 4 separate props + 12 Kane parts. Five monster neutral keys and the old Kane face/core are deliberately reused, not claimed as generation. Grunt, Shieldbearer and Warden required new unarmed rest keys so externally held props do not get baked in. The [equipment pack](equipment/props.jpg) holds a separate cleaver, shield, pole and sword. 51 manually marked grip poses across them. Equipment is visual only; fit, occlusion and blade paths still need owner review. Tested orientations include a correction to stop the Warden sword dipping into the floor during the walk.

## Check or play it locally

From this branch's repo root, use Godot 4.8 Standard and Python with Pillow:

    python docs/visual/art_candidates/r01-sprite-review/qa/validate_review.py
    python docs/visual/art_candidates/r01-sprite-review/qa/stage_review.py
    godot --headless --path . --import
    godot --path . res://_r01_sprite_review_local/review_gallery.tscn

The staging script makes a **new untracked review folder** and refuses to overwrite. It copies only runtime textures, small configs and visual scene resources. Do not commit the staged folder. Docs stay excluded from default export. Each enemy subfolder has its own scene, SpriteFrames resource, atlas, unchanged ImageGen source files and registration/clip manifest. The Kane scene extends the existing presentation rig; it belongs in this repo and is not a standalone game. In the gallery, 1–6 select idle/walk/attack/hurt/death/signature, F mirrors the cast, Space pauses. Actors without a signature show idle.

## Evidence and limits

- Godot **4.8 Standard Linux / GL Compatibility / llvmpipe**: 1,371 native **enemy** frames over 45 clips with both facings each. All eight packed scenes reopened and all native clip names/counts were checked.
- Kane: **35 locked motion entries** (33 motions + two drills), three phase samples per entry in each facing; **105 screenshots**. Seven representative full clips rendered to **143 frames at 30 fps**. Each sample checked the live skeleton and 13 painted atlas parts. The independently loaded packaged scene also sampled 70 entry/facing combinations. The shared gallery subsequently loaded all nine **delivered scenes** together in six modes × two directions. Shared gallery screenshots are real raw Godot pixels, not assembled sprites.
- The two JPG contact/travel grids crop actual captures at 1:1; [per-crop provenance](gallery-sources.json). Individual actor poses.jpg is a **fit-to-grid contact sheet**; large poses are shrunk to fit, so use the native film, gallery or 1:1 grids for scale.
- Largest readable cues: Swarmer's hooked claws, Shieldbearer's shield, and Colossus's amber shoulder. At actual size Kane's near-black limbs and small core have considerably less contrast than the monsters. Independently drawn limb volumes vary across some keys, most visibly the Matron; the four-key walks are not equivalent to production in-betweens. Proposed ground/hand registration does **not** establish final foot planting, hit timing or combat collision.
- **NOT RUN / not approved:** battle wiring for these new pose resources, combat contact, device performance on Windows/RTX A1000, human visual acceptance, or rights clearance for the pre-existing R01 monster masters before they entered the repo. Original clip durations are retained; uniformly distributed pose keys in the reviewer are not new authored attack event times. Existing projectile/FX channels and attack authority stay separate.

Review commit chain (source packs): Swarmer 6a2ce2f, Spitter 0013db6, Brute 46d18d8, Matron 35a3bd3, Kane c183778, Colossus 7ce933b, separate props 47a3a9a, Grunt af19f7b, Shieldbearer 93fd47b, Warden b898f94. No merge to main.
