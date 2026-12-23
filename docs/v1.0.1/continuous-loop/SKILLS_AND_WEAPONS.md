# Continuous Loop — Skills, Weapons, Tiers and Mastery Evolution

Status: **planning spec**, 2026-12-19, written under the owner's delegation of the same day. Parent: [CONTINUOUS_LOOP_PLAN](../CONTINUOUS_LOOP_PLAN.md) §4.6. Base: `develop/v1.0.1` `e3b6a22`. This file adds delegated defaults **EXT-19 … EXT-39**. It changes no V101-D decision, no W2 lock, no stable ID, unit or clock. All numbers are authoring starting points for P2/P3 content tables; none is a measured balance result. Implementation still needs the normal assignment, review and test gates ([REVIEW_HANDOFF](../../REVIEW_HANDOFF.md), [reuse lock R01–R08](../REUSE_ARCHITECTURE_LOCK.md)).

Units used everywhere: **ticks at 60 Hz** (60 ticks = 1 s), **world units (u)**, **basis points (bps)** where 10,000 bps = 100%. Timing scales once by the matching speed channel: `ceil(base_ticks × 10000 / speed_bps)`; cooldowns by CDR: `ceil(base_cd × (10000 − cdr_bps) / 10000)` ([DATA_CONTRACT_LOCK](../DATA_CONTRACT_LOCK.md) C03). Damage stays the single fixture formula `max(1, floor(ATK × coefficient_bps / 10000) − channel DEF)`; same-channel additive terms (e.g. `+20% STR`) are summed **before DEF with one rounding** (W2 lock 2026-12-17 01:54).

## 0. Short answer: does a Tier 2 weapon give a new skill?

**No.** A family keeps exactly one normal, one weapon active and one weapon passive at every tier (V101-D01, D22). Tier changes **numbers only** (D17: effectiveness = equipment tier + per-family mastery). New *behavior* comes from two places only:

1. **Mastery evolution** of the family (D19 — milestones of the weapon skill itself, no separate mastery tree): stages at mastery Lv 5, 8, 15, 25, 40, 60 (§3).
2. **The class skill tree** at Rank I (D20–D22): 6 actives + 3 branch passives + 1 core passive + 3 capstones per profession (§5).

So a Warrior swapping a Tier 1 Sword for a Tier 2 Sword gets more Physical ATK and a +10% stronger weapon active; a Warrior whose Sword mastery reaches 40 gets the active's second form regardless of the Sword's tier.

## 1. Weapon and gear tiers (EXT-19)

| Tier | Min character level | Min class rank | Who can equip | Drops in |
|---|---|---|---|---|
| T1 | 1 | base | Base: the five trial families + all armor; Rank I: own-class families + all armor | Areas 01–03 (existing W2 tables for Area 01) |
| T2 | 30 | rank_1 | Rank I, own-class families only; armor shared by all classes | Areas 04–06 |
| T3 | 55 | rank_1 | Rank I, own-class families only; armor shared by all classes | Areas 06 (boss only) – 08, Void Rift |

Rules (D06): eligibility checks character level, class rank and class/weapon restriction; an eligible lower-tier item stays usable. Base is capped at Lv.30 so it can never equip T2. After permanent profession choice, weapon eligibility follows the chosen class (D01); armor has no class restriction (EXT-19). `min_character_level` of a dropped item is its tier floor (1 / 30 / 55); roll ranges do not vary inside a tier, so one template per slot per tier is enough (EQUIPMENT_PLAN E3: do not multiply templates). `item_level` (display and future Gear Score) = band start of the area that dropped it.

**Code impact:** `V101ItemTemplate.validate()` today rejects `tier != 1` and caps `min_character_level` at 80; T2/T3 need that validator widened with tests, nothing else.

### 1.1 Main-stat roll ranges

T1 weapon ranges are the existing locked W2 trial values (`V101W2TrialRewardContent`: Bronze 20–22, Silver 23–25, Gold 26–28 flat attack on the family channel). Every other T1 range below is new (EXT-19). T2 = T1 × 2.2, T3 = T1 × 4.0, each bound rounded half-up. Quality remains a roll inside the tier (D07–D09); new items roll **Bronze 0 / Silver 1 / Gold 2** affixes (W2 lock 02:02), Gold quality only from bosses (W2 lock 01:55; Void Rift extension is a separate owner-confirm item in the parent plan).

| Slot | Main stat (all rows roll) | T1 Bronze / Silver / Gold | T2 Bronze / Silver / Gold | T3 Bronze / Silver / Gold |
|---|---|---|---|---|
| weapon | Physical ATK or Magic ATK (family channel) | 20–22 / 23–25 / 26–28 | 44–48 / 51–55 / 57–62 | 80–88 / 92–100 / 104–112 |
| helmet | Physical DEF | 2–3 / 3–4 / 4–5 | 4–7 / 7–9 / 9–11 | 8–12 / 12–16 / 16–20 |
| helmet | Magic DEF | 2–3 / 3–4 / 4–5 | 4–7 / 7–9 / 9–11 | 8–12 / 12–16 / 16–20 |
| chest | Max HP | 20–24 / 25–29 / 30–34 | 44–53 / 55–64 / 66–75 | 80–96 / 100–116 / 120–136 |
| chest | Physical DEF | 3–4 / 4–5 / 5–6 | 7–9 / 9–11 / 11–13 | 12–16 / 16–20 / 20–24 |
| pants | Physical DEF | 2–3 / 3–4 / 4–5 | 4–7 / 7–9 / 9–11 | 8–12 / 12–16 / 16–20 |
| pants | Max HP | 10–12 / 13–15 / 16–18 | 22–26 / 29–33 / 35–40 | 40–48 / 52–60 / 64–72 |
| gloves | Physical DEF | 2–3 / 3–4 / 4–5 | 4–7 / 7–9 / 9–11 | 8–12 / 12–16 / 16–20 |
| gloves | Magic DEF | 1–2 / 2–3 / 3–4 | 2–4 / 4–7 / 7–9 | 4–8 / 8–12 / 12–16 |
| boots | Physical DEF | 2–3 / 3–4 / 4–5 | 4–7 / 7–9 / 9–11 | 8–12 / 12–16 / 16–20 |
| boots | Magic DEF | 1–2 / 2–3 / 3–4 | 2–4 / 4–7 / 7–9 | 4–8 / 8–12 / 12–16 |
| necklace | Max HP | 12–15 / 16–19 / 20–23 | 26–33 / 35–42 / 44–51 | 48–60 / 64–76 / 80–92 |
| necklace | Magic DEF | 3–4 / 4–5 / 5–6 | 7–9 / 9–11 / 11–13 | 12–16 / 16–20 / 20–24 |
| ring | Physical ATK | 3–4 / 4–5 / 5–6 | 7–9 / 9–11 / 11–13 | 12–16 / 16–20 / 20–24 |
| ring | Magic ATK | 3–4 / 4–5 / 5–6 | 7–9 / 9–11 / 11–13 | 12–16 / 16–20 / 20–24 |

A slot with two rows rolls both. Weapon Gloves (Brawler family) and the armor **gloves** slot stay separate (W2 lock).

### 1.2 Affix pool (EXT-22)

Existing T1 W2 affixes keep their exact ranges: `guard` Physical DEF 1–2, `ward` Magic DEF 1–2, `stamina` Max HP 2–4. New affixes use only approved stat IDs (`LOCK_V1.json` `stat_ids`). Flat affixes scale ×2.2 / ×4.0 like main stats; speed and CDR affixes scale ×1.5 / ×2.0 so speed caps (5,000–20,000 bps, CDR ≤ 5,000 bps) are not reached by gear alone. No duplicate affix on one item.

