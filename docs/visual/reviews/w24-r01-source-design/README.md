# W24 — Remaining R01 source briefs and immutable reference frames (2026-12-31)
 
**Design checkpoint only.** No new original was created or fitted. No runtime changes and no acceptance claim. The first and only Charger ImageGen request after the owner-authorized source archival returned HTTP 429 `usage_limit_reached`; provider reset timestamp `1798704990` (2026-12-31 15:16:30 ICT). Do not repeatedly call the provider before this time. Do not replace with any other provider/procedural redraw. The four recovered originals were archived by the source owner at `f6332f2a6d00d9adf63dcd542a36ca85b5d55227`; do not redraw them.

The nine entries in [briefs.json](briefs.json) represent exact remaining IDs without identified original art after checking main, draft stack PR70–73, historical review assets and Library. Main may advance independently. Recheck the roster and source directories from actual main before each call, ensuring there is no concurrent or already-completed source. Keep source candidates separate from fitted runtime art. A visual source can be imperfect and still must be archived, with a HOLD verdict instead of claiming acceptance.

## How to use

1. Open the target native reference frame in `references/` (not a pose sheet to import), and the target's listed style reference assets at pinned commit/blob. Confirm exact labelled row, large right-facing first column; never use a different row. Native identity outranks any stylization. All six native frames are original untouched 1920×1080 Godot captures at the historical procedural-profile stage. The matching source SHA256 values in `briefs.json` were checked against the workflow's `ALL_NATIVE_PNG_SHA256` reference file. Only the historical W24 roster stage is evidenced here, not a newly fitted R01.
2. Construct one prompt from `common_prompt` and the target entry's `identity`, `palette`, `rows`, `avoid` and `reference_row`. Pass the actual two or three reference bitmaps, face consistently right. The host names and required host-part list describe the current animation scaffold; they are not a new runtime manifest. Review separability and identity. Respect quota; do not use a different generator.
3. Save the exact returned original PNG immediately to the user's repo in an isolated source-only branch (not runtime branch), with source hash and `SOURCE.md`: generator, time, byte count, native/approved style reference hashes, prompt, and source-only verdict. Do not regenerate if delivery fails. Dev will cut, alpha-clean, map rects/pivots, bind to existing parts, and record derivation separately. Do not embed a full assembled pose into one texture area as a substitute for modular limbs.
4. QA compares actual Godot framebuffer at both facings/normal and close scale, original warnings, attack phases, contact, death/fallback, stock skin, and exact reviewed tree. For stationary rifts use animation-independent root mounts (not fake limb animation). Gameplay, reward/save, existing attack timing and physics stay untouched. Full performance test only once the whole roster qualifies.

## Order and references

| # | ID | Host | Native archived reference | Identity checkpoint |
|---|---|---|---|---|
| 1 | `charger` | brute | [charger](references/charger.png) | top labelled CHARGER |
| 2 | `caster` | spitter | [canopy_pair](references/canopy_pair.png) | top labelled CASTER |
| 3 | `briar_hart` | mire_matron | [canopy_pair](references/canopy_pair.png) | bottom labelled BRIAR_HART |
| 4 | `weeping_stag` | hollow_warden | [stag](references/stag.png) | sole labelled WEEPING_STAG row |
| 5 | `phaser` | grunt | [void_pair](references/void_pair.png) | top labelled PHASER |
| 6 | `rift_keeper` | shieldbearer | [void_pair](references/void_pair.png) | bottom labelled RIFT_KEEPER |
| 7 | `lesson_rift` | grunt, hidden body | [rifts](references/rifts.png) | top labelled LESSON_RIFT |
| 8 | `herald_of_the_void` | quarry_colossus | [herald](references/herald.png) | sole labelled HERALD_OF_THE_VOID row |
| 9 | `encounter_rift` | grunt, hidden body | [rifts](references/rifts.png) | bottom labelled ENCOUNTER_RIFT |

Source evidence: [Godot historical exact CI run 52559254552](https://github.com/rua-den/void-rebirth/actions/runs/52559254552), source `c5ef03ea2a093cff6312ea57f02e0b29d4afc3b5`; art contract [W24 R01 Part Atlas](../../../maintenance/W24_R01_PART_ATLAS.md), `docs/maintenance/ENEMY_OVERHAUL_STATUS.md`, `game/presentation/enemies/rig/roster_clarity.gd`, `frontier_enemy_art.gd`, `rank_enemy_art.gd`, `rust_enemy_art.gd`; per-host `*_part_atlas.gd` and native scenes. Six reference images are documentation evidence only, with `.gdignore` to prevent Godot import. No generated new art in this checkpoint.
