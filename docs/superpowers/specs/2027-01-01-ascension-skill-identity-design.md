# Ascension & Skill Identity — design specification

**Date:** 2027-01-01 (ICT)  
**Status:** Owner-approved direction and rule decisions; plan and numerical review still required before implementation. No runtime, save, art, release, or balance change is authorized merely by saving this document.  
**Baseline:** GitHub `main` at `a2a01d0325466b28cb1f35ff43ee31c76251f358`, checked before drafting. Re-pin on execution.  
**Related contracts:** [Rank II/III progression](../../v1.0.1/RANK_II_III_PLAN.md), [Rank II/III skills (D123–D133)](../../v1.0.1/RANK_II_III_SKILLS.md), [handoff](../../maintenance/ORCHESTRATION_HANDOFF.md), [review workflow](../../REVIEW_HANDOFF.md), [parallel UI/UX design system specification](2027-01-01-void-uiux-design-system-design.md).

## 1. Intent and decision boundary

Ship the feeling of ascension, not merely a larger level number. Rank II makes a familiar weapon family meaningfully more versatile through an advanced active; Rank III adds a powerful, situational ultimate. The player chooses skills, allocation, and slot order and retains the profession and previous build. Old skills must remain viable, and new skills must have recognizable mechanically distinct uses rather than all being mandatory DPS upgrades.

The owner selected the **Ascension & Skill Identity** approach: review all 30 abilities and their supporting progression, prove one family end-to-end before widening to all 15, retain the current EXP curve and promotion gates, advance one scheduled SP at each promotion, and use Full HD (1920×1080) as the master design. The prior alternatives were catalog-first implementation (breadth early, high integration risk) and readability-first (improves presentation but defers the missing gameplay identity). Neither is the selected approach.

The existing skill proposal is the candidate content source, not an assertion that those skills currently exist or are numerically balanced. Keep its 30 proposed stable IDs and use the existing action, effect, stat, save and reward authority. Detailed coefficient, cost, cooldown, encounter throughput and visual alias choices remain provisional until the numerical review and relevant actual measurements. The owner has approved the direction and specific EXP/SP/gate/layout decisions, not every proposed numeric value or unrelated feature.

**Non-goals:** new professions, ranks beyond III, regions, bosses, weapons or independent skill-specific engines; new damage/status primitives unnecessary for authored behavior; new gameplay art assets, monetization, overhaul of existing enhancement/merchant economy, public release or tags. The owner also approved an independent UI/UX lane for HUD, item/weapon details, Pack and related screens, including a Full HD master and Figma design draft; its behavior, design and acceptance belong to the linked UI/UX design-system specification. Gameplay implementation in this document is scoped to skill-specific UI and the narrow old skill facts/text gaps listed in D123–D133 (S6 U1/U2/U3/U5) where necessary for accurate presentation. U4/U6 remain outside this slice. OC must serialize ownership of shared S5/S6, board, localization and presentation paths; neither lane may overwrite the other's verified work. Figma is a design reference, not proof of Godot runtime behavior.

## 2. Progression and power budget

The current EXP threshold (in displayed XP) is `15 + 8·min(L,79) + min(L,79)^2` to leave level L below that rank's cap. The ledger uses x100 units. The cap has no next-level threshold before promotion. Preserve the curve, actual kill award tables, area multipliers (1.0, 1.2, 1.8, 3.0, 3.6, 4.2, 4.8, 5.4 for Areas 01–08), no per-wave EXP multiplier in the live W2 table, and the existing durable EXP reserve. Promotion II/III may release banked EXP for at most five levels; the release is not a new kill, mastery award, item or currency reward.

| Band | Additional EXP | Cumulative EXP | Attribute points per level | Earned AP at cap | Class active slots at rank | Gear ceiling |
|---|---:|---:|---:|---:|---:|---|
| Base 1→30 | 12,470 | 12,470 | 5 | 145 | 0 | I |
| Rank I 30→80 | 181,475 | 193,945 | 7 | 495 | 2 | III |
| Rank II 80→150 | 482,160 | 676,105 | 10 | 1,195 | 3 | IV |
| Rank III 150→200 | 344,400 | 1,020,505 | 10 | 1,695 | 4 | V |

Exact early ten-level band totals: 780 (1→10), 3,495 (10→20), 8,195 (20→30), 14,895 (30→40), 23,595 (40→50), 34,295 (50→60), 46,995 (60→70), 61,695 (70→80). Every later full ten-level band costs 68,880 EXP (6,888 per level).

