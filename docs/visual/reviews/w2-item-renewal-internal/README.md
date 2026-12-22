# W2 internal art promotion: Linux gate

This is an internal main-branch promotion authorized on 22 December 2026, not a public release, tag, Windows run, or iGPU claim. This record separates default W2 presentation from future-tier artwork.

## Current W2

- The existing W2 startup remains unchanged. The five exact schema-2 Base weapon IDs `w2_trial_v2_{sword,slingshot,wand,gloves,dagger}` get approved paired held textures and icons from the [art review](https://github.com/rua-den/void-rebirth/blob/90e854979ee37cde78991fd4edf9ba68458ff13f/docs/visual/reviews/item-renewal-20261222/README.md): Sunedge R03, Wooden Slingshot R02, Emberwood R03, Emberguard R04, Shadow Dagger R03. Preserve the previous complete pairs as fallback and preserve the shared W1 files.
- The five Base action cue routes keep the same admission, timings, hit ordinals, placement, and trigger semantics. The Dagger contact gets the selected R02 atlas with R01 fallback, and no other cue atlas or rules change. Previous reviewed PR3 menu art, HUD/wallet/skill/slot icons, chrome and Dagger passive number layout remain.
- Bronze, Silver and Gold are quality, not tier; quality, save/profile IDs and loot do not select art. No weapon or wearable eligibility, unlocked level, rig/transition behavior, progression, hit geometry, damage, balance, drops or save changes are in scope. The Wand stock release is body-side, not at its tip. The R03 held shaft is intentionally slimmer; its improved contrast is not a new scale or socket.

## Owner-submitted Tier III art: review registry only

[Machine-readable source registry](future-tier3-review.json) pins the exact original Git source and both introduced revisions. Canonical v3.4 normal/`--publish` validation checked 29/29 Git files, repacked the atlas, and compared checksums. Independently rendered in Godot 4.8 Linux, 1280×720 and 1920×1080, actual physical 32 px icons, both facings and 12 static marker checks; 0 placement delta. The Crossbow reading improves but its silhouette is still close to Tier II (thresholded silhouette overlap 0.69/0.72); the Knuckle Dusters show a much clearer open shape, using two identical plates registered to separate mounts. No animation, IK, firing, combat interactions, item registration or eligibility pass is implied.

Both source packages declare original artwork and no reference pixels distributed. Their referenced original artwork and source inspiration are not included or independently verified; `rights_verified` remains false in the immutable source receipt. The owner authorized this specific internal task, not a public release or a blanket provenance declaration. This directory contains only evidence links and metadata; no copied T3 sprites, no new action IDs, no inventory entries, and no exported T3 resources. Future character-equipment and action work must be separately scoped. Prior team upscopes and 21 wardrobe items remain review art, not equipped W2 items.

## Verification boundaries

CI, source/pack, and live rendered Linux checks are separate, tied to the exact PR head/tree. A produced Windows archive or a PCK loaded on Linux is not Windows native execution. Physical Windows/iGPU: NOT RUN, waived by the owner **only for this internal-main integration**. No public release or tag is included.
