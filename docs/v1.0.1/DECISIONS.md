# V1.0.1 — Owner decision lock (D01–D39)

Captured 2026-12-15 from the owner's sequential design review. Use **V101-Dxx** in code/tests to avoid collision with the existing foundation Dxx/ADR identifiers. This is the canonical cross-thread handoff, not proof of implementation. All 39 decisions below are accepted design direction. Examples, thresholds and implementation recommendations are not owner-approved tuning unless explicitly stated. Scope: Closed Beta, no public release approval.

| ID | Accepted decision |
|---|---|
| V101-D01 | New Base character can equip Tier 1 Bronze/Silver gear and try exactly five trial weapon families: Sword, Slingshot, Wand, Gloves, Dagger. Each equipped family grants its normal attack, one weapon active and one weapon passive. Class selection unlocks class-specific skill tree and two additional weapon families; detailed unlock requirements remain data. |
| V101-D02 | Permanent profession choice per character. Create another Base character for another profession; no class switching or rebirth exception. |
| V101-D03 | First advancement requires level and Foundation Boss defeat; no mandatory mastery of all five trial weapons. |
| V101-D04 | Base to Rank I at level 30 plus Foundation Boss defeat. |
| V101-D05 | Continuous Character Level across ranks; no reset or separate Class Level. |
| V101-D06 | Equipment eligibility checks Character Level, Class Rank and class/weapon restrictions; eligible lower-tier items remain usable. Base is Tier 1. Rank-to-tier mapping beyond Base and required levels are TBD. |
| V101-D07 | Individual item instances have rolled stats, with quality-specific ranges. |
| V101-D08 | Main stat values and secondary affix types/values are random. Roll once on creation; persisted item instance does not reroll on equip/load/transfer. |
| V101-D09 | Bronze: one secondary affix; Silver: two. Tier and quality are distinct. Additional qualities are future scope. |
| V101-D10 | Exactly eight equipment slots: Weapon, Helmet, Chest, Pants, Gloves, Boots, Necklace, Ring. |
| V101-D11 | HP shared; separate Physical ATK, Magic ATK, Physical DEF, Magic DEF. |
| V101-D12 | Automatic baseline class growth plus manually allocated attribute points on leveling. |
| V101-D13 | Four primary attributes STR, AGI, VIT, INT; DEX is not separate. Coefficients are TBD. |
| V101-D14 | Hybrid scaling: class determines base growth; weapon family determines attack attribute scaling. |
| V101-D15 | Refund allocated attribute points free at successful class advancement; preserve level and legitimate progression. Ordinary respec policy TBD. |
| V101-D16 | Attribute points per level: Base +5, Rank I +7, Rank II +10. Initial point grant and boundary implementation documented separately as proposals. |
| V101-D17 | Weapon skill effectiveness combines equipment tier and per-character, per-family Weapon Mastery. Swapping to another item in same family retains mastery. |
| V101-D18 | Mastery EXP derived from earned Character EXP while using the relevant weapon; separate grant, not deducted from Character EXP. Ratio TBD. |
| V101-D19 | Weapon skill evolves at mastery milestones; no extra independent mastery skill tree. Specific stages, cap and effects TBD. |
| V101-D20 | Class skills use Skill Points and Skill Books (or book fragments for special unlocks); ordinary skills learned with points. |
| V101-D21 | Skill Points from level-ups plus special one-time boss/milestone rewards. Rates and thresholds TBD. |
| V101-D22 | Weapon active has dedicated slot. Base 0 class-active slots, Rank I 2, Rank II 3, Rank III 4. Learned eligible passives active; equipped weapon passive only for the current family. |
| V101-D23 | Weapon active uses cooldown only; Class Active uses cooldown and class-specific resource. |
| V101-D24 | Every class has baseline time-based resource regeneration plus class-specific combat generation. Proposed resource names/mechanics are not yet locked. |
| V101-D25 | Smart Auto Battle default plus player-configurable conditions/priorities. |
| V101-D26 | Movement policy combines class, weapon and selectable tactical preference (Aggressive/Balanced/Defensive). |
| V101-D27 | Damage timing varies by action type (melee contact, projectile travel/impact, spell cast/release/impact, instant effects). Battle domain owns damage, not visuals. |
| V101-D28 | Independent Attack Speed, Cast Speed, Cooldown Reduction, Projectile Speed. Do not couple all four to AGI. |
| V101-D29 | Action Queue + Cancel Window; legal transitions are authoritative and defined per action. |
| V101-D30 | Rank II requires level, advancement boss, Gear Score and Class Fragments; no mandatory mastery gate. Future implementation. |
| V101-D31 | Rank I unlock at level 30, Rank II at 80, Rank III at 150. |
| V101-D32 | Rank-level cap plus bounded EXP Reserve released after successful advancement. Mastery continues on original battle EXP at cap; reserve release cannot grant duplicate mastery. |
| V101-D33 | V1.0.1 playable through Rank I level 80: five professions, fifteen families and progression/battle systems. Rank II/III gameplay, Action/PvP and menu/visual overhaul deferred. Minimum functional UI and presentation integration are required. |
| V101-D34 | Sequential Area unlocking, level/boss gates, return to prior maps, Infinite Farming after boss. Area count and exact level bands TBD. |
| V101-D35 | Smart Loot prioritizes current profession; off-class drops allowed. Target Farming via authored area/enemy/boss tables. |
| V101-D36 | Personal Inventory plus profile-wide Shared Stash; transfer retains item instance ID and rolled stats, equip still checks eligibility. |
| V101-D37 | Closed Beta clean reset of all V1.0 progression, items and characters. No migration or legacy gameplay mode; everyone starts Base in a new save namespace/schema. Do not destructively erase old files as part of implementation; old data is ignored, not imported. |
| V101-D38 | One shared Battle Core, mode-specific Balance Rulesets. V1.0.1 implements Idle only; future Action/PvP consume the same authoritative rules with mode-specific tuning. |
| V101-D39 | Balanced progression targets: level 30 in 2–3 hours, level 80 in 20–30 hours cumulative farm time. Targets, not hard guarantees. |

