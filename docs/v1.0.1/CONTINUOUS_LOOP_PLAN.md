# V1.0.1 — Continuous Loop Plan (W2 close-out → Rank I Lv.80)

**Next deliveries** · [W12–W18 plan and main audit](W12_W18_PLAN.md). The earlier milestones below retain their original scope and dates.

Status: **planning document**, written 2026-12-19 under the owner's delegation of the same day ("extend the existing plan, decide the details, do not ask again"). Base: `develop/v1.0.1` at `e3b6a22563342d90e61cc6dd326be8fd396ffb24`. Visual version: [continuous-loop-plan.html](continuous-loop-plan.html).

Temporary branch `plan/v101-continuous-loop`: owner = repository owner; base `e3b6a22563342d90e61cc6dd326be8fd396ffb24`; retire after this document is merged into `develop/v1.0.1` or rejected, per the [recovery rules](../maintenance/RECOVERY_GUIDE.md).

This plan **extends** [MASTER_SPEC](MASTER_SPEC.md), [DECISIONS V101-D01–D39](DECISIONS.md), [IMPLEMENTATION_PLAN W0–W5](IMPLEMENTATION_PLAN.md), [EQUIPMENT_PLAN](EQUIPMENT_PLAN.md) and the [final W2 plan](../visual/reviews/w1-live-swap-windows/FINAL_W2_PLAN.md). It does not change any locked ID, unit, mount, clock or ownership rule, or any V101-D decision. Four items extend later W2 locks and are marked **Owner confirm** in §8: EXT-05 (Foundation Boss), EXT-12 (salvage refund on enhanced items), EXT-17 (Gold quality outside bosses) and EXT-54 (drop gate outside Area 01). Where those documents leave a value open, this plan records a delegated default as **EXT-xx**. EXT values are tuning starting points, not measured results; each one is checked by the gate named next to it. The plan does not authorize a main merge, tag, public release, paid prerequisite or art promotion. Every coding slice still follows [REVIEW_HANDOFF](../REVIEW_HANDOFF.md), the [reuse lock R01–R08](REUSE_ARCHITECTURE_LOCK.md) and the role skills.

## Detailed specifications

| Document | Covers |
|---|---|
| [SKILLS_AND_WEAPONS.md](continuous-loop/SKILLS_AND_WEAPONS.md) | 15 family kits, weapon tiers, mastery evolution for every family, five full class skill trees, resources, class growth, data shape |
| [WORLD_AND_LOOT.md](continuous-loop/WORLD_AND_LOOT.md) | 8 areas, wave composition, enemy rows, archetypes, bosses and phases, elites, loot and currency tables, economy per hour |
| [LOOP_SYSTEMS.md](continuous-loop/LOOP_SYSTEMS.md) | Loop Director, auto-skill and tactics, next-goal HUD, bounties, milestones, codex, enhancement, merchant, offline rewards, Void Rift, performance, first 30 minutes |
| [EXECUTION.md](continuous-loop/EXECUTION.md) | Work packages per phase, owned paths, test suites, dependency graphs, save schema roadmap, evidence plan, first P0 sprint |

This page is the summary; where a detailed spec gives a more precise value, the detailed spec wins.

## 1. Problem: the loop stops being a loop

The W2 build works, but its long-run shape is flat. Figures come from [W2 organic XP pacing](W2_ORGANIC_XP_PACING.md):

- Lv.1→30 needs **12,470 character XP**. A full Area 01 campaign (Waves 1–30 + Warden) pays at most **583 XP (4.68%)**.
- After the Warden the player repeats the same Wave-20 Farm cycle (**26.5 XP**) about **449 times**. Same arena, same enemies, same drops.
- The weapon active is manual. Rank I is a menu preview. Gold and cogwheels have one sink (none — salvage only produces them).
- Frame spikes of 40–85 ms on kills and wave saves break the feeling of flow.

Goal of this plan: **the game can run for hours with no dead end**, and every 2–10 minutes the player sees a new reason to keep going (a level, a drop, a bounty, a boss, an unlock), while all of it still flows through the one Battle Core, one reward authority and one save.

