# Rank II and Rank III class skills (V101-D123 to D133)

Original proposal written 2027-01-01 against local `main` `6c767956`. **Current status (2027-01-02 ICT, S0): approved mechanics and numerical freeze; not implemented.** Owner approved the direction, existing EXP curve and gates, 1-SP advance at each promotion, Full HD master and phased execution. The [S0–S7 implementation plan](../superpowers/plans/2027-01-01-ascension-skill-identity.md) and [S0 numerical freeze](../superpowers/plans/2027-01-01-ascension-numeric-review.md) supersede conflicting details below, with **OK_TO_PILOT** after independent review and baseline tests. All authored ability numbers remain temporary tuning; new-skill runtime efficacy and balance remain unmeasured.

The 30 stable IDs and EN/VI names in section 4 are retained. The original prose proposal is historical input; use the reviewed S0 JSONL as the authoritative provisional typed inputs (including exact timing, targets, modifiers and aliases) rather than inferring missing numbers from section 4. This document replaces the "no new skill IDs" choice of [V101-D98](RANK_II_III_PLAN.md).

## 1. What existed at the original proposal baseline

### 1.1 Catalog and tree

- Five classes, three branches each, one branch per weapon family; each row is active, passive, active, capstone: `game/content/skills/v101_skill_catalog.gd:8-49`. Nodes are built by `for_class` (`:64`); the save projection lists every non-core node (`:94`).
- 65 nodes: 5 core passives, 30 actives, 15 passives, 15 capstones. A full class tree costs 90 SP (`tests/unit/V101_LOOP_SKILLS/test_skill_learn_costs.gd:50-51`).
- Rank and cost constants: actives and passives have 5 ranks costing 1, +1, +2, +2, +3 SP (9 total); a capstone costs 3 SP and 1 book: `game/domain/skills/skill_node_def.gd:12-16`.
- Row gates: levels 31, 40, 50, 65 and branch SP 0, 3, 6, 10; kinds per row: `skill_node_def.gd:19-21`. A live capstone opens at level 60 (`:17`). No node has a rank requirement.
- The tree validator requires every branch to have exactly `ROW_KINDS.size()` rows and reads the capstone from row 4: `game/domain/skills/skill_tree_rules.gd:72-120`.
- Combat data: `DEFINITIONS` (30 actives, 15 passives) and `UPGRADES` (15 capstones) in `game/content/skills/v101_skill_combat_catalog.gd:27-382`. Branch synergy is x1.15 (`:24`). A skill without a definition cannot be learned (V101-D61).

### 1.2 Unlocks, ranks, skill points

- Rank table: Rank II is entered at level 80 with 3 class slots, Rank III at 150 with 4 slots and cap 200: `game/domain/progression/rank_rules.gd:29-37`.
- Promotion gates: V101-D91 and D92 (`docs/v1.0.1/RANK_II_III_PLAN.md:58-63`).
- Skill points are derived: `clamp(level-30, 0, 50) + clamp(level-80, 0, 70)/2 + first clears of areas 04-08`: `game/domain/skills/skill_point_ledger.gd:8, 43-60`. Nothing is earned above level 150, so today every Rank III character can max all 90 SP.
- `restore` rejects a row whose saved `skill_points` differs from earned minus spent (`skill_point_ledger.gd`, `restore`); `learn` checks level, branch SP, capstone target, points and books (`:165-189`). Rank is stored in the ledger but no gate reads it.
- The runtime recomputes `skill_points` after level-ups, promotion and offline settlement: `game/application/composition/v101_profile_runtime.gd:1314, 2143, 2169-2175, 2419`.
- Skill Books: at most 3 per character, from first clears of areas 06, 07, 08: `game/persistence/v101_profile_save_codec.gd:43, 577`.

### 1.3 Slots and auto-cast

- Slot count comes from `RankRules.class_slots`; no duplicates, actives only: `game/domain/skills/skill_loadout_rules.gd`.
- `AutoCastPhase` keeps only affordable slots, then casts the first in slot order that has a target: `game/application/simulation/auto_cast_phase.gd:121-167`. A cheaper later slot therefore spends the resource an expensive earlier slot is waiting for.
- With saved tactics, `TacticsPhase` computes a block reason per slot (`game/application/simulation/tactics_phase.gd:71`) and `tactics_evaluator.gd` falls back to the first unblocked slot in `class_1..class_4, weapon` order (`game/controllers/idle/tactics_rules.gd:7-8`).

### 1.4 Delivery support