### Pacing evidence and review windows

- D39 is a target, not a guarantee: Level 30 in 2–3 hours and Level 80 in 20–30 cumulative farm hours. The historic P1-WP13 bot estimated 135.7–152.3 minutes for Base at simulated 1× with menu assumptions; not a human playtest. The Level 80 ~23-hour figure is a historical model, not an observed end-to-end run.
- The documented Wave 5 Rank II fixtures used real rewarded headless game steps at 1×, minimum Bronze/other specified gear, staged saves and fixed seeds. Short 10-minute measurement cases with allocated points and Tier IV above Level 80 gave mean rates 21,700 / 23,700 / 25,100 / 26,100 EXP per hour at Lv.80/90/115/149. Integrated estimate: ~19.5 farm hours (17–22 by class). No human run or measurement using the proposed abilities.
- Lv.150→200 requires 344,400 EXP; at the last measured Rank II rate unchanged, the arithmetic estimate is 13.2 hours, **not Rank III measured time**. Proposed measurement/review windows, not new locked balance targets: +18–22 active simulation farm hours for II and +12–15 for III. If measured rates fall outside, diagnose survival, reach, resource, gear supply and uptime first. Do not automatically change EXP or gates.
- Report delivered simulation ticks and actual wall time separately; never assume 4× wall-time acceleration. Distinguish active farm, ordinary session/menu/retry/gate time, and offline credit. Current offline settlement uses median of five uninterrupted completed cycles, 50% of measured 1× rate, at most 4 hours away per eligible grant; it pays EXP/gold/cogs, not new gear or mastery. At 21,700 EXP/h, an eligible 4-hour capped absence would grant about 43,400 EXP (conditional); not 4 hours of active farming.
- Rejected alternatives for this phase: a 25% reduction to EXP after 80 would imply ~14.6 hours II and ~9.9 hours III at unchanged baseline rates; a 25% increase for III would imply ~16.5 hours III. These are scenario calculations, not measurements, and conflict with the approved unchanged curve.

### Attribute and class growth

Base profile at Level 1 is HP 220, physical ATK 100, magic ATK 80, physical DEF 2, magic DEF 1. Until Lv.30 growth per level is +8 HP, +1 physical ATK, +1 magic ATK, no DEF growth. The class begins its own growth at Lv.31; no fresh class growth multiplier at II/III.

| Class | HP / level | Physical / magic ATK | Physical / magic DEF | Resource, initial / cap, passive regen per second |
|---|---:|---:|---:|---|
| Warrior | 14 | 3 / 0 | 1 / 0.5 | Rage 0 / 100, 2/s; +6 dealt hit, +4 taken hit |
| Archer | 10 | 3 / 1 | 0.5 / 0.5 | Focus 100 / 100, 6/s; +2 qualifying projectile hit, loses 50% on damage |
| Wizard | 9 | 1 / 4 | 0.5 / 1 | Mana 100 / 100, 8/s; +10 kill |
| Brawler | 16 | 2 / 0 | 1 / 1 | Chi 0 / 100, 2/s; +8 qualifying combo within 60 ticks |
| Assassin | 10 | 3 / 1 | 0.5 / 0.5 | Energy 100 / 100, 10/s; +15 qualifying behind hit |

These are code-read authored values; actual gain follows existing host qualification, timing, passives and caps. No new class resource rule. Halves are floored over accumulated growth by the stat calculator. Effective attributes retain existing family/core passive contributions. Raw allocations contribute STR +2 physical ATK, INT +2 magic ATK and +1 magic DEF, VIT +12 HP and +1 physical DEF, AGI +40 attack-speed bps; equipped family adds +1 ATK per effective point of its own attribute. A neutral 10,000 attack-speed value reaches the existing 20,000 hard cap at 250 effective AGI without other speed modifiers. Additional AGI still grants ATK to AGI-scaling families but no more speed at that cap. For example, Lv.80 50/50 family-stat/VIT has 248 primary points and is already near the cap before applicable passives. Test around and above caps rather than raising them or treating all later points as equally effective.

Promotion retains the existing attribute refund. Make the old unspent count and placement guidance prominent; do not auto-allocate or force a new build. Historical post-promotion Bronze-min Lv.80 fixtures with all points unspent died first at 5–8 seconds and often fell back to Area 05; placed points delayed first death to 47 seconds or later. This is a usability/survival risk to verify, not proof to weaken gates.

## 3. Skill points, learning and durable migration