| Affix | Stat | Kind | T1 | T2 | T3 | Allowed slots |
|---|---|---|---|---|---|---|
| `guard` | `physical_def` | flat | 1–2 | 2–4 | 4–8 | all except ring |
| `ward` | `magic_def` | flat | 1–2 | 2–4 | 4–8 | all except ring |
| `stamina` | `max_hp` | flat | 2–4 | 4–9 | 8–16 | all |
| `might` | `physical_atk` | flat | 1–3 | 2–7 | 4–12 | weapon (physical), gloves, ring |
| `sorcery` | `magic_atk` | flat | 1–3 | 2–7 | 4–12 | weapon (magic), necklace, ring |
| `haste` | `attack_speed` | percent_bps | 100–200 | 150–300 | 200–400 | weapon (physical), gloves |
| `focus` | `cast_speed` | percent_bps | 100–200 | 150–300 | 200–400 | weapon (magic), necklace |
| `alacrity` | `cooldown_reduction` | percent_bps | 100–200 | 150–300 | 200–400 | necklace, ring |
| `velocity` | `projectile_speed` | percent_bps | 200–400 | 300–600 | 400–800 | weapon (projectile families) |
| `stride` | `move_speed` | flat | 3–6 | 5–9 | 6–12 | boots |

`stride` uses `move_speed` flat world units/s; it is the only movement modifier and needs the cap review the EQUIPMENT_PLAN asks for before activation.

### 1.3 Tier bonus on the weapon active (EXT-19)

Effective weapon-active `coefficient_bps = floor(base_bps × (10000 + 1000 × (tier − 1)) / 10000)`: T1 ×1.0, T2 ×1.1, T3 ×1.2. Applied once when the action is accepted (action stat snapshot), never in presentation. Supplemental attribute terms (`+20% STR` etc.) are **not** multiplied. Normals get no tier coefficient; the higher main stat already raises them. Example: Sword active 18,000 → T2 19,800 → T3 21,600 bps; Slingshot active per arrow 11,000 → 12,100 → 13,200.

## 2. Shared primitives used by this spec

R01/R05: every effect below is data on one of these mechanics. No class or family name ever switches code.