- `ClassSkillCompiler` supports: targeted utility, traverse melee, self Haste, single-hit lunge, and instant areas (circle, cone, line, ring; self-centred or target-placed; follow; multi-hit; zone): `game/application/skills/class_skill_compiler.gd:79-90, 218-265`.
- `ActionDef` already implements chain hops, facing-relative shape offsets, blink-to-target, dash-along-a-line and per-final-hit statuses, used by weapons, bosses or capstone upgrades, but a class skill row cannot ask for them (`game/domain/combat/actions/action_def.gd:286-362`; `game/content/definitions/v101_w2_base_weapon_content.gd:483-490`).
- Statuses are slow, burn, stun (max 30 ticks), armor break and haste: `game/domain/combat/status/status_def.gd:11`. There is no shield, heal or damage-reduction status, and this plan adds none.

### 1.5 Save schema

- `SAVE_VERSION = 9`: `game/persistence/v101_profile_save_codec.gd:13`. Rows hold `learned_skills`, `skill_loadout`, `skill_points`; learned ids must be in the catalog projection for the profession (`:530-575`). The item codec also lists accepted versions (`game/persistence/v101_item_wire_codec.gd:10`).
- One copy of the previous v2 and v8 save is kept before it is rotated away: `game/persistence/profile_save_store.gd:410`.

### 1.6 What the UI shows

- Skill names are Title Case of the id: `game/presentation/screens/skill_build/skill_build_model.gd:118`. Effect text is generated from the combat definition: `:255`.
- Vietnamese strings are `English|Vietnamese` rows in `game/presentation/ui/shared/vietnamese.gd`.
- The skill build screen draws one tier per branch row (`skill_build_screen.gd:703-709`) with a fixed set of gate cells (`:1054`); the current layout is built for four tiers (V101-D117).
- Icons load `assets/ui/skills/<skill_id>.png` only for catalog ids (`game/presentation/ui/icons/skill_glyphs.gd:4`). VFX looks are keyed by action id with a generic fallback (`game/presentation/fx/skill/skill_fx_table.gd`).

### 1.7 Other unfinished skill work

Nothing is authored but uncastable: all 30 actives, 15 passives and 15 capstones have data. The gaps are these.

| # | Gap | Evidence |
|---|---|---|
| U1 | The 5 core passives show a name and no description, although their effects are applied in combat. | `skill_build_screen.gd:1008`; `effect_text` returns empty without a definition (`skill_build_model.gd:255`); effects: `game/content/classes/v101_class_catalog.gd:23-63`, applied at `game/application/composition/v101_loadout_transaction.gd:44, 82`. Their rank-1 text is also empty in `docs/board/data.json`. |
| U2 | Weapon skills (normal, active, passive, mastery) are missing from `docs/board`. | `tools/board/dump_board_data.gd:164-170` walks class trees only. |
| U3 | The sword, slingshot, wand, gloves and dagger weapon actives have no name ("Sword active skill"); no weapon passive has a name. | `game/presentation/mvp/skills/v101_active_skill_facts.gd`, the `label` map in `_build`. |
| U4 | The planned mastery stages S2 to S5 (behaviour variants, passive x2, signature every Nth normal) were never built; only the numeric mastery 40 and 80 evolution exists. | `docs/v1.0.1/continuous-loop/SKILLS_AND_WEAPONS.md:170-203` against `game/content/skills/v101_weapon_evolution.gd`. Not part of this plan. |
| U5 | A comment says no live path reads the class catalog; it is read live. | `v101_class_catalog.gd:6`. |
| U6 | Skill Book source text is hardcoded to three boss names. | `skill_build_model.gd:171-173, 226`. |

## 2. Shape (proposal)

Each of the 15 branches would gain two actives: **row 5, a Rank II active**, and **row 6, a Rank III ultimate**. That is 30 new skills, 6 per class; each class would then own 12 actives for 4 slots.

| Row | Kind | Rank | Level | Branch SP | Ranks / cost |
|---|---|---|---|---|---|
| 5 | active | Rank II | 80 | 14 | 5 ranks, 9 SP |
| 6 | active (ultimate) | Rank III | 150 | 18 | 5 ranks, 9 SP |

The starting shape offered "ultimate active or capstone". Active is chosen because a capstone needs a Skill Book and a character can only ever hold 3, and because slots 3 and 4 need more actives, not more upgrades.

## 3. New mechanics

### 3.1 One new primitive: auto-cast reserve (proposal)