Let B be the number of distinct durable first clears in Areas 04–08 (0 to 5), L the legal character level, and R the authoritative rank. Base earns 0 SP. For legal promoted characters the new entitlement is:

- `base = clamp(L - 30, 0, 50) + floor(clamp(L - 80, 0, 120) / 2) + B`.
- `advance = 1` only when Rank II and L is 80 or 81, or Rank III and L is 150 or 151; otherwise 0.
- `earned = base + advance`; unspent = earned minus validated spent points.

This derives the advance from rank and level, rather than granting a saved token or an extra permanent SP. The following scheduled point has been advanced, so entitlement catches up at L82 or L152 (no extra SP on that level), and progression resumes normally thereafter. If banked EXP puts the character at or beyond the catch-up level on promotion, the normal earned points already account for it; do not award twice. Explain this timing in the skill-tree readout.

| Rank/level (all 5 bonus clears) | Current earned | Proposed earned |
|---|---:|---:|
| Rank I 80 | 55 | 55 |
| Rank II 80 / 81 | 55 | 56 |
| Rank II 82 / 83 | 56 | 56 |
| Rank II 84 | 57 | 57 |
| Rank II 150 | 90 | 90 |
| Rank III 150 / 151 | 90 | 91 |
| Rank III 152 / 153 | 90 | 91 |
| Rank III 154 | 90 | 92 |
| Rank III 175 | 90 | 102 |
| Rank III 200 | 90 | 115 |

The old 90-SP class tree grows to 144 SP: three 48-SP branches, each with its previous rows and two new ranked actives costing 9 SP each (1 learn; ranks 2–5 cost 1, 2, 2, 3). Per profession there are 12 actives total. The new level cap enables maxing two branches and investing 19 SP in the third when all five bonus clears are earned. Keep the 0–5 first-clear bonus, existing skill books/capstones and respec costs.

Row 5: Rank II+, Lv.80+, at least 14 SP spent in earlier branch rows. Row 6: Rank III+, Lv.150+, at least 18 SP spent in earlier branch rows. Requirements are independent of the numerical level alone (e.g. Rank I Lv.80 cannot learn II; Rank II Lv.150 cannot learn III). Retain the existing investment-based style rather than forcing Row 5 to be taken before Row 6 if the earlier branch-SP requirement is otherwise satisfied. No additional book, forced equip, auto-learning, or one-ultimate-only rule. A fully spent legal tree at promotion has at least one sufficiently invested branch (50–55 SP across three at II; 85–90 across three at III), so the advanced SP makes an eligible new option immediately purchasable. Someone wanting a different branch still invests/respecs normally.

**Save v10:** before migrating, validate v9 rows with the old entitlement and old catalog/gates (old curve stops granting SP above 150); then recompute earned/unspent under v10, preserving valid previous learned ranks, books, loadout, profession/rank, gear, EXP, and other profile fields. The advance makes some v9 rows at or below Lv.150 change, not only above Lv.150. Retain the first exact v9 backup once as `profile.v9.json`, following the existing v8 backup contract; an interrupted/failed durable replacement must preserve the original and not double-grant. Old builds reject v10 as unsupported, not corrupt rows; do not promise downgrade compatibility. Test both the learn transaction and save restore gates, across bonus clears, bank releases, rank thresholds, existing fully spent builds, respec, insufficient points, wrong rank/class, duplicate or invalid learned rows, and save failure.

## 4. Authored skill identities and behavior