## 2. Design principles of the continuous loop

1. **Never dead-end.** Every state has an automatic next state (Loop Director, §4.1). Idle play continues without input; the player is only needed for choices.
2. **Three nested loops.** *Micro* (5–30 s): kill, drop chip, skill fires. *Session* (5–20 min): wave block, bounty, boss attempt, gear upgrade. *Long* (hours): area unlocks, Lv.30 advancement, profession skills, Lv.80, Void Rift.
3. **Always one visible next goal.** HUD shows the nearest of: next level, next mastery milestone, bounty progress, next area gate.
4. **Choices over chores.** Attributes, gear, tactics and skill slots are decisions; repetition is handled by idle automation.
5. **Every currency has a sink.** Gold and cogwheels feed enhancement, merchant and bounty rerolls (§4.8–4.9).
6. **Shared primitives only.** New enemies, elites, skills and areas are data on shared action/targeting/delivery/effect primitives (R01–R08). No per-class or per-area engine.

## 3. Phases at a glance

| Phase | Name | Maps to | Main outcome | Exit gate (summary) |
|---|---|---|---|---|
| P0 | W2 close-out | W2 | W2 DoD 11/11 except owner device | Cold reopen, real Lv.30 run, independent review GO, spikes < 16.7 ms p99 |
| P1 | Base loop continuity | W2.5 (new) | Areas 01–03, Loop Director, auto-skill, elites, bounties, milestones | Fresh 1× Start→Lv.30 measured in 2–3 h with no dead end |
| P2 | Rank I core | W3a | 5 professions, resources, class skills, tactics, 10 new families, Areas 04–05 | Each profession playable Lv.30→50 in normal launch |
| P3 | Rank I content to Lv.80 | W3b | Areas 06–08, smart/target loot, enhancement, merchant, codex | Lv.30→80 simulated 17–25 h; measured sample per band |
| P4 | Endgame and retention | W3c | Infinite Farm, Void Rift ladder, offline rewards, Rank II hooks | Lv.80 player has repeatable goals for 10+ h |
| P5 | Presentation and qualification | W4–W5 | Promoted art/UI, exports, device QA | W5 gates of IMPLEMENTATION_PLAN, owner GO/HOLD |

P1 is new: it inserts the engagement layer **before** W3 content, so W3 is built on a loop that already flows.

## 4. Feature details and mechanics

### 4.1 Loop Director (P1)
**What:** one application-level state machine that decides what runs after each run outcome. It is a controller over existing Conquest/Farm/retry commands, not a new simulation.

**Mechanics (EXT-01):**
- States: `CONQUEST(area, wave)` → `BOSS(area)` → `FARM(area)` → `NEXT_AREA_PROMPT`.
- On wave clear: continue to next wave (existing behavior).
- On death in Conquest: auto-retry the same wave up to **2** times; after the 3rd death fall back to **Farm of the highest cleared area** and show a "Get stronger" hint (gear / attributes / mastery suggestion). The player can turn auto-retry off.
- On boss clear: unlock next area, show a one-tap **Go to Area N+1** banner for 10 s, otherwise stay in Farm. Setting "Auto-advance" (default **ON**) moves on automatically.
- Farm cycles continue indefinitely; every 10 cycles the Director checks the bounty board and auto-claims completed bounties.
- All transitions use the existing checkpoint boundary; no mid-fight rewind; deterministic given seed and settings.

**Tests:** state table coverage, death/retry/fallback, auto-advance on/off, save + reopen resumes the same Director state.

### 4.2 Smart auto-skill (P0 → P2)
**What:** D25 "Smart Auto Battle default". The weapon active fires automatically when a rule says it is useful; manual Q/click still works.

**Mechanics (EXT-02):** toggle **Auto skill** (default ON for new profiles). Default rule per family: cast when off cooldown **and** a valid target is inside the active's range; Slingshot/Dagger wait for a target with HP above one normal hit; Wand casts on the boss first. Implemented as intents from the idle controller through `IntentSource` (no direct effect calls). In P2 the same rule engine drives class actives (§4.6).