A new `ActionDef.auto_reserve` flag (does not exist today), set on all 15 ultimates. Rule: while a flagged class slot is off cooldown, has a legal target and is **only** short of resource, auto-cast would not cast any **later** class slot. Earlier slots and the weapon active are unaffected. Manual casts and explicit player tactic rules are unaffected; only the tactic fallback honours it. Without this, cheaper skills starve a 70 to 100 cost ultimate (section 1.3). The player controls it through slot order: ultimate in slot 1 saves up; ultimate in slot 4 spends only what is left.

Tests (new, `tests/unit/V101_RANK_SKILLS/` and `tests/integration/V101_RANK_SKILLS/`): flagged slot 1 accumulates and then casts; no hold when on cooldown, out of reach, stunned, or (self haste) already covered; unflagged loadouts cast the same ticks as before; earlier slot still casts; weapon active still casts; tactic fallback holds the same way; `duplicate_def` keeps the flag; deterministic over two runs.

### 3.2 Compiler data keys for mechanics that already exist (proposal)

These would be new optional keys in a combat row, read by `ClassSkillCompiler`. They add no combat rule and no branch on a skill id (R05).

| Key (does not exist today) | Sets existing `ActionDef` field | Used by | Tests |
|---|---|---|---|
| `offsets` | `area_shape.repeated(...)`, facing frame, max 8 | 5 skills | union hits a body once; rotates with aim; over 8 rejected |
| `final_statuses` | `final_impact_statuses` | 5 skills | only the last hit applies it; single-hit row rejected |
| `chain` (`radius`, `falloff_bps[]`) | `chain_radius`, `chain_coefficients` (falloff x first-hit value) | 3 skills | hops pick unvisited foes; one foe gets one hit; synergy reaches hops |
| `blink_offset`, `blink_behind` | `area_blink_offset`, `area_blink_behind`, movement lock | 3 skills | caster lands inside the arena; behind flag puts the hit at the rear |
| `traverse_line` | `traverse_line`, movement lock | 1 skill | dash stops at the arena edge; foes on the line hit once |
| `auto_reserve` | new field from 3.1 | 15 skills | compiled flag present at every rank |

Each key also needs a rejection test for a malformed row (R04), and one data-only variant test (R02). If `traverse_line` proves costly, `brawler_bull_charge` can use the existing lunge and the key is dropped.

## 4. Skill table (proposal, all numbers temporary tuning)