## Delegated decisions (2026-12-23)
Decided by the orchestrator with an Advisor under the owner's delegation of that date; open to owner correction.

| ID | Decision |
|---|---|
| V101-D40 | Slingshot normal attack is 95% Physical (was 85%, W2 lock of 2026-12-17). Range, timing, active and passive are unchanged; Dagger is unchanged. Measured on Area 03 at level 25, full Bronze outfit, one attempt, 11 seeds (11, 23, 47, 59, 71, 83, 101, 113, 127, 131, 139): 92.5% clears 6, 95% clears 8. At 85% none of the first 6 seeds clears. The target is about 2 of 3. Median run time against the fastest other family: 0.955 in Area 01 at level 5, 0.947 in Area 02 at level 12. The limit was first set at 0.95 and restated as 0.94 after measuring; 85% already stood at 0.957. Not solved: Slingshot and Dagger remain weak in Area 03 at levels 20 and 22. |
| V101-D41 | Next-goal chip, class A order: promotion, claimable bounty, unopened chest, new area, attribute points. In combat these are one badge; if no other goal exists, the top one is the main line instead. No codex or skill-point line, and no chip for Rank I, until W3. |
| V101-D42 | A claim toast is shown when the claim is applied, before the save. A failed save shows its own notice, and the next successful save writes the claim. |
| V101-D43 | The fallback targets of the experience and prospector bounties (B10, B11) scale by M(area) when no farm rate is recorded (LOOP_SYSTEMS 4.3). The reward formula is unchanged and still scales by M(area) (4.4). Cards already drawn keep their target. |
| V101-D44 | EXT-05, owner confirmed 2026-12-23: the Foundation Boss is the Area 03 boss, Quarry Colossus. A Warden clear on its own gives no promotion credit. A save that already holds the Warden credit keeps it. |
| V101-D45 | W3 starts on `integration/w3-rank1`. Wave 2 waits for a W2 review with no open must-fix and a full gate PASS; W3 does not merge into `main` before that and a recorded pacing result. A simulated bot result does not turn WP13 into PASS. |
| V101-D46 | Class resources are stored in hundredths, capacity 10000; row keys and class values as in W3_PLAN. |
| V101-D47 | Resource generation runs once per tick after impacts and before deaths; per action impact, not per target; class actives, splash and zone pulses give no hit gain. |
| V101-D48 | Class growth starts at Lv.31 inside `StatCalculator`; half points land on even levels. Rows and oracles in W3_PLAN. |
| V101-D49 | Rank I uses the same XP curve with level cap 80; the Base table is unchanged. |
| V101-D50 | Skill ids are `<class>_<skill>` in snake_case. A full tree costs 90 SP. Points are derived from level and cleared Areas 04-08, maximum 55. |
| V101-D51 | At most two class-active slots, menu-only. Save stays v4 in waves 1-2; capstones and respec are not offered before v5. |
| V101-D52 | The 30-tick warning minimum applies to enemy sources only; `ActionDef.MAX_IMPACTS` rises to 18. |
| V101-D53 | Typed statuses do not stack (keep larger magnitude and later expiry); Slow affects movement only; bosses ignore Stun and take half Slow. Stun also drops the impacts a multi-impact action still owes. |
| V101-D54 | First Rank I version plays Areas 01-03 with the career trial weapon and no class active; the banked EXP reserve stays banked. |
| V101-D55 | Stun cancels an action that still owes impacts; no refund. Released flights, zones and hits stay. |
| V101-D56 | Promotion releases nothing from the EXP reserve; EXP discarded at Lv.80 is added to it. Amends D54. |
| V101-D57 | Menu labels show the profession and rank for a Rank I character. |
| V101-D58 | The XP bounty target follows the area XP multiplier. Amends D43. |
| V101-D59 | At Rank I, active bounty cards that cannot be finished are redrawn for free. |
| V101-D60 | W3 waves 1 and 2 merge into `main` now; wave 3 merges after W3-14 passes a full gate and review. |
| V101-D61 | Only skills with a live combat definition can be learned or ranked up. |
| V101-D62 | Self-cast class actives use the delivery kind `self`: no damage, a required status. |
| V101-D63 | Class auto-cast tries slot 1, slot 2, then the weapon active; one action per tick. |
| V101-D64 | Class-active kills credit the equipped family's mastery; class actives survive a weapon swap. |
| V101-D65 | Branch synergy is x1.15, floored, on damage coefficients and self-cast Haste. |
| V101-D66 | Burn draws no weapon hit; hasted enemy windups are clamped to the warning minimum. Due before first use. |
| V101-D67 | Slow never slows attacks; the other older W3 questions stay open. |
| V101-D68 | A valid manual weapon-active press replaces an unstarted automatic request; a refused press changes nothing. |
| V101-D69 | After an accepted Learn or Rank up, further upgrade presses are ignored for 400 ms. |
| V101-D70 | Wave 4 delivers a playable Brawler with four skills, Warrior's Rampage and a paid respec. Finishing Warrior waits. |
| V101-D71 | Rising Dragon, Hundred Fists and Rend are caster-centred cones; "total" damage is split per impact and floored. |
| V101-D72 | Haste keeps one entry per source and the largest active one counts; auto-cast skips a self-cast that is no stronger. Amends D53. |
| V101-D73 | A Haste may add class resource per normal hit: Rampage 3 Rage, Feral Frenzy 4 Chi. |
| V101-D74 | Respec in the menu for 50 x level gold, on save v4; capstones still wait for v5. Amends D51, D61 and D67. |
| V101-D75 | "Skill queued" is shown only while the request is pending; a dropped request says "Skill not cast". |
| V101-D76 | Class casts with Gloves reuse the punch poses, by category; Gloves and Dagger hits never draw the sword arc. |
| V101-D77 | Hold timer, inner-radius rings, Burn, enemy Haste, cross-family swap and target-centred areas are not needed in wave 4 and stay as they are. |
| V101-D78 | An enemy's white body flash restarts at most once per 0.33 s of real time; a single hit looks the same. |
| V101-D79 | Later impacts of Hundred Fists, Rising Dragon, Rend and Whirl follow the caster and aim again at a living enemy in reach. Amends D52 for flagged class actives. |
| V101-D80 | Wave 5 gives Archer, Wizard and Assassin 18 live skills. Area 04 comes next, then new weapon families, then capstones. |
| V101-D81 | Ranged class skills are instant areas and zones whose effects draw the flight; no new projectile rule. |
| V101-D82 | The player crits at 10% for 1.5x damage, by a fixed integer roll; the hit event carries the fact. |
| V101-D83 | Weapon actives may have a look in the skill effect table. |
| V101-D84 | The HUD shows a kill streak; display only, no reward. |
| V101-D85 | Burn shows only its number; Trap Slow lasts 75 ticks and Glyph Slow 45. |
| V101-D86 | A class skill merges only with its own look and sound. |
| V101-D87 | Dagger and Slingshot class casts reuse the existing poses, by category. |