| ID | Primitive | Status | Used by |
|---|---|---|---|
| E1 | Melee contact, single selected target (`MELEE`, `SWEPT_SELECTED_TARGET`) | exists | Sword, Gloves, Dagger, Hammer, Claws, Knuckles |
| E2 | Straight projectile, first eligible contact (`FIRST_ELIGIBLE_CONTACT`) | exists (W2) | Slingshot, Bow, Crossbow, Fan of Knives |
| E3 | Guided projectile (`TRACK_LOCKED_TARGET`) | exists | Wand, Rod, Spellbook, Arcane Barrage |
| E4 | Ordered multi-impact (`impact_offsets`), optional `split_total_pre_defense`, `stop_on_invalid_original_target`, `freeze_projectile_heading` | exists (W2) | Slingshot/Dagger actives, all multi-hit skills |
| E5 | Supplemental attribute term (`supplemental_attribute_id`, `supplemental_coefficient_bps`) | exists (W2) | Gloves, Dagger actives |
| E6 | Mastery normal splash (48 u, nearest, 80% pre-DEF, non-recursive) | exists (W2, trial families) | All 15 families (§3) |
| E7 | Typed stat contribution (flat / percent_bps), incl. % of allocated attribute | exists | All passives |
| N1 | `impact_shape`: circle, cone (angle + range), line (length + width), ring (inner/outer); `max_targets`; stable order = distance, then actor ID | **new, P1** (telegraphed archetype and boss areas, WORLD_AND_LOOT §2.8) | Cleave/AoE normals and most class skills |
| N2 | `typed_status`: Slow, Burn, Stun (≤ 30 ticks), Armor Break, Haste — duration ticks, magnitude bps, refresh-not-stack (keep higher magnitude), bosses immune to Stun and take half Slow | **new, P2** | Skills, mastery 40, elites |
| N3 | `class_resource`: pool 0–100, time regen per tick, event generation, cost paid on accepted start (D23/D24) | **new, P2** | All class actives |
| N4 | `caster_displacement`: dash to target / through a line / blink behind target; displacement resolved in simulation, body collision respected at the endpoint | **new, P2** | Pounce, Spinning Dash, Shadowstep, Iron Rush, Blade Dance |
| N5 | `pierce_count` and `chain_jumps` on projectiles / instant hits | **new, P2** | Bow, Rod, Piercing Shot |
| N6 | `ground_zone`: persistent area for N ticks, pulse every K ticks applying damage and/or a status | **new, P1** (Matron puddles, WORLD_AND_LOOT §2.8) | Arcane Sigil, Trap, Glyph, Fault Line |
| N7 | `actor_facing` (parent plan §4.3) + `from_behind` test (attacker inside the 180° arc opposite the victim's facing) | **new, P1** | Assassin resource, Backstab, Shadowstep, Dual blades passive |
| N8 | `conditional_modifier`: bonus bps when a condition holds (target full HP, target HP ≤ x%, distance ≥ d, target has status, self HP missing) | **new, P2** | Saber, Crossbow, Eagle Eye, Predator, Bloodlust, executes |
| N9 | `action_counter`: per actor, per family counter of accepted normals; reset on family swap; triggers an empowered variant every Nth | **new, P2** | Mastery 60 signatures, Tremor |
| N10 | `self_heal`: heal caster by % of damage dealt or % max HP, through the single HP path (shares one HP path with `heal_allies_in_radius`, an N10 variant used by Totem and Abbess in P2) | **new, P2** | Claws passive, Second Wind |
| N11 | `frontal_damage_reduction`: damage from inside the victim's front arc (uses N7) reduced by bps | **new, P1** | Shieldbearer, Quarry Colossus |
| N12 | `hold_range` movement: keep a preferred distance band from the target inside arena bounds and leash | **new, P1** | Spitter, Caster, Archer/Wizard Defensive preset |
| N13 | `on_death_spawn`: authored children spawned at the death position through the existing spawn service, once per death | **new, P2** | Splitter |

Thirteen new primitives (five in P1: N1, N6, N7, N11, N12; eight in P2) is the honest cost of 15 families and 30 class actives. Each needs a design note, focused deterministic tests and an R02 data-only variant proof before content uses it. If the owner wants fewer, drop N4 and N6 first: replace dashes with ranged contact and zones with multi-impact circles.

## 3. The 15 weapon families (EXT-23)

Timing columns: **impact/release tick** and **end tick** from action start, at neutral speed. `cd` = cooldown ticks. Trial-family rows equal the current W2 code (`V101W1BattleContent`, `V101W2BaseWeaponContent`) and W2 locks; do not edit them through this spec. DPS check: melee normals target ≈ 330 bps/tick on one target, ranged ≈ 235–275, multi-target normals lower per target.

### 3.1 Normals

| Family | Class | Trial | Delivery | Range u | Impact / end | cd | Coefficient bps | Channel | Speed | Scaling attr. | Notes |
|---|---|---|---|---|---|---|---|---|---|---|---|
| sword | Warrior | trial | melee contact | 30 | 12 / 30 | 30 | 10,000 | Physical | attack | STR | locked (W1): cancel windows 5–6, 15–16 |
| saber | Warrior |  | cone 70°, 45 u, max 3 | 45 | 14 / 33 | 33 | 9,000 each | Physical | attack | STR | N1 |
| hammer | Warrior |  | melee contact | 40 | 22 / 48 | 48 | 16,000 | Physical | attack | STR |  |
| slingshot | Archer | trial | straight projectile, first contact, 420 u/s, r 3, TTL 81 | 280 | 12 / 36 | 36 | 9,500 | Physical | attack | AGI | W2 lock, buffed 2026-12-23 (V101-D40) |
| bow | Archer |  | straight projectile, first contact, 520 u/s, r 3 | 360 | 14 / 40 | 40 | 9,500 | Physical | attack | AGI |  |
| crossbow | Archer |  | straight projectile, first contact, 600 u/s, r 4 | 320 | 20 / 60 | 60 | 15,000 | Physical | attack | STR |  |
| wand | Wizard | trial | guided projectile, 300 u/s, r 8, expiry 61 | 300 | 12 / 30 | 30 | 10,000 | Magic | cast | INT | locked (W1) |
| rod | Wizard |  | guided projectile 320 u/s, r 8; impact circle 30 u: others 50% (max 3) | 300 | 14 / 36 | 36 | 9,500 | Magic | cast | INT | N1 |
| spellbook | Wizard |  | 2 guided orbs 300 u/s, release 10 and 20, 2nd to nearest distinct target (same target if alone) | 280 | 10, 20 / 34 | 34 | 6,000 per orb | Magic | cast | INT | E4 |
| gloves | Brawler | trial | forward punch, melee contact | 30 | 10 / 33 | 33 | 11,000 | Physical | attack | STR | locked (W2) |
| knuckle_dusters | Brawler |  | 2-hit jab, melee contact | 28 | 6, 12 / 22 | 22 | 3,600 per hit | Physical | attack | STR | E4 |
| claws | Brawler |  | 3-rake combo, melee contact | 32 | 6, 12, 18 / 30 | 30 | 3,500 per hit | Physical | attack | AGI | E4 |
| dagger | Assassin | trial | overhead slash, melee contact | 35 | 8 / 24 | 24 | 8,000 | Physical | attack | AGI | locked (W2) |
| curved_sword | Assassin |  | arc 90°, 40 u, max 2 | 40 | 9 / 27 | 27 | 8,500 each | Physical | attack | AGI | N1 |
| dual_blades | Assassin |  | alternating stabs, melee contact | 30 | 5, 10 / 18 | 18 | 3,000 per hit | Physical | attack | AGI | E4 |

**Scaling attribute** (D14, parent plan EXT-06): the family attribute gives **+1 ATK on the family channel per point**, on top of the generic coefficients (STR +2 PATK, INT +2 MATK…). Crossbow scales on STR to give Archer a heavy option; Claws on AGI to give Brawler a fast option.

### 3.2 Weapon actives (cooldown only, no resource — D23)

| Family | Active | Delivery / shape | Impacts / end | Coefficient bps (T1) | cd | Max targets | Notes |
|---|---|---|---|---|---|---|---|
| sword | Descending Slash | melee contact 30 u | 12 / 30 | 18,000 (incl. +10% ATK, one rounding) | 180 | 1 | locked (W2 01:54) |
| saber | Crescent Slash | cone 120°, 60 u | 14 / 36 | 15,000 each | 240 | 5 | N1 |
| hammer | Ground Slam | circle 70 u on caster | 20 / 44 | 17,000 each + Stun 18 | 300 | 6 | N1, N2 |
| slingshot | Triple Shot | 3 sequential straight arrows, frozen heading, 280 u | 12, 20, 28 / 40 | 11,000 per arrow | 180 | 1 per arrow | locked (W2 02:02, 02:10) |
| bow | Piercing Arrow | straight projectile 360 u, pierce 3 | 24 / 48 | 20,000 per target | 300 | 3 | N5 |
| crossbow | Bolt Burst | 3 bolts at original target, frozen heading | 12, 18, 24 / 40 | 9,000 per bolt | 240 | 1 | E4 |
| wand | Arcane Orb | guided projectile 300 u | 12 / 30 | 18,500 Magic (incl. +15% MATK) | 150 | 1 | locked (W2 01:54) |
| rod | Chain Lightning | instant magic, first target ≤ 260 u, 3 jumps ≤ 90 u, 4 ticks apart | 16 / 36 | 14,000 → ×0.8 per jump (11,200 / 8,960 / 7,168) | 270 | 4 | N5 |
| spellbook | Arcane Sigil | ground zone 60 u at target, 240 ticks, pulse every 30 | 18 / 36 | 3,500 Magic per pulse (8 pulses) | 480 | 6 | N6 |
| gloves | Forward Punch | melee contact 30 u | 12 / 34 | 12,000 + 20% STR, one rounding | 240 | 1 | locked (W2 02:05, 02:10) |
| knuckle_dusters | Shockwave Punch | line 90 × 24 u | 12 / 32 | 16,000 each | 240 | 5 | N1 |
| claws | Pounce | dash to target ≤ 120 u, then contact | dash 0–10, impact 14 / 34 | 20,000 | 300 | 1 | N4 |
| dagger | Triple Slash | 3 strikes, same original target, stop on loss | 8, 13, 18 / 28 | 16,000 + 10% AGI total, split | 240 | 1 | locked (W2 02:02, 02:10) |
| curved_sword | Spinning Dash | dash through line 100 × 30 u | dash 0–12, impact 12 / 30 | 15,000 each | 270 | 5 | N1, N4 |
| dual_blades | Flurry | 6 hits, same original target, stop on loss | 6, 10, 14, 18, 22, 26 / 36 | 24,000 total, 4,000 per hit | 270 | 1 | E4 |

### 3.3 Equipped-family passives (only while that family is equipped — D22)

| Family | Passive (mastery < 25) | At mastery 25 (×2) | Notes |
|---|---|---|---|
| sword | +5 flat Physical ATK | +10 flat | locked (W1) |
| saber | +1,000 bps Physical ATK vs targets at full HP | +2,000 bps | N8 |
| hammer | +800 bps Physical DEF | +1,600 bps |  |
| slingshot | +500 bps Attack Speed | +1,000 bps | locked (W2) |
| bow | +500 bps Projectile Speed, +300 bps Physical ATK | +1,000 / +600 bps |  |
| crossbow | +1,000 bps damage vs large and boss enemies | +2,000 bps | N8; uses enemy group tag (small/medium/large/boss) |
| wand | +5 flat Magic ATK | +10 flat | locked (W1) |
| rod | +500 bps Cast Speed | +1,000 bps |  |
| spellbook | +1,000 bps class-resource regen (Mana); no effect in Base | +2,000 bps | N3 |
| gloves | +5% VIT, +3% STR (effective, not allocated points) | +10% / +6% | locked (W2 02:05) |
| knuckle_dusters | +500 bps Attack Speed | +1,000 bps |  |
| claws | Heal 2% of damage dealt | 4% | N10 |
| dagger | +5% AGI (effective) | +10% | locked (W2) |
| curved_sword | +5% AGI (effective), +300 bps Move Speed | +10% / +600 bps |  |
| dual_blades | +500 bps damage from behind | +1,000 bps | N7, N8 |

## 4. Mastery evolution (EXT-20)

Locked inputs: cumulative threshold for mastery level M is `100 + 25(M−1) + 5(M−1)²` XP; credit = 100% of earned character XP to the **family of the accepted lethal action**; mastery level capped by character level with banked surplus; in Base only the wielded family trains; after the permanent profession choice only that profession's families advance, others stay frozen (W2 locks 02:02, 02:05, 02:10; D17–D19, D32). Existing runtime stages: **Lv 5** +10% Physical and Magic ATK while equipped, **Lv 8** normal splash (`V101WeaponMasteryRules`).

Because mastery XP ≈ character XP and the threshold to M60 is only 18,980 XP (character Lv.60 needs ≈ 85,000), mastery effectively tracks character level for the family the player uses. Stages therefore unlock at about the same character level as their number: Base characters can reach **5, 8, 15, 25** on trial families; **40 and 60 require Rank I and a career family** — a trial family that is also the profession's family (e.g. Sword for Warrior) keeps evolving.

| Stage | Mastery Lv | Kind | Rule for every family |
|---|---|---|---|
| S0 | 5 | stat (exists) | +1,000 bps Physical ATK and Magic ATK while equipped |
| S1 | 8 | normal splash (exists for trial) | 1 extra hostile ≤ 48 u from the primary, nearest then lowest actor ID, `floor(primary pre-DEF × 0.8)` vs its own DEF, normals only, non-recursive. Multi-target normals (Saber, Curved sword, Rod) splash only from their first-ranked target and only to a hostile not hit by that impact (EXT-20: extends the W2 splash to the 10 new families) |
| S2 | 15 | active evolves | family row below; same action ID with an evolved variant definition |
| S3 | 25 | passive ×2 | every equipped-family passive value doubles (§3.3 right column) |
| S4 | 40 | active second form | family row below; replaces the S2 variant |
| S5 | 60 | signature normal | every Nth accepted normal of that family is empowered (N9 counter, reset on swap, not saved) |

| Family | S2 · Lv 15 active evolves | S4 · Lv 40 second form | S5 · Lv 60 signature (every Nth normal) |
|---|---|---|---|
| sword | Descending Slash also hits the primary's nearest neighbour ≤ 48 u for 50% (splash rule, 5,000 bps) | Twin Descent: second slash at tick 22 for 60% of the first, end 34 | 4th: +60% coefficient (16,000) |
| saber | Crescent Slash 120° → 180°, max targets 5 → 7 | Crescent Slash applies Armor Break −2,000 bps PDEF, 180 ticks | 4th: cone 70° → 120°, +30% |
| hammer | Ground Slam radius 70 → 95 u | Aftershock: second ring 40–110 u at tick +24 for 60% | 5th: Stun 18 ticks |
| slingshot | 4th arrow released at tick 36, end 48 (same 11,000 per arrow) | Each arrow pierces 1 extra target (N5) | 5th: two arrows at 12 and 18, 85% each |
| bow | Piercing Arrow pierce 3 → 5 | Follow-up arrow along the same heading at tick +12 for 70% | 4th: normal pierces 2 |
| crossbow | Bolt Burst 3 → 4 bolts (tick 30), end 46 | Bolts apply Armor Break −1,500 bps, 180 ticks | 3rd: +80% |
| wand | Arcane Orb impact circle 30 u, others 50% (max 3) | On kill, orb splits into 2 guided orbs to nearest hostiles ≤ 150 u for 60% | 4th: Burn 500 bps MATK per 30 ticks, 180 ticks |
| rod | Chain Lightning 3 → 5 jumps | Chain applies Slow 3,000 bps, 90 ticks | 4th: splash circle 30 → 60 u at 100% |
| spellbook | Arcane Sigil radius 60 → 80 u | Caster inside the sigil gains Haste +1,500 bps attack and cast speed | 4th: a third orb at tick 26 |
| gloves | Forward Punch range 30 → 45 u, line up to 3 targets | Forward Punch Stun 18 ticks | 4th: second impact at +6 ticks for 60% |
| knuckle_dusters | Shockwave line 90 → 140 u | Shockwave Stun 18 ticks | 6th: 4-hit jab (6, 12, 18, 24) |
| claws | Pounce kill refunds 50% of its remaining cooldown | Pounce applies Armor Break −2,000 bps, 180 ticks | 4th: rake hits 2 targets (cone 60°) |
| dagger | 4th strike at tick 23, end 32; total 18,000 + 10% AGI split over 4 | Final strike +50% if target HP ≤ 30% (N8) | 5th: +100% (16,000) |
| curved_sword | Spinning Dash length 100 → 150 u | Spinning Dash applies Slow 3,000 bps, 120 ticks | 4th: circle 45 u around caster, max 4 |
| dual_blades | Flurry 6 → 8 hits (30, 34), total 30,000 | Final Flurry hit applies Armor Break −2,000 bps, 180 ticks | 5th: +100% |

Rules: evolution variants are separate validated `ActionDef`s selected by the mastery level **snapshotted at action start**; an in-flight action never changes form. Stages never stack old variants (S4 replaces S2 but keeps S2's numeric upgrade where the S4 text says so). Tier bonus (§1.3) applies to the evolved coefficient once.

## 5. Rank I class skill trees (EXT-21)

Structure per profession: **1 core passive** (free at Rank I) + **3 branches**, each themed on one class family. Branch rows: **R1 active** (Lv.31, 0 SP in branch) → **R2 passive** (Lv.40, 3 SP spent in branch) → **R3 active** (Lv.50, 6 SP) → **R4 capstone** (Lv.65, 10 SP, consumes 1 class **Skill Book**) that upgrades one active of the branch.

- **Costs (EXT-24):** learn = 1 SP; ranks 2/3/4/5 cost 1/2/2/3 → **9 SP** to max a skill; capstone = **3 SP + 1 Skill Book**, one rank. Per branch max 30 SP, whole tree 90 SP.
- **Supply (EXT-25):** +1 SP per level from Lv.31 to 80 (**50**) + 1 per first clear of each Rank I area boss, Areas 04–08 (**5**) = **55 SP**: about 1.8 branches. Builds are a real choice.
- **Slots (D22):** 2 class-active slots + the weapon-active slot. Any learned class active may be slotted with any family of the class. Learned passives always apply (D22).
- **Branch synergy (EXT-26):** a branch's skills deal **+1,500 bps** (or, for non-damage effects, +15% magnitude) while the branch's family is equipped, snapshotted at action start.
- **Respec (EXT-27):** menu only, outside battle, costs **50 × character level** gold; refunds all SP; capstones stay *known* (book not refunded, re-learning costs 3 SP without a new book). Advancement refunds attribute points (D15) but not SP.
- **Skill Books (D20, EXT-28):** item category `skill_book` (exists in `LOCK_V1.json`), one template per class, class-eligible; drop rules are canonical in [WORLD_AND_LOOT.md](WORLD_AND_LOOT.md) EXT-58: 15% per Rank I boss kill with a 7th-kill pity, 100% on the Herald first clear, fragments at 0.05% per ordinary Rank I kill and 1% per elite, one merchant fragment per refresh; 5 fragments = 1 book. Tradable through Shared Stash between characters of the same class.
- **Damage numbers:** class actives scale on the class's channel (Wizard Magic, others Physical). Rank values are R1 → R5. Coefficient per target unless marked *total*.

### 5.1 Class resources (parent EXT-07; costs EXT-29)

| Class | Resource | Time regen | Combat generation | Start value |
|---|---|---|---|---|
| Warrior | Rage | 2/s | +6 per hit dealt, +4 per hit taken | 0 at run start |
| Archer | Focus | 6/s | +2 per projectile hit; −50% current Focus when hit | 100 at run start |
| Wizard | Mana | 8/s | +10 on kill | 100 at run start |
| Brawler | Chi | 2/s | +8 per melee hit landed within 60 ticks of the previous one | 0 at run start |
| Assassin | Energy | 10/s | +15 per hit landed from behind (N7) | 100 at run start |

Cap 100 for all. Cost is paid on accepted start only (DATA_CONTRACT action instance rule); a rejected or queued intent pays nothing. Resource is per run, not saved.

### 5.2 Warrior

```text
WARRIOR  core: Iron Will (+500 bps Max HP)
  Vanguard [Sword]                  Berserker [Saber]                 Earthbreaker [Hammer]
  R1 War Cry                        R1 Rending Slash                  R1 Earthsplitter                    Lv31, 0 SP in branch
     |                                 |                                 |
  R2 Iron Skin                      R2 Bloodlust                      R2 Tremor                           Lv40, 3 SP in branch
     |                                 |                                 |
  R3 Whirl                          R3 Rampage                        R3 Seismic Ring                     Lv50, 6 SP in branch
     |                                 |                                 |
  R4 Maelstrom (Whirl)              R4 Endless Rampage                R4 Fault Line (Earthsplitter)       Lv65, 10 SP in branch + Skill Book
```

| Branch | Row | Skill | Type | Delivery / shape | R1 → R5 values (bps) | Cost | cd ticks | Impacts / end |
|---|---|---|---|---|---|---|---|---|
| Vanguard | R1 | **War Cry** | active | self, instant | Haste +1200 / 1400 / 1600 / 1800 / 2000 bps attack speed, 480 ticks | Rage 30 | 900 | 4 / 16 |
| Vanguard | R2 | **Iron Skin** | passive | self | +400 / 500 / 600 / 700 / 800 bps PDEF and MDEF | — | — | — |
| Vanguard | R3 | **Whirl** | active | circle 90 u on caster, max 8, 3 hits | 7000 / 7700 / 8400 / 9100 / 9800 per hit | Rage 40 | 600 | 10, 20, 30 / 42 |
| Vanguard | R4 | **Maelstrom (Whirl)** | capstone | Whirl | 3 → 5 hits (40, 50), radius 90 → 110 u, end 62 | +0 | +0 |  |
| Berserker | R1 | **Rending Slash** | active | cone 90°, 70 u, max 6 | 16000 / 17500 / 19000 / 20500 / 22000; Armor Break −1,500 bps, 300 ticks | Rage 30 | 480 | 14 / 34 |
| Berserker | R2 | **Bloodlust** | passive | self (N8) | per 10% missing HP: +100 / 125 / 150 / 175 / 200 bps attack speed (max 10 steps) | — | — | — |
| Berserker | R3 | **Rampage** | active | self | Haste +2500 / 3000 / 3500 / 4000 / 4500 bps attack speed, 360 ticks; normals +3 Rage | Rage 50 | 1,200 | 6 / 18 |
| Berserker | R4 | **Endless Rampage** | capstone | Rampage | each kill during Rampage extends it +60 ticks (max +240) |  |  |  |
| Earthbreaker | R1 | **Earthsplitter** | active | line 160 × 30 u, max 6 | 18000 / 19500 / 21000 / 22500 / 24000; Stun 30 | Rage 35 | 600 | 18 / 40 |
| Earthbreaker | R2 | **Tremor** | passive | self (N9) | every 6 / 6 / 5 / 5 / 4th normal hit: Stun 18 | — | — | — |
| Earthbreaker | R3 | **Seismic Ring** | active | ring 40–110 u on caster, max 10 | 22000 / 24000 / 26000 / 28000 / 30000; Slow 3,000 bps, 120 ticks | Rage 45 | 720 | 24 / 48 |
| Earthbreaker | R4 | **Fault Line (Earthsplitter)** | capstone | Earthsplitter | leaves a line zone 180 ticks: Slow 4,000 bps + 2,000 bps PATK every 30 ticks |  |  |  |

Example builds (55 SP):

| Build | SP allocation | Total | Slotted actives |
|---|---|---|---|
| Whirlwind Vanguard | Vanguard 30 (all max + Maelstrom), Berserker: Rending Slash 9 + Bloodlust 9 + Rampage R4 6, Earthbreaker: Earthsplitter R1 1 | 55 | Whirl + Rampage |
| Quake Breaker | Earthbreaker 30, Vanguard: War Cry 9 + Iron Skin 9 + Whirl R4 6, 1 banked | 55 | Earthsplitter + Seismic Ring |
| Blood Saber | Berserker 30, Vanguard: War Cry 9 + Iron Skin 9 + Whirl R4 6, 1 banked | 55 | Rending Slash + Rampage |

### 5.3 Archer

```text
ARCHER  core: Steady Aim (+300 bps Projectile Speed and +300 bps Physical ATK)
  Hunter [Slingshot]                Ranger [Bow]                      Arbalist [Crossbow]
  R1 Volley                         R1 Piercing Shot                  R1 Heavy Bolt                       Lv31, 0 SP in branch
     |                                 |                                 |
  R2 Quick Draw                     R2 Eagle Eye                      R2 Reload Drills                    Lv40, 3 SP in branch
     |                                 |                                 |
  R3 Trap                           R3 Rain of Arrows                 R3 Scatter Bolts                    Lv50, 6 SP in branch
     |                                 |                                 |
  R4 Barbed Trap (Trap)             R4 Storm of Arrows (Rain)         R4 Explosive Bolt (Heavy Bolt)      Lv65, 10 SP in branch + Skill Book
```

| Branch | Row | Skill | Type | Delivery / shape | R1 → R5 values (bps) | Cost | cd ticks | Impacts / end |
|---|---|---|---|---|---|---|---|---|
| Hunter | R1 | **Volley** | active | 5 sequential arrows, fan ±20°, first contact, 280 u | 7000 / 7600 / 8200 / 8800 / 9400 per arrow | Focus 30 | 480 | 10, 16, 22, 28, 34 / 46 |
| Hunter | R2 | **Quick Draw** | passive | self | +400 / 500 / 600 / 700 / 800 bps attack speed | — | — | — |
| Hunter | R3 | **Trap** | active | ground zone 50 u at nearest enemy, 300 ticks, pulse 60 | Slow 3500 / 4000 / 4500 / 5000 / 5500 bps + 2,500 bps PATK per pulse | Focus 35 | 720 | 12 / 28 |
| Hunter | R4 | **Barbed Trap (Trap)** | capstone | Trap | pulses also apply Armor Break −1,500 bps, 120 ticks |  |  |  |
| Ranger | R1 | **Piercing Shot** | active | straight projectile 400 u, pierce 3 | 20000 / 22000 / 24000 / 26000 / 28000 | Focus 35 | 540 | 20 / 44 |
| Ranger | R2 | **Eagle Eye** | passive | self (N8) | +600 / 700 / 800 / 900 / 1000 bps damage vs targets ≥ 150 u away | — | — | — |
| Ranger | R3 | **Rain of Arrows** | active | circle 80 u at target ≤ 360 u, 5 impacts every 24 ticks, max 8 | 6000 / 6600 / 7200 / 7800 / 8400 per impact | Focus 50 | 900 | 16, 40, 64, 88, 112 / 124 |
| Ranger | R4 | **Storm of Arrows (Rain)** | capstone | Rain of Arrows | 5 → 8 impacts, radius 80 → 100 u |  |  |  |
| Arbalist | R1 | **Heavy Bolt** | active | straight projectile 360 u, first contact | 28000 / 30500 / 33000 / 35500 / 38000; Armor Break −2,000 bps, 300 ticks | Focus 40 | 600 | 28 / 52 |
| Arbalist | R2 | **Reload Drills** | passive | self | +400 / 500 / 600 / 700 / 800 bps Cooldown Reduction | — | — | — |
| Arbalist | R3 | **Scatter Bolts** | active | 7 straight bolts in a 60° cone, 220 u, first contact each | 8000 / 8800 / 9600 / 10400 / 11200 per bolt | Focus 45 | 720 | 16 / 40 |
| Arbalist | R4 | **Explosive Bolt (Heavy Bolt)** | capstone | Heavy Bolt | impact circle 60 u, others take 50% (max 5) |  |  |  |

Example builds (55 SP):

| Build | SP allocation | Total | Slotted actives |
|---|---|---|---|
| Volley Hunter | Hunter 30, Ranger: Piercing Shot 9 + Eagle Eye 9 + Rain R4 6, 1 banked | 55 | Volley + Rain of Arrows |
| Siege Arbalist | Arbalist 30, Ranger: Piercing Shot 9 + Eagle Eye 9 + Rain R4 6, 1 banked | 55 | Heavy Bolt + Scatter Bolts |
| Sniper | Ranger 30, Arbalist: Heavy Bolt 9 + Reload Drills 9 + Scatter R4 6, 1 banked | 55 | Piercing Shot + Heavy Bolt |

### 5.4 Wizard

```text
WIZARD  core: Arcane Mind (+500 bps Magic ATK)
  Arcanist [Wand]                   Elementalist [Rod]                Scholar [Spellbook]
  R1 Arcane Barrage                 R1 Fireball                       R1 Glyph of Binding                 Lv31, 0 SP in branch
     |                                 |                                 |
  R2 Mana Flow                      R2 Attunement                     R2 Studious                         Lv40, 3 SP in branch
     |                                 |                                 |
  R3 Arcane Nova                    R3 Frost Nova                     R3 Tome Storm                       Lv50, 6 SP in branch
     |                                 |                                 |
  R4 Overcharge (Barrage)           R4 Meteor (Fireball)              R4 Grand Grimoire (Glyph)           Lv65, 10 SP in branch + Skill Book
```

| Branch | Row | Skill | Type | Delivery / shape | R1 → R5 values (bps) | Cost | cd ticks | Impacts / end |
|---|---|---|---|---|---|---|---|---|
| Arcanist | R1 | **Arcane Barrage** | active | 5 guided orbs, nearest distinct targets in turn | 6000 / 6600 / 7200 / 7800 / 8400 per orb | Mana 35 | 480 | 10, 16, 22, 28, 34 / 46 |
| Arcanist | R2 | **Mana Flow** | passive | self | +1000 / 1200 / 1400 / 1600 / 2000 bps Mana regen | — | — | — |
| Arcanist | R3 | **Arcane Nova** | active | circle 100 u on caster, max 10 | 24000 / 26000 / 28000 / 30000 / 32000 | Mana 55 | 780 | 24 / 44 |
| Arcanist | R4 | **Overcharge (Barrage)** | capstone | Arcane Barrage | 5 → 8 orbs (40, 46, 52), end 64 |  |  |  |
| Elementalist | R1 | **Fireball** | active | guided projectile 320 u, impact circle 60 u, max 6 | 18000 / 19800 / 21600 / 23400 / 25200; Burn 1,500 bps MATK per 30 ticks, 180 ticks | Mana 40 | 540 | 18 / 38 |
| Elementalist | R2 | **Attunement** | passive | self (N8) | +600 / 700 / 800 / 900 / 1000 bps damage vs Slowed or Burning targets | — | — | — |
| Elementalist | R3 | **Frost Nova** | active | ring 0–120 u on caster, max 10 | 14000 / 15400 / 16800 / 18200 / 19600; Slow 4,000 bps, 180 ticks | Mana 45 | 720 | 20 / 40 |
| Elementalist | R4 | **Meteor (Fireball)** | capstone | Fireball | radius 60 → 100 u, coefficient ×1.5, cooldown +120 |  |  |  |
| Scholar | R1 | **Glyph of Binding** | active | ground zone 70 u at target, 240 ticks, pulse 30 | Slow 3,000 bps + 2500 / 2750 / 3000 / 3250 / 3500 per pulse | Mana 40 | 660 | 16 / 34 |
| Scholar | R2 | **Studious** | passive | self | +400 / 500 / 600 / 700 / 800 bps Cast Speed | — | — | — |
| Scholar | R3 | **Tome Storm** | active | 8 guided pages every 6 ticks | 5000 / 5500 / 6000 / 6500 / 7000 per page | Mana 55 | 840 | 12 … 54 / 66 |
| Scholar | R4 | **Grand Grimoire (Glyph)** | capstone | Glyph of Binding | radius 70 → 100 u, first pulse Stun 18 |  |  |  |

Example builds (55 SP):

| Build | SP allocation | Total | Slotted actives |
|---|---|---|---|
| Pyromancer | Elementalist 30, Arcanist: Barrage 9 + Mana Flow 9 + Nova R4 6, 1 banked | 55 | Fireball + Frost Nova |
| Arcane Storm | Arcanist 30, Scholar: Glyph 9 + Studious 9 + Tome Storm R4 6, 1 banked | 55 | Arcane Barrage + Arcane Nova |
| Controller | Scholar 30, Elementalist: Fireball 9 + Attunement 9 + Frost Nova R4 6, 1 banked | 55 | Glyph + Frost Nova |

### 5.5 Brawler

```text
BRAWLER  core: Iron Body (+600 bps Max HP)
  Pugilist [Gloves]                 Iron Fist [Knuckle dusters]       Beast [Claws]
  R1 Rising Dragon                  R1 Iron Rush                      R1 Rend                             Lv31, 0 SP in branch
     |                                 |                                 |
  R2 Momentum                       R2 Second Wind                    R2 Predator                         Lv40, 3 SP in branch
     |                                 |                                 |
  R3 Hundred Fists                  R3 Meteor Fist                    R3 Feral Frenzy                     Lv50, 6 SP in branch
     |                                 |                                 |
  R4 Thousand Fists (Hundred)       R4 Iron Avalanche (Meteor)        R4 Apex Frenzy (Frenzy)             Lv65, 10 SP in branch + Skill Book
```

| Branch | Row | Skill | Type | Delivery / shape | R1 → R5 values (bps) | Cost | cd ticks | Impacts / end |
|---|---|---|---|---|---|---|---|---|
| Pugilist | R1 | **Rising Dragon** | active | melee contact 40 u, 2 impacts | 22000 / 24000 / 26000 / 28000 / 30000 total; Stun 18 | Chi 30 | 480 | 10, 20 / 34 |
| Pugilist | R2 | **Momentum** | passive | self | consecutive normal hits ≤ 60 ticks apart: +150 / 200 / 250 / 300 / 350 bps attack speed per stack, max 5 | — | — | — |
| Pugilist | R3 | **Hundred Fists** | active | melee contact 35 u, 12 impacts every 6 ticks | 2600 / 2860 / 3120 / 3380 / 3640 per impact | Chi 50 | 720 | 6 … 72 / 84 |
| Pugilist | R4 | **Thousand Fists (Hundred)** | capstone | Hundred Fists | 12 → 18 impacts, final impact Stun 30 |  |  |  |
| Iron Fist | R1 | **Iron Rush** | active | dash to target ≤ 100 u, then contact | 18000 / 19600 / 21200 / 22800 / 24400; Stun 18 | Chi 30 | 540 | dash 0–10, 14 / 32 |
| Iron Fist | R2 | **Second Wind** | passive | self (N10) | below 35% HP heal 1500 / 1800 / 2100 / 2400 / 2800 bps Max HP, once per 1,800 ticks | — | — | — |
| Iron Fist | R3 | **Meteor Fist** | active | circle 80 u at target ≤ 60 u, max 8 | 30000 / 32500 / 35000 / 37500 / 40000; Armor Break −2,000 bps, 240 ticks | Chi 50 | 840 | 22 / 46 |
| Iron Fist | R4 | **Iron Avalanche (Meteor)** | capstone | Meteor Fist | second impact at +20 ticks for 60% |  |  |  |
| Beast | R1 | **Rend** | active | cone 90°, 50 u, max 4, 3 impacts | 21000 / 23000 / 25000 / 27000 / 29000 total; Armor Break −1,500 bps, 240 ticks | Chi 30 | 480 | 8, 14, 20 / 32 |
| Beast | R2 | **Predator** | passive | self (N8) | +500 / 600 / 700 / 800 / 1000 bps damage vs targets ≤ 50% HP | — | — | — |
| Beast | R3 | **Feral Frenzy** | active | self | Haste +3000 / 3500 / 4000 / 4500 / 5000 bps attack speed, 300 ticks; normals +4 Chi | Chi 45 | 1,200 | 6 / 18 |
| Beast | R4 | **Apex Frenzy (Frenzy)** | capstone | Feral Frenzy | during Frenzy, normals hit 2 targets (cone 60°) |  |  |  |

Example builds (55 SP):

| Build | SP allocation | Total | Slotted actives |
|---|---|---|---|
| Combo Pugilist | Pugilist 30, Beast: Rend 9 + Predator 9 + Frenzy R4 6, 1 banked | 55 | Rising Dragon + Hundred Fists |
| Juggernaut | Iron Fist 30, Pugilist: Rising Dragon 9 + Momentum 9 + Hundred Fists R4 6, 1 banked | 55 | Iron Rush + Meteor Fist |
| Feral | Beast 30, Iron Fist: Iron Rush 9 + Second Wind 9 + Meteor R4 6, 1 banked | 55 | Rend + Feral Frenzy |

### 5.6 Assassin

```text
ASSASSIN  core: Shadow Instinct (+5% AGI (effective))
  Shadow [Dagger]                   Duelist [Curved sword]            Reaper [Dual blades]
  R1 Shadowstep                     R1 Crescent Flurry                R1 Fan of Knives                    Lv31, 0 SP in branch
     |                                 |                                 |
  R2 Backstab                       R2 Duelist's Pace                 R2 Reaper's Edge                    Lv40, 3 SP in branch
     |                                 |                                 |
  R3 Mark for Death                 R3 Blade Dance                    R3 Death Lotus                      Lv50, 6 SP in branch
     |                                 |                                 |
  R4 Death Mark (Mark)              R4 Endless Dance (Blade Dance)    R4 Lotus Bloom (Lotus)              Lv65, 10 SP in branch + Skill Book
```

| Branch | Row | Skill | Type | Delivery / shape | R1 → R5 values (bps) | Cost | cd ticks | Impacts / end |
|---|---|---|---|---|---|---|---|---|
| Shadow | R1 | **Shadowstep** | active | blink behind target ≤ 160 u (N4, N7) | next normal within 120 ticks +6000 / 7000 / 8000 / 9000 / 10000 bps | Energy 30 | 420 | 8 / 14 |
| Shadow | R2 | **Backstab** | passive | self (N7, N8) | +1000 / 1200 / 1400 / 1600 / 2000 bps damage from behind | — | — | — |
| Shadow | R3 | **Mark for Death** | active | instant, single target ≤ 200 u | Armor Break −2000 / 2400 / 2800 / 3200 / 3600 bps, 360 ticks | Energy 35 | 720 | 6 / 16 |
| Shadow | R4 | **Death Mark (Mark)** | capstone | Mark for Death | killing a marked target refunds 50% of Shadowstep and Mark cooldowns |  |  |  |
| Duelist | R1 | **Crescent Flurry** | active | cone 120°, 55 u, max 5, 2 impacts | 20000 / 21800 / 23600 / 25400 / 27200 total | Energy 35 | 480 | 12, 24 / 36 |
| Duelist | R2 | **Duelist's Pace** | passive | self | +300 / 400 / 500 / 600 / 700 bps attack speed and +5 Move Speed | — | — | — |
| Duelist | R3 | **Blade Dance** | active | dash through up to 3 nearest targets in turn | 16000 / 17500 / 19000 / 20500 / 22000 per target | Energy 50 | 780 | 10, 22, 34 / 46 |
| Duelist | R4 | **Endless Dance (Blade Dance)** | capstone | Blade Dance | 3 → 5 targets (46, 58), end 70 |  |  |  |
| Reaper | R1 | **Fan of Knives** | active | 8 straight knives radial, 200 u, first contact | 7000 / 7700 / 8400 / 9100 / 9800 per knife | Energy 35 | 480 | 10 / 26 |
| Reaper | R2 | **Reaper's Edge** | passive | self (N8) | +600 / 700 / 800 / 900 / 1000 bps damage vs targets ≤ 30% HP | — | — | — |
| Reaper | R3 | **Death Lotus** | active | circle 90 u on caster, 4 impacts every 10 ticks, max 8 | 8000 / 8800 / 9600 / 10400 / 11200 per impact; Slow 3,000 bps, 120 ticks | Energy 55 | 840 | 10, 20, 30, 40 / 52 |
| Reaper | R4 | **Lotus Bloom (Lotus)** | capstone | Death Lotus | 4 → 6 impacts, radius 90 → 110 u |  |  |  |

Example builds (55 SP):

| Build | SP allocation | Total | Slotted actives |
|---|---|---|---|
| Shadow Executioner | Shadow 30, Reaper: Fan 9 + Reaper's Edge 9 + Lotus R4 6, 1 banked | 55 | Shadowstep + Mark for Death |
| Blade Dancer | Duelist 30, Shadow: Shadowstep 9 + Backstab 9 + Mark R4 6, 1 banked | 55 | Crescent Flurry + Blade Dance |
| Lotus Reaper | Reaper 30, Duelist: Crescent Flurry 9 + Pace 9 + Blade Dance R4 6, 1 banked | 55 | Fan of Knives + Death Lotus |

## 6. Class baseline growth (EXT-30)

Lv.1 Base profile = existing `V101W1BattleContent.base_profile()`: **HP 220, PATK 100, MATK 80, PDEF 2, MDEF 1, move 120**, neutral speeds 10,000 bps. Growth is automatic (D12); allocated attributes and gear come on top. Half values apply on even levels only (integer stats). Rank I growth starts from the character's Lv.30 Base values; advancement does not rewrite past growth.

| Profile | HP/lv | PATK/lv | MATK/lv | PDEF/lv | MDEF/lv | Totals (growth only) |
|---|---|---|---|---|---|---|
| Base (Lv 2–30) | 8 | 1 | 1 | 0 | 0 | Lv.30 total: HP 452, PATK 129, MATK 109, PDEF 2, MDEF 1 |
| Warrior (Lv 31–80) | 14 | 3 | 0 | 1 | 0.5 | Lv.80 total: HP 1152, PATK 279, MATK 109, PDEF 52, MDEF 26 |
| Archer | 10 | 3 | 1 | 0.5 | 0.5 | Lv.80 total: HP 952, PATK 279, MATK 159, PDEF 27, MDEF 26 |
| Wizard | 9 | 1 | 4 | 0.5 | 1 | Lv.80 total: HP 902, PATK 179, MATK 309, PDEF 27, MDEF 51 |
| Brawler | 16 | 2 | 0 | 1 | 1 | Lv.80 total: HP 1252, PATK 229, MATK 109, PDEF 52, MDEF 51 |
| Assassin | 10 | 3 | 1 | 0.5 | 0.5 | Lv.80 total: HP 952, PATK 279, MATK 159, PDEF 27, MDEF 26 |

Attribute coefficients (parent EXT-06): STR +2 PATK; AGI +40 bps attack speed; VIT +12 HP, +1 PDEF; INT +2 MATK, +1 MDEF; family scaling attribute +1 ATK on its channel per point. Points: Base +5/level, Rank I +7/level (D16) → **495 earned by Lv.80** (`AttributeAllocation.MAX_EARNED`).

Worked example, Lv.80 Warrior, Sword T3 Silver (main 92–100 PATK), 300 STR / 195 VIT: PATK = 279 growth + 600 STR + 300 Sword scaling + 96 weapon ≈ **1,275**; HP = 1,152 + 2,340 VIT ≈ **3,492** before armor. Attributes dominate late stats — see risk K1.

## 7. Data shape, save fields and validation (EXT-31 … EXT-35)

Field names follow the W0 contract (`DATA_CONTRACT_LOCK` WeaponFamilyDef / SkillDef / ActionDef) and existing classes (`ActionDef`, `TypedStatContribution`, `V101ItemTemplate`). Proposals, not final serialization.

```text
WeaponFamilyDef (EXT-31)
  family_id, allowed_class_id, trial, attack_action_id,
  weapon_active_skill_id, weapon_passive_skill_id,
  scaling_attribute_id (str|agi|int), damage_channel, speed_channel,
  tier_active_bonus_bps = 1000, signature_every_n, mastery_curve_id,
  movement_profile_id, visual_family_key

MasteryStageDef (EXT-32)
  family_id, mastery_level (5|8|15|25|40|60),
  kind (stat|normal_splash|active_variant|passive_multiplier|signature_normal),
  action_variant_id?, contributions[]?, multiplier_bps?, every_n?, notes

SkillDef (EXT-33)
  skill_id, owner_kind (weapon|class), owner_id (family_id|class_id),
  kind (active|passive|capstone|core), branch_id?, row (1..4)?,
  synergy_family_id?, capstone_target_skill_id?, max_rank (1|5),
  ranks[ {action_id?, coefficient_bps?, contributions[]?, statuses[]?,
          resource_id?, resource_cost?, cooldown_ticks?} ]

SkillTreeNodeDef (EXT-34)
  node_id, class_id, branch_id, row, skill_id,
  min_character_level (31|40|50|65), min_branch_sp (0|3|6|10),
  book_item_template_id?, learn_cost_sp = 1, rank_costs_sp = [1,2,2,3]

StatusDef (EXT-35)
  status_id (slow|burn|stun|armor_break|haste), magnitude_bps,
  duration_ticks, pulse_ticks?, stacking = refresh_keep_max,
  boss_rule (stun: immune, slow: half)

Character save additions (profile schema bump, default-on-missing)
  skills: { learned: {skill_id: rank}, known_capstones: [skill_id],
            class_slots: [skill_id|"", skill_id|""], respec_count }
  (mastery banks, attributes, rank already exist; resource and N9 counters are runtime only)
```

**Validation rules:** every skill ID in a tree node exists and belongs to the class; rows 1/3 are actives, row 2 passive, row 4 capstone that names an active of the same branch; costs ≥ 0 and rank arrays exactly `max_rank` long; class actives have `resource_id` = class resource and cooldown > 0; weapon actives have no resource (existing `V101W2TrialWeaponDefinitions` check); statuses only from the five IDs with Stun ≤ 30 ticks; every action passes `ActionDef.validate()`; slot assignment rejects unlearned, passive or other-class skills and duplicates; learn/rank/respec/book consumption are single atomic profile transactions (no SP or book duplication on failure or retry); Base characters have zero class slots (`LOCK_V1.json` `class_active_slots`).

### 7.1 Test oracles (minimum)

- Tier bonus: Sword active T1/T2/T3 = 18,000 / 19,800 / 21,600 bps; supplemental STR term unchanged.
- Validator: T2 item rejected for Base and for Lv.29; T3 rejected below Lv.55; lower-tier item accepted for Rank I.
- Roll ranges: each (slot, tier, quality) rolls inside §1.1; Bronze 0 / Silver 1 / Gold 2 affixes; no duplicate affix; legacy W2 items byte-identical after reopen.
- Mastery stages: effective stage taken from snapshot at accepted start; swap mid-action keeps the old variant; Base cannot reach S4/S5; frozen non-career family keeps its level but does not gain XP.
- Signature counter: every Nth normal of the same family empowered; counter resets on swap; not saved; deterministic across 1×–4× and render cadence.
- Splash extension: 10 new families splash with the W2 rule; multi-target normals never splash onto a target already hit.
- Skill tree: row gates (level, branch SP), learn/rank costs 1+1+2+2+3, capstone needs and consumes one book exactly once, respec refunds all SP and keeps capstones known, failure injection never duplicates SP/books.
- Resources: cost paid only on accepted start; regen per tick exact; generation events per class; Focus halves when hit; Energy only from behind (N7).
- Statuses: refresh keep-max, Stun ≤ 30, boss Stun immunity and half Slow, Burn pulses exact ticks, Armor Break changes the DEF used by the single damage function.
- Synergy: +1,500 bps only while the branch family is equipped at action start.
- Every N-primitive: focused unit tests + one R02 data-only variant proof before content uses it.
- Normal-launch smoke per profession: reach Lv.50 with all three families, two slotted actives auto-cast through tactics (parent §4.7).

## 8. Open risks

- K1: **Attributes overwhelm gear and growth late.** 495 points × (2 + 1 family) ATK dwarf a T3 weapon (~100). Either accept (attributes are the build lever) or later make tier main stats ×6/×10 instead of ×2.2/×4.0. Decide with the P3 balance simulation, not now.
- K2: **Thirteen new primitives (N1–N13)** is a large shared-code change. Build them one per slice with R06 growth review; drop N4/N6 first if schedule slips.
- K3: **Mastery ≈ character level** means stages feel like level unlocks. That is intended (simple, readable), but bounties/milestones should celebrate them explicitly.
- K4: **Bow/Rod passives are weak** relative to others; tune after measurement.
- K5: **Splash extension to non-trial families** (EXT-20) widens a W2 rule that the current code limits to `TRIAL_FAMILIES`; it needs its own oracle update.
- K6: **Haste and self-buff stacking** (War Cry, Rampage, Frenzy, Sigil) must respect the 20,000 bps speed cap; tests must cover the clamp.
- K7: **Gold quality on T3 Rift drops** depends on the parent plan's owner-confirm item; until confirmed, T3 Gold is boss-only like W2.

## 9. EXT register for this file

- **EXT-19** — Weapon/gear tiers T1/T2/T3 at Lv.1/30/55, roll ranges ×1.0/×2.2/×4.0, weapon-active tier bonus +10% per tier
- **EXT-20** — Mastery stages 15/25/40/60 for all 15 families; splash extended to new families
- **EXT-21** — Class tree shape: core + 3 family branches × 4 rows
- **EXT-22** — Affix pool and ranges
- **EXT-23** — Kits of the ten new families
- **EXT-24** — SP costs 1 + 1/2/2/3; capstone 3 SP + book
- **EXT-25** — SP supply 55 by Lv.80
- **EXT-26** — Branch synergy +1,500 bps
- **EXT-27** — Respec 50 × level gold, menu only
- **EXT-28** — Skill Book drop and fragment rules
- **EXT-29** — Class-active resource costs
- **EXT-30** — Class baseline growth
- **EXT-31 … EXT-35** — Data shapes: WeaponFamilyDef, MasteryStageDef, SkillDef, SkillTreeNodeDef, StatusDef
- **EXT-36 … EXT-39** — Reserved for owner revisions of this file

No V101-D decision or W2 lock is changed. Trial-family values in §3 are copied from the current code and W2 locks and must stay identical.