The exact initial numeric rows, English/Vietnamese names, placeholder icons/VFX, targeting, shapes, impacts, statuses, costs and cooldowns are defined in [RANK_II_III_SKILLS §4](../../v1.0.1/RANK_II_III_SKILLS.md#4-skill-table-proposal-all-numbers-temporary-tuning) at the pinned baseline. Use those IDs. S0 may propose a narrower mechanic using the existing primitive if a row cannot be represented faithfully, but record the reason and keep its player-facing role; do not invent a duplicate primitive or silently alter an approved decision.

| Class / family | Rank II (ID suffix) | Rank III (ID suffix) |
|---|---|---|
| Warrior / sword | lunging_thrust | heaven_cleave |
| Warrior / saber | blood_leap | red_reckoning |
| Warrior / hammer | aftershock | worldbreaker |
| Archer / slingshot | ricochet_stone | stone_shower |
| Archer / bow | flame_arrow | sunfall_arrow |
| Archer / crossbow | triple_rail | overdrive |
| Wizard / wand | arcane_beam | starfall |
| Wizard / rod | flame_wall | cataclysm |
| Wizard / spellbook | binding_verse | forbidden_page |
| Brawler / gloves | force_palm | one_inch_punch |
| Brawler / knuckle_dusters | bull_charge | titan_drop |
| Brawler / claws | lacerate | primal_howl |
| Assassin / dagger | shadow_strike | shadow_domain |
| Assassin / curved_sword | moon_sweep | severing_moon |
| Assassin / dual_blades | blade_chain | death_trance |

Full ID = class name in lowercase, underscore, then suffix, e.g. `warrior_heaven_cleave`. Preserve existing 15 family identities and 15% matching-family synergy, existing status stacking, stun resistance and slow rules, speed and cooldown bounds. Existing actives/passives/capstones compile identically, including weapon mastery evolution already in main. New rows are ordinary class actives and use the same scheduler/resource/action resolution path. Current mastery thresholds for 40 and 80 are 8,680 and 33,280 cumulative family XP; weapon active coefficients reach ×1.15 at 40 and ×1.30 with cooldown ×0.85 at 80, not stacking. Those are weapon-active evolution, not an automatic new-class-ultimate multiplier. No new art; keep only registered existing icon and VFX aliases while the new behavior is tuned.

### Automatic resource reserve (D126)

A typed authored `auto_reserve` flag on class action definitions is true for all 15 new ultimates. It survives action copying, does not persist a second gameplay ledger, and is false for old definitions. In ordinary automatic slot traversal and custom tactics **fallback only**, slot priority remains left to right:

1. A slot may reserve only if its actor is alive, auto is enabled and context permits a class request, the slot is not explicitly held, cooldown is ready, the existing legal target/shape/self-status requirements and any applicable line-wait behavior would allow a cast, and the sole unmet requirement is insufficient resource.
2. Such a slot suppresses *later class slots only* for that evaluation; it does not suppress earlier slots, explicit tactic actions (including their holds), the equipped weapon active (existing validation requires zero resource cost), manual requests, or normal actions. A terminal slot reserves nothing downstream. Two reserving slots respect first-eligible priority. No independent timer/spend/queue is introduced.
3. When affordable and otherwise eligible, request the action at its next ordinary evaluation or tactics poll (currently every 6 ticks) through the existing scheduler. A request is not evidence of a started/landed cast. If target legality, cooldown, status, stun, explicit hold or another prerequisite changes, stop reserving; do not carry stale reservation across attempts, pause/intermission, actor or weapon/slot swap. Living-target selection and existing area/line policies remain unchanged.
4. The live and preview tactics outcome must agree on the actual reason. Current `TacticsPhase._reason` checks resource before range/covered self haste; ordinary auto-cast filters unaffordable slots before checking targets. Neither permits inferring that resource alone is the blocker. Explicitly validate the mixed-blocker cases and preserve all old behavior when the flag is false.

Acceptance includes low pool + in range; low pool + out of range; low pool + covered haste; no target; cooldown; stun; explicit hold/cast; line wait; two flagged slots; slot four; pool exactly equals cost; weapon and normal unaffected; pause/attempt reset; flag copy; duplicate deterministic traces. In controlled continuous legal-target tests with no hit/resource loss or other spends, Warrior/Brawler's 2/s passive rate reaches cost 80 in 40 simulation seconds, and a 100 cost in at most 50 seconds from zero; test exact tick boundaries according to current regen scheduling. Real fights have extra gains, loss, target changes, action locks and possible death, so do not apply this simple arithmetic as live ultimate-uptime proof.

## 5. Gear supply and gates

| Enter rank | Existing requirements | Newly usable ceiling |
|---|---|---|
| I | Base Lv.30, current durable Foundation/Area 03 boss proof, existing profession choice and grandfathered behavior | Tier II from Lv.30; Tier III from Lv.55 |
| II | Rank I Lv.80, Area 08 cleared, 3 durable Herald clears (Class Fragments), equipped Gear Score ≥172 (G2) | Tier IV from Lv.80 |
| III | Rank II Lv.150, Rift best floor ≥20, 10 durable Herald clears, equipped Gear Score ≥275 (G3) | Tier V from Lv.150 |

Class Fragments are derived from the saved Area 08 boss-clear counter, not separate item drops or spendable currency; preserve this. Gear Score uses the equipped item contribution rows, not current character stat points; floors are approximately 90% of the lowest eight-piece minimum Bronze profession totals (Tier III 192, IV 306). They are eligibility, not guaranteed combat readiness. Keep every gate, including durable revision/transaction and failure behavior, unchanged.

Tier I/II/III/IV/V authored flat roll scales are ×1 / ×2.2 / ×4 / ×6.4 / ×9.6; IV represents +60% and V +50% compared with the preceding tier's flat rolls, not equivalent final sheet-stat or DPS increases. Tier IV/V reuse current Tier III visual and enhancement/salvage factors. Lower tiers remain equippable subject to normal eligibility.

Area 08 ordinary rewards and newly earned Rift Silver offers are rank-aware; old pending offers retain their earned tier. The Area 08 first-clear chest can be earned before promotion and must never be retroactively rerolled as a higher-tier reward. Existing merchant generation reads boss/area tier (Tier III in Area 08), with only three tiers of pricing, not current rank. Do not advertise rank-aware merchant supply, start indexing nonexistent Tier IV/V prices, or introduce unapproved restock/prices. Review earned drops and Rift offers as the supported gear path; if actual acquisition is too slow, propose a separately measurable economy fix rather than secretly changing rewards. No fixture gear may be counted as earned supply.

Existing Wave 5 headless Lv.150 Rank II Tier IV Rift cases: Gold max rolls/mastery 0 cleared all 40 class×boss cases using only first family per class; Silver max rolls/mastery 40 solved the tested Warrior/Archer/Assassin versus Herald while Wizard/Brawler had already won without mastery; minimum Bronze/mastery 0 failed before floor 20 for all three Warrior and Assassin families in the recorded Herald cases. This is staged baseline evidence, not proof for every family or new skill. Rank III ability is unavailable during the Rank II floor 20 gate. Do not weaken the gate or use the ultimate to prove it; a surviving Rank II path with legally earnable gear is required.

## 6. Numerical review (S0, before any skill implementation)

Record a single auditable verdict with exact SHA, sources, arithmetic, assumptions, owner-locked rules and provisional tuning. No implementation until S0 is accepted by the OC and Advisor (and independent reviewer where the approved workflow requires), and the owner has explicitly started the approved plan. Use the existing handoff priority: numerical review of progression and skill proposal **before S1**.

Every row of the review labels evidence **code-read**, **computed**, **historical measured (state method and fixture)**, or **NOT_MEASURED**; do not present a model as playtest or new skill behavior as already implemented. Minimum review content:

- Recompute the displayed XP curve and threshold transitions, AP/SP totals/advance/catch-up and rank gates, slot count, every branch cost and legal specialization; trace migration of legacy rows and banked EXP.
- Assess actual resources by class, initial pool, passive regen, qualified hit/kill/combo/behind gains, damage loss, caps, and authored skill costs/CDR/slot-order demand. Compare time to first eligibility, expected spend per cooldown, and potential resource starvation. Verify the reserve contract against current ordinary and tactics paths.
- For all 30 new rows, identify single-target burst, pack clear, mobility, setup or utility role; exact new coefficient per impact, impact count, zone pulse semantics, chain falloff/unique targets, damage channel/synergy, cost, cooldown, wind-up/reach/coverage, status and boss immunity. Compare at ranks 1 and 5 against same-family existing actives and relevant capstone upgrades. Include theoretical coefficient per cast, per resource unit and per cooldown second, clearly excluding DEF/crit/actual hit rates unless modeled explicitly. A new active is not automatically better in all contexts; utility must show a concrete benefit, not merely larger raw coefficient.
- For example, unmodified Whirl R1 is 3 × 70% = 210%, 40 Rage / 10 s; Heaven Cleave R1 is 3 × 140% = 420%, 80 Rage / 60 s: same coefficient per resource, double burst and only one third theoretical coefficient/CD second. At R5 Whirl + Maelstrom is 5 × 98% = 490% versus Heaven Cleave 600%, thus about +22% raw burst, not six times stronger. Blade Chain's 6 distinct-target × 90% is 540% across a pack but only 90% on a lone target. Forbidden Page's 16 proposed pulses only reach their full coefficient total if the target remains in the zone; verify scheduler semantics.
- Read and compare Area 08/Rift enemy and reward data, actual G2/G3 and tier supply, upgrade pricing/slots, mastery credit and gear-score calculations. For each proposed tuning change, record evidence, old/new values, impact and whether it changes an owner-locked rule. Unapproved EXP/gate/economy retunes are prohibited. No new status/delivery engine if an existing typed mechanism can represent the identity.
- Record testable acceptance criteria and outstanding measurement gaps. If a proposed row cannot compile using the supported mechanics or a legal promotion/level/SP state cannot satisfy the budget, resolve the design contradiction before S1. Never make a failing runtime test pass by redefining success post hoc.

## 7. Pilot, scale and verification

Pilot the complete playable **Warrior/sword** slice first (Lunging Thrust / Heaven Cleave). Warrior previously had gate survival problems in minimum Bronze and starts with zero Rage, making both meaningful. It exercises rank-aware selection, SP, slot extension, icon/text and cast feedback, class-active lunge and final impact status, reserve, save/reload, and an earned Rank II route to the Rank III gate. Supplement with focused cases for 100/100 Mana, self-Haste, range/hold combinations, and other primitive-specific tests; do not declare the other 14 families verified from a sword pilot.

Pilot acceptance: legal boundary fixtures on both sides of promotion; genuine advancement transaction with correct old gear/skills and earned prerequisites (fixture validation is not an organic playthrough); no double EXP/SP, old and new v9/v10 round-trip; selected new skill learned and slotted, legal runtime cast lands intended effect and retains build after reload; reserve on/off behavior and slot 1 vs slot 4; existing build yields deterministic legacy traces; Rank II has no ultimate during Rift qualification; verify the selected family's actual baseline-vs-candidate survival, XP throughput and gear drops. Stop and review pilot before bulk content integration.

Expansion acceptance:
- 95 catalog nodes across five classes (90 non-core), 144 SP per class, all 30 new IDs unique and available only when legal. Compile 30 × 5 ranks × 3 profession families = 450 matching/off-family combinations. Verify unchanged old definitions, malformed row rejection, and actual host cast/effect at both endpoint skill ranks for every new active, including targeting, movement, area boundaries, chain uniqueness, status qualification, copy and deterministic replay. No branch by specific skill ID in generic engine.
- Use the same class/family, level, allocated points, legal SP budget, gear/rolls, mastery, seed and attempt for baseline and candidate at minimum three fixed seeds (proposed test coverage). Compare actual cast starts/lands, damage, time to first ultimate, casts per encounter, resource inflow/spend/full/empty time, survival, clear time and XP/hour. Use a controlled sustained legal-target lane of at least 180 simulation seconds (twice the longest proposed base ultimate CD) to reveal starvation; short real encounters may end earlier and must be reported honestly. For each identity, demonstrate meaningful benefit in its intended scenario (temporary review guide: ~10% improvement in its declared metric or a useful discrete mechanic), without mandating universal DPS dominance. Preserve old loadout clear ability and show each profession retains a viable legally geared route; do not mandate lowest eligible Bronze winning all bosses. If candidate retunes fail, return findings and retest rather than lowering criteria.
- Measure Area 08 XP by existing Lv.80/90/115/149 points, add Rank III Lv.150/175/199 points, and sample earned-gear progress, kill frequency, deaths/fallback, usable-drop time/quality/slot, and provision of G2/G3 vs Rift success. Include all 15 family builds in targeted Rank II Rift20 gates and matched baseline comparisons; keep no new ultimate at that gate. Fixtures are for deterministic comparison, separate from organically earned economy/owner play.
- Full HD (1920×1080) is the master design. Six rows and their lock reasons, branch investment, SP/catch-up, skill effects/cost/cooldown, existing selected loadout and reserve priority are legible with no clipping or overlap. Verify in actual Godot at 1920×1080 and scaled 1280×720, English and Vietnamese, pre- and post-promotion. Do not claim screenshot art/mockups, web board rendering or Linux headless tests establish native Windows/iGPU QA.
- Preserve independent tester/reviewer evidence at exact SHA, affected focused GUT tests then one full feature gate before integration. Never run multiple heavy Godot jobs together. The entire playable 30-skill feature is integrated only when verified; no partially authored tree on main. Report unrun native/device/playtest checks as NOT_RUN, never substituted by CI.

## 8. Execution boundary

This is a design input to the OC's Superpowers implementation plan, not a second executable checklist. Plan includes S0 numerical review, pilot, expansion, dependency/path ownership, precise verification and rollback, and full-gate integration per D133. Owner's explicit start and approved Team V2 workflow are required before runtime work. No public release or tag, no force-push, no unapproved gameplay/economy updates, no claimed tests without actual evidence. Documentation may record decisions and subsequent measured tuning without reopening the elected approach or changing any locked rule.