**Progress (2026-12-19):** owner decided the weapon active casts **always** when its cooldown ends, with no toggle. The baseline is on `feat/w2-active-autocast`. It decides inside `SimulationHost` at the tick boundary and uses the same submit path as Q/click. The opt-in covers W2 playtest only, and nothing is persisted. P0-WP02 still owns the smart per-family rules above. The toggle and its persistence are on hold until the owner asks for them, so P0-WP07 (schema v3) is not required for auto-skill. See [EXECUTION.md §13](continuous-loop/EXECUTION.md#13-progress-delta--2026-12-19).

### 4.3 Area chain (P1 Areas 01–03, P2 04–05, P3 06–08)
**What:** D34 sequential areas with level/boss gates, return to prior maps, Infinite Farming after the boss. EXT-03 fixes the count at **8 areas** for Lv.1–80.

| Area | Name (working) | Rank | Level band | Waves + boss | Enemy XP mult (EXT-04) | New archetype (data on shared primitives) |
|---|---|---|---|---|---|---|
| 01 | Ashen Outskirts | Base | 1–10 | 30 + Hollow Warden (existing) | ×1.0 | Grunt, Swarmer, Brute (existing) |
| 02 | Hollow Marsh | Base | 10–20 | 20 + Mire Matron | ×1.2 | Spitter (ranged projectile) |
| 03 | Bone Quarry | Base | 20–30 | 20 + **Foundation Boss** (Quarry Colossus) | ×1.8 | Shieldbearer (front DEF arc) |
| 04 | Cinder Steppe | Rank I | 30–40 | 20 + Ember Khan | ×3.0 | Splitter (spawns 2 Swarmers on death) |
| 05 | Drowned Abbey | Rank I | 40–50 | 20 + Abbess of Tides | ×3.6 | Totem (heals allies, stationary) |
| 06 | Rust Labyrinth | Rank I | 50–60 | 20 + Gearwright | ×4.2 | Charger (dash windup, telegraphed) |
| 07 | Pale Canopy | Rank I | 60–70 | 20 + Weeping Stag | ×4.8 | Caster (slow magic orb, Magic channel) |
| 08 | Void Threshold | Rank I | 70–80 | 20 + Herald of the Void | ×5.4 | Phaser (short blink, ignores body block) |

Rules:
- Unlock Area N+1 = Area N boss clear **and** character level ≥ band start. Prior areas stay selectable for target farming.
- **Foundation Boss moves to Area 03** (EXT-05, **owner confirmed 2026-12-23**): this changed an implemented, tested W2 rule (the Warden was the Foundation Boss, asserted by `tests/integration/V101_W2_BASE/test_w2_reward_rank1_f5.gd`). W2 DoD gate 7 is closed against the Warden in P0 unchanged. In P1, a separate slice makes Lv.30 + Quarry Colossus the gate, updates that oracle with an explicit EXT-05 reference, and keeps any durable Warden Foundation credit already saved (no regression of a legitimate gate). The Warden stays the Area 01 boss. Reason: a Lv.30 character outlevels the Warden by about 20 levels, so the gate would no longer test anything.
- Wave scaling per area reuses the existing +4% HP / +3% ATK per wave formula on an area base row. Enemy rows are content tables; archetype behaviors are compositions of existing move/target/deliver primitives. The combat domain today has melee contact, straight and guided projectiles, threshold summons and enrage, but no facing, area impact, ground zone, range-holding movement, dash/blink, knockback or on-death spawn. The full set is **13 new shared primitives (N1–N13)**, canonical in [SKILLS_AND_WEAPONS.md](continuous-loop/SKILLS_AND_WEAPONS.md): **5 in P1** (N1 area impact shapes with telegraph, N6 ground zone, N7 `actor_facing`, N11 `frontal_damage_reduction`, N12 `hold_range`) and **8 in P2** (statuses, class resource, displacement incl. knockback, pierce/chain, conditional modifier, action counter, heal incl. `heal_allies_in_radius`, on-death spawn). Each gets a design note, deterministic tests and an R02 data-only variant proof; this is the largest shared-code cost in the plan.

### 4.4 XP pacing model (EXT-04, verifies D39)
Cost to leave level L stays **15 + 8L + L²**. Band totals: Lv.1–10 **780**, 10–20 **3,495**, 20–30 **8,195**, 30–40 **14,895**, 40–50 **23,595**, 50–60 **34,295**, 60–70 **46,995**, 70–80 **61,695** (total 1→80: **193,945 XP**).

Model assumption (to be measured, gate P1/P3): realistic farm throughput **0.6 kills/s at 1×**, average base XP **1.1 per kill** → **0.66 XP/s × area multiplier**. The model holds kill rate constant on purpose: area enemy HP rises, but so does player power (levels, gear, enhancement, and at Lv.30 the Rank I jump of two class actives and new families). That is also why Area 04 is planned at ×3.0 rather than higher: the Rank I power jump is expected to raise kills/s instead. Areas 02 and 03 were retuned from ×1.8 / ×3.0 to ×1.2 / ×1.8 after the P1-WP13 measurement ([WORLD_AND_LOOT.md](continuous-loop/WORLD_AND_LOOT.md) §7); Areas 04–08 are unbuilt and keep their planned values until measured. This is the weakest assumption in the plan, so P1 and P3 measure kills/s **per band**, not one average.

| Band | Area mult | Model farm time at 1× | Cumulative |
|---|---|---|---|
| 1–10 | ×1.0 | 0.33 h | 0.33 h |
| 10–20 | ×1.2 | 1.23 h | 1.56 h |
| 20–30 | ×1.8 | 1.92 h | 3.48 h (model; the P1-WP13 bot measured 2.3–2.5 h) |
| 30–40 | ×3.0 | 2.09 h | 5.6 h |
| 40–50 | ×3.6 | 2.76 h | 8.3 h |
| 50–60 | ×4.2 | 3.44 h | 11.8 h |
| 60–70 | ×4.8 | 4.12 h | 15.9 h |
| 70–80 | ×5.4 | 4.81 h | 20.7 h (+ bosses ≈ **23 h**, D39 target 20–30 h) |

Cross-check from the authored wave tables in [WORLD_AND_LOOT.md](continuous-loop/WORLD_AND_LOOT.md) §7: every band is within ±10% of this model. For Lv.30 the P1-WP13 bot measured 135.7–152.3 min across the five families (simulated 1× time plus 20 s per menu visit; WORLD_AND_LOOT §7.1). That is not a human-playthrough pass of D39. The Lv.80 figure is model only, so Rank I multipliers may need a change after measurement.

Mastery keeps the locked 100% credit of character XP earned in battle, so mastery follows this curve automatically. The multiplier is a single content field per area applied by the existing reward authority before x100 storage; it is never applied to reserve release. If measurement shows throughput differs, retune multipliers only (one table), never the level curve.

### 4.5 Attribute coefficients (P0, EXT-06)
Closes the open "coefficients" item so allocated points actually matter. Integer, applied by the single StatCalculator:

| Attribute | Per point |
|---|---|
| STR | +2 Physical ATK |
| AGI | +40 bps Attack Speed (D28: AGI does not touch Cast Speed, CDR or Projectile Speed) |
| VIT | +12 HP, +1 Physical DEF |
| INT | +2 Magic ATK, +1 Magic DEF |

Family scaling (D14): the family's scaling attribute adds a further **+1 ATK on its channel per point** — Sword/Gloves STR, Dagger/Slingshot AGI (Physical), Wand INT (Magic). Class baseline growth per level (Base): +8 HP, +1 PATK, +1 MATK. Rank I classes override baseline growth in their profile (§4.6). Clamp Attack Speed at +100% total.

### 4.6 Rank I professions (P2)
D02/D04/D20–D24/D31. One profile per class: growth, resource, skill tree, two extra families.

**Resources (EXT-07)** — baseline time regen + class combat generation (D24), cap 100:

| Class | Resource | Regen | Combat generation | Feel |
|---|---|---|---|---|
| Warrior | Rage | 2/s | +6 per hit dealt, +4 per hit taken | Brawl to fuel big swings |
| Archer | Focus | 6/s | +2 per projectile hit; decays 50% if hit | Keep distance, stay clean |
| Wizard | Mana | 8/s | +10 on kill | Steady caster, bursts after kills |
| Brawler | Chi | 2/s | +8 per melee hit within 1 s combo window | Keep the combo alive |
| Assassin | Energy | 10/s | +15 per hit landed from behind (`actor_facing`) | Fast spend, fast refill |

**Skill system (EXT-08, EXT-21):** each class has a **core passive** (free at Rank I) and **three branches**, one per class family. Branch rows: Row 1 active (Lv.31, 0 SP spent in branch) → Row 2 passive (Lv.40, 3 SP) → Row 3 active (Lv.50, 6 SP) → Row 4 **capstone** that upgrades a branch active (Lv.65, 10 SP, needs a **Skill Book**, D20). That is 6 actives + 3 branch passives + 1 core passive + 3 capstones per class. **2 class-active slots** (D22) plus the weapon-active slot. Costs: learn 1 SP, ranks 2/3/4/5 cost 1/2/2/3 (9 SP to max one skill); capstone 3 SP + book; maxing the whole tree takes 99 SP. Supply: **+1 SP per level from Lv.31** (50) **+1 per first clear of each Rank I area boss** (+5) = **55 SP**, so a build is about one full branch plus part of a second. Branch skills get **+15%** while wielding that branch's family but work with any class family. Respec: menu only, **50 gold × character level**. Statuses limited to those used: Slow, Burn, Stun ≤0.5 s, Armor Break, Haste; bosses are immune to Stun and take Slow at half strength.

| Class | Branch 1 (family) | Branch 2 (family) | Branch 3 (family) |
|---|---|---|---|
| Warrior | Vanguard (Sword) | Berserker (Saber) | Earthbreaker (Hammer) |
| Archer | Hunter (Slingshot) | Ranger (Bow) | Arbalist (Crossbow) |
| Wizard | Arcanist (Wand) | Elementalist (Rod) | Scholar (Spellbook) |
| Brawler | Pugilist (Gloves) | Iron Fist (Knuckles) | Beast (Claws) |
| Assassin | Shadow (Dagger) | Duelist (Curved sword) | Reaper (Dual blades) |

Every node with rank values, costs, cooldowns and example builds: [SKILLS_AND_WEAPONS.md](continuous-loop/SKILLS_AND_WEAPONS.md).

**Weapon tiers (EXT-19) — does a Tier 2 weapon give a new skill? No.** D17 says tier changes skill *effectiveness*; D19 says new behavior comes from *mastery evolution*, with no separate mastery tree. Tiers: **T1** Lv.1 (Base), **T2** Lv.30 + Rank I, **T3** Lv.55 + Rank I. A higher tier raises rolled main-stat ranges and adds **+10% to the weapon active coefficient per tier above T1**. New behavior comes from two places:
- **Mastery evolution (EXT-20), per family:** Lv.5 and Lv.8 (already in code, `V101WeaponMasteryRules`; Lv.8 normal splash locked) → Lv.15 active evolves → Lv.25 passive doubled → Lv.40 active second form → Lv.60 signature normal (every Nth normal empowered). Mastery is capped by character level, so trial families in Base reach Lv.8/15/25; after Rank I only career families advance (W2 lock).
- **Class tree (above):** new actives, passives and capstones.

**Ten new families** (D01 roster, normal / active / passive sketch):

| Family | Class | Normal | Active | Passive |
|---|---|---|---|---|
| Saber | Warrior | 70° cleave, 45 units, max 3 targets | Crescent slash 120° | +5% PATK vs. full-HP |
| Hammer | Warrior | Slow overhead 40 units, single | Ground slam AoE 70, stun 0.3 s | +8% Physical DEF |
| Bow | Archer | Arrow 360 units, first contact | Charged pierce arrow | +5% Projectile Speed |
| Crossbow | Archer | Bolt 320, high damage, slow | 3-bolt burst same target | +10% damage vs. Brute-class |
| Rod | Wizard | Guided orb, splash 30 | Chain lightning, 3 jumps | +5% Cast Speed |
| Spellbook | Wizard | Two small orbs alternate targets | Summon arcane sigil 4 s | +10% resource regen |
| Knuckles | Brawler | Fast 2-hit jab, 28 units | Shockwave punch line 90 | +5% Attack Speed |
| Claws | Brawler | 3-rake combo, 32 units, single target | Pounce dash 120 | Lifesteal 2% of damage |
| Curved sword | Assassin | Sweeping slash 40, 2 targets | Spinning dash through | +5% AGI |
| Dual blades | Assassin | Alternating stabs, very fast | Flurry 6 hits same target | +5% damage from behind |

**Advancement (D15/D32):** commit Rank I refunds points, releases EXP reserve within the Rank I cap; reserve release grants no loot/mastery/points. The current "menu preview" becomes playable in P2.

### 4.7 Tactics (P2, D25/D26)
**What:** configurable smart auto battle. **Presets:** Aggressive / Balanced / Defensive (movement distance, kite threshold). **Rules (EXT-09):** up to **6** ordered rules, each `IF condition THEN action`; first match wins, fallback = default AI.
- Conditions: self HP < x%, resource ≥ x, enemies within r ≥ n, target is elite/boss, target HP < x%.
- Actions: cast slot 1/2/weapon active, retarget to (nearest / lowest HP / elite / boss), hold skill.
Query-only evaluation each decision tick, outputs intents; validated by simulation (D29). Saved per character.

### 4.8 Loot, economy and sinks (P1–P3)
- **Smart Loot (D35, P3, EXT-10):** 70% of equipment drops roll from the current profession's eligible pool, 30% any. Base characters weight the equipped family.
- **Target farming (D35):** each area lists its boss-only and area-only items in the area card ("Drops here").
- **Elites (P1, EXT-11):** each ordinary enemy has a **1%** chance on spawn to become an Elite (about 22% per 25-enemy wave, roughly one elite every 3 min at 1×, matching §6): ×3 HP, ×1.3 ATK, one affix (Hasted, Armored, Vampiric, Volatile — death burst). Elite: ×3 XP, equipment gate 100%, Silver weight doubled, gold ×3. Affixes reuse status/effect primitives.
- **Enhancement (P3, EXT-12):** on an item instance, `+1…+cap` (Bronze +5, Silver +8, Gold +10). Each level +4% of rolled main stats (rounded once, floor). Cost level n: **gold 20·n²·Fg, cogwheels 12·n·Fc** with tier factors T1 1/1, T2 2.5/3, T3 3/7 (WORLD_AND_LOOT EXT-59; the flat 2·n cogs left cogwheels unspent). Deterministic, never fails, never destroys. Salvaging an enhanced item pays the locked 1/2/3 gold + cog table **plus** 50% of the cogwheels spent on it (Owner confirm: additive to the W2 salvage lock). Stored as `enhance_level` on the instance (schema bump with default 0; old instances untouched).
- **Void Merchant (P3, EXT-13):** 4 offers refreshed every 10 Farm cycles or for 50 gold: one Bronze/Silver item of the current band, one Skill Book fragment (5 fragments = 1 book), one bounty reroll token, and one **Wave skip service**: bought and applied immediately to the next Conquest run (start at wave 10 of a cleared area). It is a service, not an item, so it needs no Pack slot or new item category. Gold only.
- Pack 30 / Stash 24 stay as locked. Auto-salvage filter (EXT-14): optional "auto-salvage Bronze below equipped Gear Score" — off by default, never touches equipped or locked items.

### 4.9 Bounty Board (P1)
**What:** short-term goals that give each session a direction.

**Mechanics (EXT-15):** **3 active bounties** drawn from authored templates for unlocked areas: kill N of archetype in area X, clear wave W without dying, defeat boss B, salvage N items, reach mastery M. A completed bounty is replaced immediately (no real-time lockout, no daily pressure). Rewards: gold + cogwheels sized to ~5–10 min of farming; every **5th** completion gives a **Milestone Chest** (one guaranteed Silver from the current band, P3: 1 book fragment). Chests wait in a claim queue (max 5) on the bounty board and are opened by the player; if the Pack is full the chest stays queued and is never lost, unlike ordinary floor drops. Reroll one bounty: 25 gold. Progress counts only from authoritative kill receipts and committed transactions; one claim per bounty instance id.

### 4.10 Milestones and Codex (P1 base, P3 full)
- **Milestones (EXT-16):** one-time rewards for first clears, first kill of each archetype, mastery 5/10/20, Lv.10/20/30… Rank I milestones pay **Skill Points** (D21 special one-time rewards). Each has a stable id and is granted once per character.
- **Codex:** enemy pages unlock on first kill (stats, drops seen), item set completion per area. Cosmetic title per completed area page. No stat power from the codex (keeps balance in one place).

### 4.11 Endgame (P4)
- **Infinite Farming (D34):** already per area; at Lv.80 the reserve keeps banking (D32).
- **Void Rift (EXT-17):** endless floors on top of Area 08 rows, each floor +6% HP / +4% ATK and one stacking elite affix every 5 floors; rewards cogwheels, Gold-quality items from floor 10 (Owner confirm: extends the W2 "Gold is boss-only" lock to Rift floors), Class Fragments from floor 20 (D30 hook, not consumed until Rank II). Personal best floor stored per character; no network leaderboard.
- **Offline rewards (EXT-18):** on reopen, grant **50%** of the character's best measured Farm rate (gold, cogwheels, XP into the normal reward path) for elapsed time capped at **8 h**; no items. Offline XP grants **no Mastery** (D32: mastery comes only from original battle XP with an accepted weapon action) and no attribute or skill points beyond normal level-ups; at a rank cap it goes into the bounded EXP Reserve. Elapsed uses saved UTC + monotonic sanity check; negative or > cap clock jumps grant the cap or zero. Clearly shown in a "While you were away" panel.
- **Rank II hooks:** Gear Score display, Class Fragments item category. Rank II gameplay stays out of scope (D33).

### 4.12 Flow and performance (P0)
- Remove 40–85 ms spikes: batch per-kill reward work into one commit per simulation step; move wave-boundary save serialization off the frame (prepare snapshot on the boundary, write in a worker, commit atomically). Gate: p99 frame ≤ 16.7 ms at 4× in Area 01 Wave 29 on the RTX A1000 capture setup; Milo's iGPU run remains the device gate.
- Persistent gold/cog HUD counter; FPS readout not hidden by the Pack.
- Finish Vietnamese/English string consistency for Rank I panel.

## 5. Phase plans

### P0 — W2 close-out
Scope: §4.2 Auto skill (weapon active only), §4.5 coefficients, §4.12, open W2 DoD gates 6, 7, 9, 10, 11.
Work lanes: (a) Combat dev: auto-skill intents + tests. (b) Stats dev: coefficients + family scaling fixtures. (c) Perf dev: reward batching + async save with fault-injection tests. (d) Tester: cold reopen on a Windows export, organic Lv.30 timing attempt. (e) Reviewer: stage-gate review.
Exit: canonical suite green on one SHA; cold reopen PASS; independent review GO; p99 gate met; device gate reported or NOT_RUN.

### P1 — Base loop continuity (W2.5)
Scope: §4.1 Loop Director, §4.3 Areas 02–03 + Foundation Boss move, §4.4 Base multipliers, §4.8 Elites, §4.9 Bounty Board, §4.10 Milestones (base).
Order: Area content tables → 5 new primitives (N1 area impact, N6 ground zone, N7 facing, N11 frontal reduction, N12 hold range) → Director → Elites → Bounties → Milestones → pacing measurement.
Exit: fresh 1× normal-launch playthrough Start→Lv.30 in **2–3 h** with zero dead ends (Director log shows no idle-without-action state), every area boss cleared organically, deterministic traces unchanged for Area 01.

### P2 — Rank I core (W3a)
Scope: §4.6 five professions (growth, resource, 6+4 skills, 2 families each), §4.7 Tactics, auto-skill for class actives, Skill Points/Books, Areas 04–05.
Order: resource primitive + action costs → skill tree data + learn/slot transactions → one profession vertical slice (Warrior) reviewed → remaining four in parallel per profession (one writer each) → tactics → areas.
Exit: each profession reaches Lv.50 in a normal launch with its 3 families; tactics rules verified; save/reopen of loadouts.

### P3 — Rank I content to Lv.80 (W3b)
Scope: Areas 06–08, Smart/target loot, Enhancement, Void Merchant, full Codex, auto-salvage filter.
Exit: balance simulation Lv.30→80 within 17–25 h; one measured 1 h sample per band within ±25% of model; economy check (gold/cog sources vs. sinks per hour within 0.8–1.2).

### P4 — Endgame and retention (W3c)
Scope: Void Rift, offline rewards, Rank II hooks (Gear Score, Class Fragments).
Exit: clock-tamper tests for offline rewards; Rift floors 1–50 deterministic; Lv.80 character has bounties + Rift + enhancement goals.

### P5 — Presentation promotion and qualification (W4–W5)
Scope and gates exactly as IMPLEMENTATION_PLAN W4/W5: real Godot captures, eight-slot UI, skill setup, area select, character creation; exact Win64 exports; physical iGPU and RTX A1000 QA; public release still HOLD.

## 6. Engagement cadence target (what the player feels)

| Time scale | Reward the player should see |
|---|---|
| Every 5–30 s | Kill chips, currency, damage numbers, auto-skill casts |
| Every 1–3 min | A level-up (early) or mastery progress, an item drop |
| Every ~3 min | An elite (1% per enemy) |
| Every 5–10 min | Bounty complete, gear upgrade or enhancement, new wave block |
| Every 20–40 min | Area boss, new area, milestone chest, new archetype |
| Every 2–5 h | Profession advancement, new skill slot, new families, Rift floors |

P1 and P3 measurements log these events per hour; a gap of more than 15 min with no new item, level or bounty in the first 10 hours is a tuning defect.

## 7. Risks and guards

- **Scope creep into per-class engines** → R01–R08 review on every skill PR; any new primitive needs a design note and tests.
- **Pacing model wrong** → only area multipliers retune; measure before claiming D39.
- **Save schema growth** (enhance level, bounties, director, codex) → one versioned profile bump per phase, default-on-missing, no V1 import (D37), fault-injection tests.
- **Offline reward abuse** → capped, no items, clock sanity checks.
- **Attribute points outweigh gear** (SKILLS_AND_WEAPONS risk K1: 495 points at Lv.80 exceed T3 gear value with the EXT-06 coefficients) → re-check coefficients against the gear tables in the P2 balance simulation before P3 content.
- **Determinism** → Director, bounties and elites use their own RNG streams, separate from combat and loot.

## 8. Decision register (EXT, delegated 2026-12-19)

EXT-01 Loop Director · EXT-02 Auto skill default ON · EXT-03 eight areas · EXT-04 area XP multipliers and throughput model · EXT-05 Foundation Boss in Area 03 with legacy Warden credit kept (**Owner confirm**) · EXT-06 attribute coefficients · EXT-07 class resources · EXT-08 skill tree size and SP sources · EXT-09 tactics rules · EXT-10 smart loot 70/30 · EXT-11 elites · EXT-12 enhancement (salvage refund: **Owner confirm**) · EXT-13 Void Merchant · EXT-14 auto-salvage filter · EXT-15 bounty board · EXT-16 milestones · EXT-17 Void Rift (Gold quality on Rift floors: **Owner confirm**) · EXT-54 lower equipment drop gate in Areas 02–08, 3% small / 6% large, so the 30-slot Pack does not flood (Area 01 keeps the locked 45/35%) (**Owner confirm**) · EXT-18 offline rewards · EXT-19 weapon tiers · EXT-20 mastery evolution stages · EXT-21 class tree structure. Detailed specs add EXT-22–39 (skills and weapons), EXT-40–59 (world and loot), EXT-60–79 (loop systems).

The owner can overrule any EXT item; until then they are the planning defaults for the phases above.