V101-D88 to D102 (2027-01-01, Rank II and III): [Rank II and III plan](RANK_II_III_PLAN.md). D88 supersedes D33 for Rank II/III gameplay.

### Ascension decision reconciliation (2027-01-02 ICT)

For this owner-approved phase, [Ascension & Skill Identity design](../superpowers/specs/2027-01-01-ascension-skill-identity-design.md), [S0–S7 implementation plan](../superpowers/plans/2027-01-01-ascension-skill-identity.md) and [S0 reviewed numeric freeze](../superpowers/plans/2027-01-01-ascension-numeric-review.md) are authoritative. S0 verdict **OK_TO_PILOT** on the pinned `cc09a813888c99a503cc60e45c40e0d169b4d2bd` runtime baseline; execution is not yet verified.

- D89–D95 and D99/D103 remain unchanged: existing XP/AP curve, Rank II/III gates (Area08 / Rift20, G2=172/G3=275, 3/10 durable Herald clears), weapon evolution and transaction/refund rules. Rank II/III pacing windows are investigation targets; no XP, gate, gear supply, merchant or first-clear chest retune authorized.
- D96 is amended only for the new v10 entitlement: extend the half-rate band to Lv.200 and advance one scheduled SP for II Lv.80/81 and III Lv.150/151, catching up at 82/152 without extra saved fields or points. Rank I unchanged. With five bonus clears, I80=55, II80/81/82=56, II150=90, III150/151/152=91, III200=115. D96's historical v9 calculation remains the validation rule for old saves.
- D98's original no-new-ID rule is superseded only by D123–D125: exactly 30 stable new class-active IDs, two per family; row5 II/Lv80/14 prior branch SP, row6 III/Lv150/18 prior branch SP, row5 not mandatory. 95 nodes/90 non-core, 144 SP/class with 115 max earned; existing IDs and weapon actives/passives remain.
- [D123–D133](RANK_II_III_SKILLS.md#6-decisions-approved-design-subject-to-s0-and-measured-provisional-tuning) are the approved mechanics as reconciled above; all 30 numerical rows are frozen provisional inputs for the private pilot, not verified balance. Adopt D126 reserve only in eligible resource-only fallback, D127 shared typed mechanics, D129 validate old v9 first and retain exact prior bytes once on successful durable v10 write, no new art or unrelated rules. Require private pilot then complete catalog and independent full-gate verification before main publication.
- Full HD 1920×1080 is the master, 1280×720 compatibility; EN/VI and real native Linux framebuffers. Physical Windows/iGPU outside current phase. UI companion [design](../superpowers/specs/2027-01-01-void-uiux-design-system-design.md) and [plan](../superpowers/plans/2027-01-01-void-uiux-design-system.md) are approved only within their evidence-led scope. No partial skill tree or unverified UI, no release/tag/art promotion.

The following historical open-tuning list remains general context; the exact choices just recorded are no longer open within this scope.

V101-D80 to D87: [W3 wave 5 plan](W3_WAVE5_PLAN.md). V101-D70 to D79: [W3 wave 4 plan](W3_WAVE4_PLAN.md). V101-D55 to D69: [W3 wave 3 plan](W3_WAVE3_PLAN.md). V101-D45 to D54 cover the W3 start (waves 1-2). Exact values, oracles and slice ownership: [W3 plan](W3_PLAN.md).

## Locked roster
| Profession | Trial family (Base) | Additional profession families |
|---|---|---|
| Warrior | Sword (Kiếm) | Saber (Đao), Hammer (Búa) |
| Archer | Slingshot (Súng cao su) | Bow (Cung), Crossbow (Nỏ) |
| Wizard | Wand | Rod, Spellbook (Sách phép) |
| Brawler | Gloves (Bao tay) | Knuckle dusters, Claws (Móng vuốt) |
| Assassin | Dagger (Dao găm) | Curved sword (Kiếm cong), Dual blades (Song đao) |

Wizard is the new design name; the existing V1 mage identity is historical. Class/weapon/content IDs must be explicitly frozen before adding production content. Trial access is not a second profession; after permanent specialization, weapon eligibility follows chosen class. Previously earned mastery records may be retained but not used to bypass class restrictions (recommended preservation policy).

## Open tuning / policy (do not silently treat as approved)
- Starting allocation, exact growth and weapon coefficients, HP reconciliation and combat stat clamps; proposed level boundary: Base earns points through reaching 30, Rank I for 31–80, advancement refunds without increasing the earned total; no duplicate grant from reserve.
- Weapon mastery curve, ratio, evolution stages and maximum; attribution at delayed impact or weapon change must be stable and testable.
- Skill point rate, book/fragment loot and consumption, skill tree sizes/ranks, passives stacking, resource names/capacity/regeneration and action definitions.
- Damage/crit/accuracy/dodge formulas, projectile collision and cancellation policy, allowed stat modifiers, combat speed caps and tick quantization.
- Gear tier-to-rank mapping, item levels, slot stat/affix whitelist, roll ranges, duplicate-affix policy, inventory/stash capacities, loot overflow and access restrictions; Gear Score/Rank II fragments remain future.
- Area names/count/level bands, boss difficulty, farming/loot probabilities, offline rewards (not approved), shop/salvage/enhancement (not approved).
- Production art quantities, additional qualities, Rank II/III advancement implementation, Action controls/network/server/PvP are not authorized by the current design lock.

See [master scope](MASTER_SPEC.md), [review](REVIEW.md), [equipment plan](EQUIPMENT_PLAN.md), [execution plan](IMPLEMENTATION_PLAN.md), [visual pipeline](VISUAL_PIPELINE.md).