The original table below defines the stable IDs and localized names. For execution, the [S0 frozen typed rows](../superpowers/plans/2027-01-01-ascension-numeric-review.md#frozen-typed-rows-t-not-live-data) and recorded interpretation/rulings take precedence over the historical prose proposal's missing or ambiguous numeric fields. No new runtime behavior is claimed here.

Reading the table: coefficient `14000 +1500` means 140% at rank 1 and +15 percentage points per rank (10000 = 100%; physical attack, or magic attack for the wizard). "cd" is cooldown in seconds (60 ticks each). "t" is ticks. "Hit" is the tick of each impact. Cost is in resource points out of 100. Branch synergy x1.15 applies as today. Every id is `<class>_<skill>`.

Icons are existing files in `assets/ui/skills/` and VFX are existing look keys in `skill_fx_table.gd`, both reused through an alias (proposal, section 7, S5). No new art.

### 4.1 Warrior (Rage)

| id | EN / VI | Branch · unlock | Cost · cd | Targeting, delivery, effects (rank 1-5) | Keys | Icon / VFX placeholder |
|---|---|---|---|---|---|---|
| `warrior_lunging_thrust` | Lunging Thrust / Đột kích | sword · II, Lv.80 | 35 · 12 | Lunge to a foe within 120 (contact 30, 12t), hit 16; 20000 +2000; armor break 20% 4 s. | none | `warrior_rending_slash` / `brawler_iron_rush` |
| `warrior_heaven_cleave` | Heaven Cleave / Trảm thiên | sword · III, Lv.150 | 80 · 60 | Self cone 150, 120°, max 10; hits 16, 30, 48; 14000 +1500 per hit; last hit armor break 25% 6 s. | final | `skill_sword_mastery` / `warrior_rending_slash` |
| `warrior_blood_leap` | Blood Leap / Huyết bộ | saber · II, Lv.80 | 30 · 12 | Blink to a foe within 150 (offset 24), circle 60, max 6, hit 14; 19000 +1900; slow 30% 2 s. | blink | `brawler_meteor_fist` / `brawler_meteor_fist` |
| `warrior_red_reckoning` | Red Reckoning / Huyết quyết | saber · III, Lv.150 | 85 · 60 | Single target: follow cone 60, 90°, max 1; hits 20, 34, 58; 20000 +2200 per hit; last hit stun 30t. | final | `skill_saber_mastery` / `assassin_crescent_flurry` |
| `warrior_aftershock` | Aftershock / Dư chấn | hammer · II, Lv.80 | 45 · 16 | Ground circle 60 within 100, max 8, hit 18; 10000 +1000; zone 240t every 30t, 2500 +250; slow 35%. | none | `warrior_earthsplitter` / `wizard_glyph_of_binding` |
| `warrior_worldbreaker` | Worldbreaker / Phá giới | hammer · III, Lv.150 | 90 · 75 | Self, five circles 50 at centre and (±85,0), (0,±85), max 12; hits 30, 54; 24000 +2500 per hit; last hit stun 30t. | offsets, final | `skill_hammer_mastery` / `warrior_seismic_ring` |

### 4.2 Archer (Focus)

| id | EN / VI | Branch · unlock | Cost · cd | Targeting, delivery, effects (rank 1-5) | Keys | Icon / VFX placeholder |
|---|---|---|---|---|---|---|
| `archer_ricochet_stone` | Ricochet Stone / Đá nảy | slingshot · II, Lv.80 | 30 · 12 | Chain from a foe within 300, 5 hits, hop 110; hits 14-30 every 4t; 16000 +1600, hops 85/72/61/52%. | chain | `archer_scatter_bolts` / `archer_volley` |
| `archer_stone_shower` | Stone Shower / Mưa đá | slingshot · III, Lv.150 | 75 · 60 | Target within 320, five circles 45 at centre and (±75,0), (0,±75), max 12; hits 24, 40, 56, 72; 12000 +1200 per hit; last hit stun 30t. | offsets, final | `skill_slingshot_mastery` / `archer_rain_of_arrows` |
| `archer_flame_arrow` | Flame Arrow / Hỏa tiễn | bow · II, Lv.80 | 35 · 15 | Self line 420 x 30, max 2, hit 20; 18000 +1800; burn 2500 +250 per 30t for 300t. | none | `archer_piercing_shot` / `archer_piercing_shot` |
| `archer_sunfall_arrow` | Sunfall Arrow / Tên xuyên nhật | bow · III, Lv.150 | 80 · 60 | 1 s draw then self line 520 x 60, max 10, hit 60; 60000 +6000; armor break 30% 6 s. | none | `skill_bow_mastery` / `archer_heavy_bolt` |
| `archer_triple_rail` | Triple Rail / Tam liên nỏ | crossbow · II, Lv.80 | 40 · 14 | Three parallel lanes 340 x 24 at -44, 0, +44, max 9, hit 18; 17000 +1700; armor break 15% 4 s. | offsets | `archer_heavy_bolt` / `archer_volley` |
| `archer_overdrive` | Overdrive / Nạp liên hoàn | crossbow · III, Lv.150 | 60 · 45 | Self haste 4500 +500 for 480t, +3 Focus per normal. | none | `skill_crossbow_mastery` / `warrior_rampage` |

### 4.3 Wizard (Mana)

| id | EN / VI | Branch · unlock | Cost · cd | Targeting, delivery, effects (rank 1-5) | Keys | Icon / VFX placeholder |
|---|---|---|---|---|---|---|
| `wizard_arcane_beam` | Arcane Beam / Tia phép | wand · II, Lv.80 | 35 · 12 | Follow line 340 x 36, max 6, hits 14, 24, 34; 9000 +900 per hit. | none | `wizard_arcane_barrage` / `wizard_arcane_barrage` |
| `wizard_starfall` | Starfall / Sao sa | wand · III, Lv.150 | 90 · 70 | Target within 320, seven circles 55 (centre plus a hexagon at 100), max 14; hits 40, 52, 64; 14000 +1400 per hit. | offsets | `skill_wand_mastery` / `wizard_fireball` |
| `wizard_flame_wall` | Flame Wall / Tường lửa | rod · II, Lv.80 | 45 · 18 | Wall within 280: five circles 28 across aim at -80 to +80, hit 18; 8000 +800; zone 300t every 30t, 2000 +200, burn 1500. | offsets | `wizard_fireball` / `wizard_glyph_of_binding` |
| `wizard_cataclysm` | Elemental Cataclysm / Đại thiên tai | rod · III, Lv.150 | 95 · 75 | Self circle 160, max 14; hits 30, 54, 78; 15000 +1600 per hit; burn 2000 3 s, slow 40% 3 s; last hit stun 30t. | final | `skill_rod_mastery` / `wizard_frost_nova` |
| `wizard_binding_verse` | Binding Verse / Xiềng chú | spellbook · II, Lv.80 | 35 · 14 | Chain from a foe within 280, 5 hits, hop 100, no falloff; 9000 +900; slow 50% 150t each. | chain | `wizard_glyph_of_binding` / `wizard_tome_storm` |
| `wizard_forbidden_page` | Forbidden Page / Trang cấm thư | spellbook · III, Lv.150 | 100 · 90 | Ground circle 120 within 300, max 14, hit 36; 15000 +1500; zone 480t every 30t, 3000 +300, burn 1500 and slow 30%. | none | `skill_spellbook_mastery` / `wizard_glyph_of_binding` |

### 4.4 Brawler (Chi)

| id | EN / VI | Branch · unlock | Cost · cd | Targeting, delivery, effects (rank 1-5) | Keys | Icon / VFX placeholder |
|---|---|---|---|---|---|---|
| `brawler_force_palm` | Force Palm / Chưởng phong | gloves · II, Lv.80 | 35 · 14 | Self cone 110, 60°, max 6, hit 16; 18000 +1800; stun 24t. | none | `brawler_rising_dragon` / `brawler_rising_dragon` |
| `brawler_one_inch_punch` | One-Inch Punch / Thốn kình | gloves · III, Lv.150 | 70 · 45 | 0.7 s charge, self line 60 x 30, max 1, hit 42; 65000 +6500; armor break 30% 6 s. | none | `skill_gloves_mastery` / `brawler_meteor_fist` |
| `brawler_bull_charge` | Bull Charge / Ngưu xung | knuckle dusters · II, Lv.80 | 35 · 13 | Dash along line 130 x 36, max 8, hit 16; 19000 +1900; stun 18t. | traverse | `brawler_iron_rush` / `brawler_iron_rush` |
| `brawler_titan_drop` | Titan Drop / Thái Sơn áp đỉnh | knuckle dusters · III, Lv.150 | 85 · 60 | Blink to a foe within 180 (offset 24), circle 110, max 12, hit 36; 45000 +4500; stun 30t. | blink | `skill_knuckle_dusters_mastery` / `brawler_meteor_fist` |
| `brawler_lacerate` | Lacerate / Xé thịt | claws · II, Lv.80 | 35 · 12 | Self cone 60, 150°, max 6, hit 12; 8000 +800; burn (bleed) 3000 +300 per 30t for 360t. | none | `brawler_rend` / `brawler_rend` |
| `brawler_primal_howl` | Primal Howl / Tiếng gầm hoang dã | claws · III, Lv.150 | 70 · 45 | Self circle 150, max 14, hit 18; 8000 +800; armor break 35% 6 s, slow 40% 3 s. Sets up other skills. | none | `skill_claws_mastery` / `warrior_war_cry` |

### 4.5 Assassin (Energy)

| id | EN / VI | Branch · unlock | Cost · cd | Targeting, delivery, effects (rank 1-5) | Keys | Icon / VFX placeholder |
|---|---|---|---|---|---|---|
| `assassin_shadow_strike` | Shadow Strike / Ám kích | dagger · II, Lv.80 | 35 · 10 | Blink behind a foe within 160 (offset 24), circle 36, max 1, hit 12; 26000 +2600. Feeds Backstab. | blink | `assassin_shadowstep` / `assassin_shadowstep` |
| `assassin_shadow_domain` | Shadow Domain / Lãnh địa bóng tối | dagger · III, Lv.150 | 85 · 55 | Ground circle 90 within 200, max 10, hit 16; 8000 +800; zone 180t every 15t, 2500 +250, slow 50%. | none | `skill_dagger_mastery` / `assassin_death_lotus` |
| `assassin_moon_sweep` | Moon Sweep / Nguyệt hoàn | curved sword · II, Lv.80 | 30 · 10 | Self circle 80, max 8, hit 12; 15000 +1500; stun 18t. | none | `assassin_crescent_flurry` / `assassin_fan_of_knives` |
| `assassin_severing_moon` | Severing Moon / Nguyệt đoạn | curved sword · III, Lv.150 | 80 · 55 | Wind up 0.6 s, self cone 110, 180°, max 10, hit 36; 48000 +4800; armor break 25% 5 s. | none | `skill_curved_sword_mastery` / `assassin_crescent_flurry` |
| `assassin_blade_chain` | Blade Chain / Liên hoàn đao | dual blades · II, Lv.80 | 30 · 10 | Chain from a foe within 180, 6 hits, hop 90, no falloff; hits 10-30 every 4t; 9000 +900. | chain | `assassin_fan_of_knives` / `assassin_fan_of_knives` |
| `assassin_death_trance` | Death Trance / Nhập tử | dual blades · III, Lv.150 | 70 · 50 | Self haste 6000 +500 for 360t, +4 Energy per normal. | none | `skill_dual_blades_mastery` / `brawler_feral_frenzy` |

All 15 Rank III rows would also carry `auto_reserve` (3.1). Apart from that one flag, fifteen skills need only keys the compiler has today: lunging thrust, aftershock, flame arrow, sunfall arrow, overdrive, arcane beam, forbidden page, force palm, one-inch punch, lacerate, primal howl, shadow domain, moon sweep, severing moon, death trance.

## 5. Skill points and save format (proposal)

### 5.1 Economy

The approved v10 entitlement extends the half-rate band to level 200 and advances exactly one scheduled SP for a promotion: Base earns 0; promoted earn `clamp(level-30,0,50) + floor(clamp(level-80,0,120)/2) + B + A`, where B is distinct durable Area 04–08 first clears (0–5), and A is 1 only for Rank II Lv.80–81 or Rank III Lv.150–151, 0 otherwise. The advance catches up at Lv.82/152. Promotion applies the entitlement at the actual resulting level after banked EXP release, with no separate counter or double-credit. This is not a lasting extra SP, automatic equip, respec or book.

| Rank / level (all 5 bonus clears) | Historical v9 earned | Approved v10 |
|---|---:|---:|
| I 80 | 55 | 55 |
| II 80 / 81 | 55 | 56 |
| II 82 / 83 | 56 | 56 |
| II 84 | 57 | 57 |
| II 150 | 90 | 90 |
| III 150 / 151 | 90 | 91 |
| III 152 / 153 | 90 | 91 |
| III 154 | 90 | 92 |
| III 175 | 90 | 102 |
| III 200 | 90 | 115 |

A branch costs 48 SP, so the 144-SP tree permits a level-200 character with all five bonus clears to max two branches and invest 19 SP in the third. Rank I remains unchanged. A fully spent legal branch build can immediately learn an eligible new active at promotion with the advanced scheduled point; individual branch investment gates still apply. Costs, rank costs, books and respec price do not change.

### 5.2 Save consequences

- `SAVE_VERSION` would go 9 to 10. A build without the new ids rejects a learned new skill (section 1.5), so the version bump makes an old build refuse the file as unsupported instead of reporting a broken row.
- Validate every accepted v9 row under the old entitlement and old catalog/gates before recomputing unspent points from the approved v10 entitlement minus lawful spent points. Rows need adjustment not only above 150, but also in the II 80–81 and III 150–151 advance bands. Reject invalid old IDs, learned gates or point counts instead of repairing them; preserve gear, learned ranks, loadout, books, EXP and other fields. The first v10 write must keep the exact prior v9 bytes once; loading alone does not rewrite the file and future versions remain unsupported.
- No new row field. The rank gate is derived from `rank_id`.
- The store would keep one `profile.v9.json` copy, as V101-D101 does for v8. The item codec's accepted version list gains 10.
- Downgrading after a v10 write is not supported.

## 6. Decisions (approved design, subject to S0 and measured provisional tuning)

S0 settles the 30 rows, promotion-point and rank decisions for the pilot, not balance or release. The [approved spec](../superpowers/specs/2027-01-01-ascension-skill-identity-design.md) and [numeric review](../superpowers/plans/2027-01-01-ascension-numeric-review.md) bind these decisions.

### V101-D123 Thirty new class actives
Two actives per branch, as in section 4. Supersedes V101-D98 only where it adds no skill ids. Extends D50: a full class tree would cost 144 SP, not 90. D99 weapon evolution is unchanged.

### V101-D124 Unlock gates
Row 5 needs Rank II, level 80 and 14 prior branch SP; row 6 needs Rank III, level 150 and 18 prior branch SP; learning row 5 is not mandatory. The rank check is a new node field compared with `RankRules.allows`. As today, gates apply to learning, not to ranking up.

### V101-D125 Ultimates are ranked actives
No book, no capstone, no capstone for the new actives, and no "one ultimate only" slot rule: cost and cooldown limit them.

### V101-D126 Auto-cast reserve
Section 3.1. It extends V101-D63 and D97; slot order stays the priority.

### V101-D127 Existing mechanics become data keys
Section 3.2. No new delivery, status, hit resolution or per-skill engine (R01-R05).

### V101-D128 Skill points to level 200 (T)
Section 5.1. Supersedes the "none above 150" part of V101-D96 and advances one scheduled SP at each promotion, with derivation and catch-up as above.

### V101-D129 Save version 10
Section 5.2.

### V101-D130 Placeholder art
Icons and VFX by alias to existing assets. The alias is temporary; new art needs separate approval.

### V101-D131 Unchanged rules
Synergy x1.15, status stacking, boss stun immunity and half slow, resources, cooldown reduction and respec stay as they are.

### V101-D132 All numbers temporary
Section 4 is a first pass. It is retuned after the measurement in S7, without changing ids.

### V101-D133 One integration into `main`
Waves merge into a local feature branch. `main` receives the feature once, after the Full gate, so the owner never plays a half-built tree.

## 7. Original implementation waves (historical proposal)

**Do not execute this old ordering.** The approved [S0–S7 plan](../superpowers/plans/2027-01-01-ascension-skill-identity.md) replaces the original sequencing and test lists below: S0 must sign off first, S3a/S3b are serialized, S4a is the complete private Warrior/sword pilot plus contrasting Mana fixture, S4b expands the remaining 28 only after pilot acceptance, S5/S6 coordinate UI lane ownership, and S7 is the combined gate. The owner selected Linux-only execution; physical Windows/iGPU is outside this phase and NOT_RUN. Real native Linux framebuffer proof remains required; the owner separately approved temporary proof-only PR CI, never to merge. The original proposal below is retained for history.

Branch `task/rank23-skills` from local `main`; record the base SHA. One writer per file. Only the Integrator edits `tools/bootstrap/suites.json`, adding suite `V101_RANK_SKILLS` (does not exist today) when the first test lands. Tiers are those of `docs/REVIEW_HANDOFF.md:88-93`: Edit while working, Slice before each wave commit, Full once at the final SHA. Never run two heavy Godot jobs at once. Each wave gets independent review.

Order: **S1 → S2 → S4 → S7**, with **S3** parallel to S1 and S2, **S5** parallel to S4 after S3, and **S6** after S5.

### S1 Auto-cast reserve
- Owns: `game/domain/combat/actions/action_def.gd`, `game/application/simulation/auto_cast_phase.gd`, `game/application/simulation/tactics_phase.gd`, `game/controllers/idle/tactics_evaluator.gd`, new `test_auto_reserve*.gd`.
- Depends on: nothing. Parallel with S3.
- Accept: every test in 3.1; no existing case changes.
- Tier: Slice (`V101_RANK_SKILLS`, `V101_LOOP_AUTOSKILL`, `V101_LOOP_PRIMITIVES`, `V101_RANK23_PLAY`).

### S2 Compiler data keys
- Owns: `game/application/skills/class_skill_compiler.gd`, new `test_compiler_keys.gd`, `test_class_area_mechanics.gd`.
- Depends on: S1 (the field behind `auto_reserve`). Parallel with S3.
- Accept: every test column in 3.2, each mechanic proven in a host run with a class-active row; existing 30 actives compile to identical definitions.
- Tier: Slice (`V101_RANK_SKILLS`, `V101_LOOP_WARRIOR`, `V101_LOOP_PRIMITIVES`, `V101_LOOP_SKILLS`).

### S3 Tree, rank gate, points, save v10
- Owns: `game/domain/skills/{skill_node_def,skill_tree_rules,skill_point_ledger}.gd`, `game/content/skills/v101_skill_catalog.gd` (30 nodes, no combat data), `game/persistence/{v101_profile_save_codec,v101_item_wire_codec,profile_save_store}.gd`, `game/application/skills/skill_loadout_transaction.gd` only if a rank reason needs passing through; tests under `V101_LOOP_SKILLS`, `V101_LOOP_SKILLS_TX`, `V101_RANK23_RULES`, `V101_RANK23_SAVE`.
- Depends on: nothing.
- Accept: 95 nodes, 90 non-core, 144 SP per class; rows 5 and 6 rejected below the rank even at the level; SP table in 5.1 exact; v9 fixtures (level 150 and below, and above 150) load, recompute and round-trip; `profile.v9.json` kept once, including interrupted writes; new nodes are not learnable yet (no definition).
- Expected oracle updates: `test_skill_catalog.gd` counts and row arrays, `test_skill_learn_costs.gd:50-51`, `test_skill_point_ledger.gd`, `test_rank_rules.gd:54-55` (level 200 without bonus clears becomes 110, not 85).
- Tier: Slice; it is a save change, so the final Full gate is mandatory.

### S4 Thirty combat definitions
- Owns: `game/content/skills/v101_skill_combat_catalog.gd` (one writer), new `test_rank_skill_data.gd`; updates `test_following_area.gd` (its exact flagged list gains red reckoning and arcane beam) and `test_target_area_compile.gd` (9 rows per class become 15).
- Depends on: S2 and S3. The 15 data-only rows can be committed first.
- Accept: 30 rows compile at ranks 1 to 5 with each family of the class; each casts in a host run and lands its stated effects; values match section 4; no branch on a skill id anywhere.
- Tier: Slice (`V101_RANK_SKILLS`, `V101_LOOP_SKILLS`, `V101_LOOP_PRIMITIVES`, `V101_W9_SKILLS`, `V101_W10_SKILLS`).

### S5 Presentation
- Owns: `game/presentation/ui/icons/skill_glyphs.gd`, `game/presentation/fx/skill/skill_fx_table.gd`, `game/presentation/ui/shared/vietnamese.gd`, `game/presentation/screens/skill_build/*`, `game/presentation/screens/skill_tree/*`, their tests.
- Depends on: S3. Parallel with S4.
- Accept: six tiers readable with both gates and a "Rank II / Rank III" lock reason (V101-D115 words); icons and VFX aliases resolve with no fallback; generated effect text covers chain, offsets, blink and dash; ultimates say that later slots wait; all names and text in Vietnamese; captures at 1920x1080 and 1280x720, both languages, Rank I and Rank III, with no clipping or overlap.
- Tier: Slice (`V101_LOOP_SKILL_UI`, `V101_VFX`, `V101_W2_SKILLTREE`).

### S6 Older gaps (U1, U2, U3, U5)
- Owns: `skill_build_model.gd` and `vietnamese.gd` after S5 hands them over, `v101_active_skill_facts.gd`, `v101_class_catalog.gd` (comment only), `tools/board/dump_board_data.gd` and the regenerated `docs/board` data.
- Depends on: S5. Coordinate with any running board UI work before touching `tools/board` or `docs/board`.
- Accept: core passives show their effect text; every weapon active and passive has a name in both languages; the board lists weapon skills and the 30 new skills. U4 and U6 stay open.
- Tier: Slice (`V101_LOOP_SKILL_UI`, and the suite covering weapon facts).

### S7 Integration, balance, gate
- Owns: `tools/bootstrap/suites.json`, `tests/measure/V101_RANK23/*`, this document and `DECISIONS.md`.
- Depends on: S1 to S6.
- Accept: measurement with a Rank II and a Rank III loadout per class shows each ultimate casting and no class clearing less than before; retunes recorded; Full `check.py` including smoke passes at the final SHA (run by the Tester); report NOT_RUN items, including physical iGPU.
- Tier: **Full**.

## 8. Risks

| Risk | Mitigation |
|---|---|
| Chain, blink and dash are proven for weapons and bosses but not for class actives. | S2 proves each in a host run before content depends on it. |
| Blink lands on a fixed bearing per actor id (`action_scheduler.gd:796-807`) and can put the caster among enemies. | Used only for strikes onto a target; check in captures. |
| Reserve leaves a low-income resource (Rage, Chi start at 0) doing nothing for long stretches. | Slot order controls it; the weapon active still fires; check uptime in S7. |
| Cones and lines keep the aim from cast start; long wind-ups can miss moving foes. | Measure hit rate; shorten wind-ups. |
| Boss fights give chain and single-hit-per-foe skills one hit. | Intended as clearing skills; check boss time in S7. |
| Bleed reuses burn, so it may look like fire and counts as burn for any status check. | Accepted for now; say "bleed (burn)" in the effect text. |
| 95-node tree is hard to fit in the skill build screen. | S5 is its own wave with capture acceptance. |
| Power creep: 12 actives, ultimates up to 650% in one hit. | Numbers are temporary; retune in S7 without changing ids. |
| No game run was done for this design; the numbers and the feel are unverified. | S4 host tests and S7 measurement. |
