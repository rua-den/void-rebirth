# Continuous Loop · World, enemies, bosses and loot

Status: **authorable planning spec**, 2026-12-19, under the owner's delegation of that day. Parent plan: [CONTINUOUS_LOOP_PLAN](../CONTINUOUS_LOOP_PLAN.md) (EXT-01–21). This file adds delegated defaults **EXT-40–EXT-59** only. Every number is a starting value for content tables and balance simulation, not a measured result. Nothing here authorizes code, a merge or a release; slices follow [REVIEW_HANDOFF](../../REVIEW_HANDOFF.md) and the [reuse lock R01–R08](../REUSE_ARCHITECTURE_LOCK.md).

Locks this file must respect, cited where used:
- **V101-D34** sequential areas, level/boss gates, return to prior maps, Infinite Farming after the boss. **D35** Smart Loot and Target Farming. **D36** Pack + Shared Stash. **D37** clean reset. **D38** one Battle Core. **D39** pacing targets. **D06** tier eligibility. **D07–D09** rolled instances.
- **W2 locks** ([FINAL_W2_PLAN](../../visual/reviews/w1-live-swap-windows/FINAL_W2_PLAN.md) decision deltas of 2026-12-17): two-stage equipment roll (outer gate, then relative quality weights); small 45% 30:0:0, medium/large 35% 30:15:0, boss 100% 30:20:5; **Gold quality is boss-only**; new-item affixes Bronze 0 / Silver 1 / Gold 2; currency small gold 30% 1–3, cog 10% 1; large (and medium) gold 40% 2–5, cog 20% 1–3; boss gold 100% 100–150, cog 100% 30–40; separate currency RNG; first eligible ordinary kill gives one guaranteed Bronze that replaces its roll and is consumed even by a full Pack; salvage Bronze/Silver/Gold = 1+1 / 2+2 / 3+3; full Pack loses an ordinary equipment offer; W2 trial drop pool is weapons only.
- **Existing runtime values** (read from this tree): [`wave_fixture.gd`](../../../game/content/waves/wave_fixture.gd) final wave 30, farm wave 20, intermission 120 ticks, farm intermission 180 ticks, wave-clear heal 30%, Warden with 6 escorts at wave-29 scaling and a one-time enrage summoning 4 Swarmers; [`arena_definition.gd`](../../../game/content/areas/arena_definition.gd) arena half-extents 600×330, spawn interval 20 ticks, enemy cap 10; [`fixture_combat_tables.gd`](../../../game/domain/combat/actions/fixture_combat_tables.gd) rows `[move_speed, radius, attack_range, attack_interval_ticks]`; enemy HP/ATK/DEF and +4% HP / +3% ATK per wave above 1 from [enemies wiki](../../wiki/enemies.md).

**Area 01 is frozen.** Its waves, enemy rows, Warden, loot and currency tables, first-drop guarantee and RNG draw order stay exactly as W2 ships them. Everything new in this file applies to Areas 02–08, bosses after the Warden, elites and the Rift.

All ticks are 60 Hz simulation ticks. Percentages written as bps in data (10,000 bps = 100%). XP is stored ×100 as today.

---

## 1. Areas

### 1.1 Area table (EXT-40)

| # | Area | Theme | Rank gate | Level band | Unlock rule | Waves | Boss | Enemy cap | Item tier | XP × (EXT-04) | Currency × | Phase |
|---|---|---|---|---|---|---|---|---:|---|---:|---:|---|
| 01 | Ashen Outskirts | Burnt fields, broken fences | Base | 1–10 | New character | 30 (boss on 30) | Hollow Warden | 10 | T1 | 1.0 | 1.0 | exists |
| 02 | Hollow Marsh | Reed bog, green fog | Base | 10–20 | A01 boss clear + Lv.10 | 20 + boss wave 21 | Mire Matron | 12 | T1 | 1.2 | 1.6 | P1 |
| 03 | Bone Quarry | Pale stone pit, bone scaffolds | Base | 20–30 | A02 boss clear + Lv.20 | 20 + 21 | Quarry Colossus (Foundation, EXT-05) | 12 | T1 | 1.8 | 2.5 | P1 |
| 04 | Cinder Steppe | Ash plains, ember storms | Rank I | 30–40 | A03 boss clear + Lv.30 + Rank I | 20 + 21 | Ember Khan | 14 | T2 | 3.0 | 3.5 | P2 |
| 05 | Drowned Abbey | Flooded nave, bells | Rank I | 40–50 | A04 boss clear + Lv.40 | 20 + 21 | Abbess of Tides | 14 | T2 | 3.6 | 4.5 | P2 |
| 06 | Rust Labyrinth | Iron maze, steam vents | Rank I | 50–60 | A05 boss clear + Lv.50 | 20 + 21 | Gearwright | 14 | T2 waves 1–9, T3 waves 10+ and boss | 4.2 | 6.0 | P3 |
| 07 | Pale Canopy | White forest, falling petals | Rank I | 60–70 | A06 boss clear + Lv.60 | 20 + 21 | Weeping Stag | 14 | T3 | 4.8 | 7.5 | P3 |
| 08 | Void Threshold | Cracked sky, floating rubble | Rank I | 70–80 | A07 boss clear + Lv.70 | 20 + 21 | Herald of the Void | 14 | T3 | 5.4 | 9.0 | P3 |

Rules:
- A character can re-enter any area it has unlocked (D34). A Base character cannot enter A04+ (rank gate). A Rank I character can farm A01–A03; drops there stay T1.
- **Farm** in an area becomes available after that area's boss clear, using the same farm entry policy A01 uses today. A Farm cycle is one repeat of the area's farm wave (§1.4) with farm intermission 180 ticks, until the player leaves.
- **Challenge Boss** (EXT-41): after the first clear, the area card offers a boss-only run (boss + its scripted adds, no ordinary waves). It pays the normal boss table but never the first-clear rewards again. This is how Skill Books and Gold-quality items are target-farmed (D35).
- Wave-clear heal stays 30% (existing). Spawn interval stays 20 ticks. Arena shell stays 600×330 half-extents for all areas (art changes only; no new geometry in V1.0.1).
- T3 items need Lv.55 to equip (EXT-21 tier mapping); A06 drops T3 from wave 10, so a Rank I Lv.50–54 player can collect or stash it before equipping it at Lv.55.

### 1.2 Archetype base rows (EXT-42)

Rows are level-1 normalized. An area row = base row × area multipliers (§1.3), then the existing per-wave scaling. Group decides the loot and currency table (§5); medium enemies use the large table (W2 lock).

| Archetype | Group | HP | PATK | MATK | PDEF | MDEF | Move | Radius | Range | Attack ticks | Base XP | Elite eligible | Source |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|---|
| Grunt | small | 40 | 8 | 0 | 0 | 0 | 60 | 12 | 24 | 60 | 1.0 | yes | existing |
| Swarmer | small | 20 | 5 | 0 | 0 | 0 | 95 | 10 | 20 | 45 | 1.0 | yes | existing |
| Brute | large | 140 | 20 | 0 | 2 | 0 | 45 | 18 | 30 | 90 | 1.5 | yes | existing |
| Spitter | small | 30 | 0 | 9 | 0 | 1 | 55 | 11 | 200 | 90 | 1.2 | yes | new A02 |
| Shieldbearer | large | 110 | 10 | 0 | 4 | 1 | 45 | 16 | 26 | 75 | 1.5 | yes | new A03 |
| Splitter | large | 70 | 9 | 0 | 1 | 0 | 65 | 14 | 24 | 60 | 1.2 | yes | new A04 |
| Splitter child | small | = area Swarmer row | | | | | | | | | 1.0 | no | new A04 |
| Totem | large | 80 | 0 | 0 | 3 | 3 | 0 | 16 | — | 120 (heal pulse) | 1.5 | no | new A05 |
| Charger | large | 120 | 22 | 0 | 2 | 0 | 50 | 17 | 28 | 80 | 2.0 | yes | new A06 |
| Caster | large | 60 | 0 | 18 | 0 | 3 | 50 | 12 | 240 | 120 | 1.8 | yes | new A07 |
| Phaser | large | 70 | 16 | 0 | 1 | 1 | 70 | 12 | 24 | 50 | 1.8 | yes | new A08 |

Move is world units per second; range and radius are world units; damage per enemy hit = 100% of its channel ATK unless stated, against the victim's channel DEF once, minimum 1 (existing rule).

### 1.3 Area multipliers and computed wave-1 rows (EXT-43)

| Area | HP × | ATK × | DEF add (P and M) | XP × | Currency × | Wave scaling |
|---|---:|---:|---:|---:|---:|---|
| 01 | 1.0 | 1.0 | 0 | 1.0 | 1.0 | +4% HP, +3% ATK per wave above 1 (existing) |
| 02 | 2.2 | 1.8 | 2 | 1.2 | 1.6 | same |
| 03 | 3.0 (owner approved 2026-12-23; was 4.0) | 2.0 (owner approved 2026-12-23; was 2.8) | 5 | 1.8 | 2.5 | same |
| 04 | 6.5 | 4.0 | 8 | 3.0 | 3.5 | same |
| 05 | 9.5 | 5.3 | 12 | 3.6 | 4.5 | same |
| 06 | 13.0 | 6.8 | 16 | 4.2 | 6.0 | same |
| 07 | 17.0 | 8.4 | 21 | 4.8 | 7.5 | same |
| 08 | 22.0 | 10.2 | 26 | 5.4 | 9.0 | same |

Rounding: multiply in bps, round half up once to an integer per stat at row build. DEF add applies to both channels. XP × and Currency × apply to the kill award, not to stats.

Computed wave-1 rows (HP / channel ATK / PDEF / MDEF) for each area's roster:

| Area | Grunt | Swarmer | Brute | New archetype | Previous archetype |
|---|---|---|---|---|---|
| 02 | 88 / 14 / 2 / 2 | 44 / 9 / 2 / 2 | 308 / 36 / 4 / 2 | Spitter 66 / 16 M / 2 / 3 | — |
| 03 | 120 / 16 / 5 / 5 | 60 / 10 / 5 / 5 | 420 / 40 / 7 / 5 | Shieldbearer 330 / 20 / 9 / 6 | Spitter 90 / 18 M / 5 / 6 |
| 04 | 260 / 32 / 8 / 8 | 130 / 20 / 8 / 8 | 910 / 80 / 10 / 8 | Splitter 455 / 36 / 9 / 8 | Shieldbearer 715 / 40 / 12 / 9 |
| 05 | 380 / 42 / 12 / 12 | 190 / 27 / 12 / 12 | 1,330 / 106 / 14 / 12 | Totem 760 / — / 15 / 15 | Splitter 665 / 48 / 13 / 12 |
| 06 | 520 / 54 / 16 / 16 | 260 / 34 / 16 / 16 | 1,820 / 136 / 18 / 16 | Charger 1,560 / 150 / 18 / 16 | Totem 1,040 / — / 19 / 19 |
| 07 | 680 / 67 / 21 / 21 | 340 / 42 / 21 / 21 | 2,380 / 168 / 23 / 21 | Caster 1,020 / 151 M / 21 / 24 | Charger 2,040 / 185 / 23 / 21 |
| 08 | 880 / 82 / 26 / 26 | 440 / 51 / 26 / 26 | 3,080 / 204 / 28 / 26 | Phaser 1,540 / 163 / 27 / 27 | Caster 1,320 / 184 M / 26 / 29 |

Area 01 rows are the existing ones and are not rebuilt from this table.

### 1.4 Wave composition (EXT-44)

Area 01 keeps `WaveFixture.counts(w)` for waves 1–29 and the Warden on 30.

Areas 02–08, ordinary wave `w` in 1–20:
- Grunts `g = 3 + floor(w/2)`; Swarmers `s = 0 if w < 4 else floor((w-2)/2)`; Brutes `b = 0 if w < 8 else 1 + floor((w-8)/5)` (same formula as `WaveFixture.counts`).
- New archetype `n = 0 if w < 3 else min(cap_new, 1 + floor((w-3)/4))`.
- Previous area's archetype (A03+) `m = 0 if w < 6 else min(cap_prev, 1 + floor((w-6)/6))`.
- Caps: Spitter 5, Shieldbearer 4, Splitter 4, Totem 2, Charger 3, Caster 4, Phaser 4.
- Spawn order per wave: interleave by archetype in the order grunt, new, swarmer, previous, brute, repeating; edges rotate 0→1→2→3 as today. Spawn interval 20 ticks, enemy cap per §1.1; queued spawns wait for a free cap slot (existing behavior).
- Boss wave 21: boss plus scripted adds only (§3). Intermission between ordinary waves 120 ticks.
- **Farm wave = wave 15 composition** for A02–A08 (A01 keeps wave 20).

Farm-wave (cycle) composition and yield. Kill time uses the plan model 0.6 kills/s at 1× plus the 180-tick farm intermission.

| Area | Farm composition (count) | Kills per cycle | Base XP per cycle | XP per cycle (× area) | Cycle time at 1× | XP/s |
|---|---|---:|---:|---:|---:|---:|
| 01 | 13 Grunt, 9 Swarmer, 3 Brute (wave 20) | 25 | 26.5 | 26.5 | 44.7 s (0.75 min) | 0.593 |
| 02 | 10 Grunt, 6 Swarmer, 2 Brute, 4 Spitter | 22 | 23.8 | 28.6 | 39.7 s (0.66 min) | 0.719 |
| 03 | 10 G, 6 S, 2 B, 4 Shieldbearer, 2 Spitter | 24 | 27.4 | 49.3 | 43.0 s (0.72 min) | 1.147 |
| 04 | 10 G, 6 S, 2 B, 4 Splitter (+8 children), 2 Shieldbearer | 32 | 34.8 | 104.4 | 56.3 s (0.94 min) | 1.854 |
| 05 | 10 G, 6 S, 2 B, 2 Totem, 2 Splitter (+4 children) | 26 | 28.4 | 102.2 | 46.3 s (0.77 min) | 2.207 |
| 06 | 10 G, 6 S, 2 B, 3 Charger, 2 Totem | 23 | 28.0 | 117.6 | 41.3 s (0.69 min) | 2.847 |
| 07 | 10 G, 6 S, 2 B, 4 Caster, 2 Charger | 24 | 30.2 | 145.0 | 43.0 s (0.72 min) | 3.372 |
| 08 | 10 G, 6 S, 2 B, 4 Phaser, 2 Caster | 24 | 29.8 | 160.9 | 43.0 s (0.72 min) | 3.742 |

Splitter children pay full Swarmer XP (EXT-45). They are bounded (2 per Splitter death, no recursion) and die fast, so they do not create a farm exploit; paying half would leave A04 17% below the plan model.

Full Conquest of A02 (waves 1–20, worked example): 160 Grunts, 81 Swarmers, 24 Brutes, 50 Spitters = 315 kills, 337 base XP × 1.2 = **404.4 XP**, about **9.4 min** at 1× (525 s kills + 20 × 2 s intermissions). Other areas follow the same formula; their totals are computed by the content validator, not hand-maintained.

---

## 2. New archetypes

Every behavior is a composition of shared primitives. The table at §2.8 lists which primitives exist and which each archetype needs. Minimum enemy telegraph is **30 ticks** for any hit above 100% ATK (EXT-46) so the idle controller and the player can react.

### 2.1 Spitter (A02)
- **Behavior:** `hold_range` movement keeps 160–200 units from its target; if the player closes inside 120 it backs off at move speed for up to 60 ticks, then fires anyway. Attack: windup 30 ticks (mouth glow), then a straight Magic projectile at 240 u/s, radius 6, first eligible contact (same rule as Slingshot normal), max travel 260.
- **Damage:** 100% MATK, Magic channel (first Magic-damage enemy, tests MDEF).
- **Targeting:** the player character (only hostile actor in Idle).
- **Engage radius:** 240 (owner approved 2026-12-23). It is wider than the 200 attack range because the Spitter holds its distance: with a shorter radius an idle player can never be reached by a Spitter standing off, so nothing dies and the wave stalls.
- **Counterplay:** ranged families out-range nothing (200 vs 280 Slingshot), melee families must close; Wand guided orb ignores its kiting. Tactics: "retarget to ranged enemies" (P2).

### 2.2 Shieldbearer (A03)
- **Behavior:** chases like a Grunt. `actor_facing` follows its movement or attack heading, turning at most **120° per second**. `frontal_damage_reduction`: **60%** reduction for hits whose source lies inside its front **120° arc**; no reduction from sides/back.
- **Attack:** shield bash, contact at 26, windup 20 ticks, 100% PATK.
- **Counterplay:** projectiles that release from the side, Splash from Mastery Lv.8 (strikes another target's position), Dagger/Assassin behind hits (P2), Hammer stun. Damage numbers show a "blocked" tint so the player learns the arc.

### 2.3 Splitter (A04)
- **Behavior:** Grunt-like chase and 24-range bite, windup 15 ticks.
- **On death:** `on_death_spawn` creates **2 children** (area Swarmer row) at its position ±16 units after **20 ticks**. Children are not elites, cannot split, and do not count against enemy cap for 60 ticks after spawning (so a full cap never deletes them).
- **Counterplay:** AoE skills clear children; single-target families take longer. Reward: children pay small-group currency and XP (EXT-45).

### 2.4 Totem (A05)
- **Behavior:** stationary (move 0), spawns at a random point at least 200 units from the player. Every **120 ticks** `heal_allies_in_radius` restores **4% max HP** to every non-boss ally within **120 units** and **2% max HP** to a boss in range. A ground ring shows the radius.
- **No attack.** Cannot be elite.
- **Counterplay:** default idle targeting gains a rule "Totem first when inside its radius" (EXT-47, applies to Base auto-target too); P2 tactics can disable it.

### 2.5 Charger (A06)
- **Behavior:** chases at 50; melee 28 range, windup 20, 100% PATK. **Charge** every 240 ticks when the target is 120–260 units away: **45-tick** telegraph (line marker, width 30, length to target +40), then `dash_to` at 360 u/s for up to 260 units along the locked line; first contact deals **150% PATK** and knocks back 30 units; the charge ends on contact or at line end. After a charge it is **stunned 40 ticks** if it hit nothing.
- **Counterplay:** sidestep (idle movement steps out of the line, §3.10), punish the 40-tick miss stun.

### 2.6 Caster (A07)
- **Behavior:** `hold_range` 200–240. Cast windup **40 ticks** (rune circle under it), releases a slow orb at 180 u/s, radius 10, max travel 300, **guided for its first 30 ticks** then straight; 120% MATK Magic on first contact.
- Every third cast is a **ground sigil** instead: 45-tick telegraph circle radius 50 at the target's position, 160% MATK.
- **Counterplay:** casts can be interrupted by any stun (P2 statuses) or by killing it during windup; high MDEF gear.

### 2.7 Phaser (A08)
- **Behavior:** chases at 70; melee 24 range, windup 12, 100% PATK. **Blink** every 180 ticks: 20-tick shimmer appears at the destination (within 30 units of the target, picked deterministically by stable actor id), then `blink_to` teleports, ignoring body block; first attack after a blink has windup 6.
- **Counterplay:** blinking resets kiting; Defensive tactics keep distance poorly against it; AoE around self is best.

### 2.8 Primitive dependency table (EXT-48)

Canonical primitive IDs N1–N13 and their phases are in [SKILLS_AND_WEAPONS.md](SKILLS_AND_WEAPONS.md). Mapping: area impact = N1, ground zone = N6, facing = N7, frontal reduction = N11, hold range = N12, on-death spawn = N13, dash/blink/knockback = N4, ally heal = N10 variant.

The parent plan lists three new P1 primitives. Reading this tree, the combat domain has **no area-of-effect impact, ground zone, dash, blink, on-death trigger or range-holding movement** today (`grep` of `game/domain/combat` finds none). These are therefore also needed; each is a shared primitive with its own tests (R02), reused by player skills in P2.

| Primitive | Exists today | First needed by | Also used by |
|---|---|---|---|
| melee contact, straight first-contact projectile, guided projectile | yes | all | — |
| summon adds on HP threshold, enrage stat modifier | yes (Warden) | bosses | — |
| `actor_facing` | no — P1 | Shieldbearer, Colossus | Assassin (P2) |
| `frontal_damage_reduction` | no — P1 | Shieldbearer, Colossus | — |
| `heal_allies_in_radius` | no — listed P1 by the parent plan, first used in P2 | Totem, Abbess | — |
| `telegraphed_area_impact` (circle, line, cone) | **no — P1** | Matron, Colossus, every boss | Whirl, Earthsplitter, Fireball, Volley… (P2) |
| `hold_range` movement | **no — P1** | Spitter, Caster | Archer/Wizard Defensive preset (P2) |
| `ground_zone` (lingering area, tick damage) | **no — P1** | Matron puddles | Trap, Fissure (P2) |
| `on_death_spawn` | **no — P2** | Splitter | — |
| `dash_to` | **no — P2** | Charger, Ember Khan | Pounce, Shadowstep-style (P2) |
| `blink_to` | **no — P2** | Phaser, Herald | Shadowstep (P2) |
| knockback | **no — P2** | Charger, Colossus | Rising Dragon (P2) |

P1 therefore adds **six** primitives, not three. The parent plan should be updated to match (flagged in the summary).

---

## 3. Bosses

Common rules (EXT-49):
- Boss telegraphs ≥ **45 ticks**. Every boss shows its next big attack in the HUD boss bar.
- **Soft enrage:** after 240 s (Base bosses) or 300 s (Rank I bosses) of fight time, +10% ATK every 15 s, no cap. Stops infinite stalemates with healers.
- **Retry:** death during a boss wave follows the Loop Director (EXT-01): auto-retry ×2, then fall back to Farm of the best cleared area. A retry is a fresh attempt: boss full HP, adds reset, phase 1. No partial credit.
- **Boss XP** = 40 × area XP multiplier (A01 Warden keeps 4).
- Bosses are immune to Stun and take Slow at half strength (parent plan). Knockback does not move bosses.
- Boss kill rewards: boss loot table (§5) every kill; **first-clear rewards** once per character, recorded by `first_clear_claimed`.
- Idle handling: the idle controller reads telegraphs from the read model (query-only) and moves out of any telegraph it is inside when the hit would exceed **20% of current HP** (Balanced, default), always (Defensive) or only if lethal (Aggressive). Auto-skill holds the weapon active and class actives for "Exposed" windows when a boss announces one within 120 ticks (EXT-50).

| Boss | Area | HP | ATK | PDEF / MDEF | Move | Radius | Melee range / ticks | XP | Fight target at band gear |
|---|---|---:|---|---|---:|---:|---|---:|---|
| Hollow Warden | 01 | 2,100 | P 38 | 4 / 0 | 50 (70 enraged) | 40 | 50 / 70 (50 enraged) | 4 | existing |
| Mire Matron | 02 | 4,600 | P 40, M 55 | 6 / 4 | 45 | 36 | 45 / 75 | 48 | 60–90 s |
| Quarry Colossus | 03 | 9,500 | P 90 | 12 / 6 | 35 | 48 | 60 / 90 | 72 | 90–120 s |
| Ember Khan | 04 | 72,000 | P 90 | 14 / 10 | 60 | 40 | 50 / 70 | 120 | 90–120 s |
| Abbess of Tides | 05 | 88,000 | M 40, P 90 | 16 / 20 | 40 | 38 | 220 ranged / 90 | 144 | 100–140 s |
| Gearwright | 06 | 250,000 | P 160 | 24 / 18 | 40 | 44 | 55 / 80 | 168 | 100–140 s |
| Weeping Stag | 07 | 46,000 | M 245, P 150 | 26 / 30 | 65 | 46 | 60 / 75 | 192 | 120–160 s |
| Herald of the Void | 08 | 62,000 | P 300, M 300 | 32 / 32 | 60 | 42 | 50 / 60 | 216 | 120–180 s |

Fight targets are balance-simulation gates (P1/P2/P3), not promises.

### 3.1 Hollow Warden (A01, existing, unchanged)
- Enters at the top edge with 6 Grunt escorts at wave-29 scaling. At ≤ 50% HP enrages once: move 70, attack ticks 50, summons 4 Swarmers. Conquest completes when the Warden dies and the player survives that step.
- No new mechanic is added (W2 lock). It is no longer the Foundation Boss (EXT-05, V101-D44); saved Foundation credit from it is kept.
- First clear: existing W2 rewards (boss table 100%, 30:20:5, gold 100–150, cogs 30–40). Unlocks A02 at Lv.10.

### 3.2 Mire Matron (A02)
| Phase | Enters at | Mechanics |
|---|---|---|
| 1 | 100% | Melee swipe 45 range. **Bile Lob** every 300 ticks: 3 telegraphed circles (r 40, 45 ticks) on the player's position and ±60 units; 140% MATK each; each leaves a `ground_zone` for 180 ticks dealing 15% MATK every 30 ticks. |
| 2 | 60% | Summons **4 Spitters** (A02 row, wave 15 scaling) at the four edges once. Bile Lob every 240 ticks. |
| 3 | 25% | Enrage: attack ticks 75→55, Bile Lob 5 circles. |
- Counterplay: leave puddles (idle movement), kill Spitters with Splash or ranged.
- First clear: **one guaranteed Silver T1 item** from the A02 boosted pool (§5.4) (EXT-51), +300 gold, +60 cogs. Unlocks A03 at Lv.20. **Status 2026-12-23: gold, cogs and the Silver item are live. The item waits as a chest on the Bounty Board until the player opens it (see §5.8). The area boost on its roll is not applied yet.**

### 3.3 Quarry Colossus (A03, Foundation Boss)
| Phase | Enters at | Mechanics |
|---|---|---|
| 1 | 100% | `actor_facing` turn rate 60°/s; frontal reduction **40%** in 120°. Melee 60. **Ground Slam** every 360 ticks: 60-tick telegraph circle r 110 around itself, 200% PATK + 30-unit knockback; afterwards **Exposed** for 120 ticks: frontal reduction off, +25% damage taken. |
| 2 | 50% | **Shield Wall**: summons 2 Shieldbearers (A03 row, wave 20 scaling); frontal reduction 70% while any summoned Shieldbearer lives. Slam every 300 ticks. |
| 3 | 20% | Slam radius 140, Exposed shortened to 90 ticks. |
- Counterplay: hold the weapon active for Exposed (auto-skill rule EXT-50), kill Shieldbearers to drop the wall.
- First clear: Foundation completion (EXT-05), one guaranteed Silver T1 item, +600 gold, +120 cogs. Base characters see the Rank I choice once Lv.30 (W2 flow). Unlocks A04 for Rank I at Lv.30. **Status 2026-12-23: gold, cogs and the Silver item are live. The item waits as a chest on the Bounty Board until the player opens it (see §5.8). The area boost on its roll is not applied yet.**

### 3.4 Ember Khan (A04)

W6 tuning note (2026-12-25): the original 16,000 HP / P 125 proposal produced a 22.98 s organic mid-band boss. The Area 04-only revision above followed [real-action Wave 21 pilots](../W6_BOSS_PILOTS.csv); [playtest notes](../W6_PLAYTEST.md) distinguish staged and full-route evidence. The 90–120 s reference is for a representative band build, not a uniform duration for every profession or gear set.
| Phase | Enters at | Mechanics |
|---|---|---|
| 1 | 100% | Melee 50. **War Charge** every 300 ticks: 45-tick line telegraph, `dash_to` 420 u/s up to 320 units, 180% PATK, leaves a burning line (`ground_zone`, 150 ticks, 10% PATK per 30 ticks). |
| 2 | 60% | Summons **3 Splitters** once; War Charge every 240 ticks. |
| 3 | 30% | **Ember Storm**: 4 random telegraphed circles (r 50, 45 ticks, 120% PATK) every 180 ticks in addition. |
- First clear: **+1 Skill Point** (parent EXT-08), guaranteed Silver T2 item, Skill Book 15% (with pity §5.6), +1,500 gold, +300 cogs.

### 3.5 Abbess of Tides (A05)

The [W7 campaign](../W6_W8_PLAN.md) uses two phases. [Natural full-route measurements](../W7_PLAYTEST.md) replaced the preliminary HP/MATK and six-second replenishment. The 120-unit Totem ring, 120-tick pulse and 2% maximum boss heal are unchanged.

| Phase | Enters at | Mechanics |
|---|---|---|
| 1 | 100% | Tide Orbs: 220 range, guided for 30 ticks then travel straight, 120% MATK, every 90 ticks when free. The first **Bell Toll** is due after 360 ticks; later calls are due 900 ticks apart and replenish only empty slots, up to two live/pending Totems. Each is placed ≥200 units from the player, within the normal patrol disc. A 45-tick Toll warning precedes release. |
| 2 | 55% | Retains the Bell replenishment schedule. Orbs accelerate to 70 ticks. **Tidal Wave** every 300 ticks when free: a 50-tick horizontal warning freezes the full-width, 80-unit-high impact; 200% MATK. No third phase, third Totem or instant phase-crossing replacement. |
- Counterplay: kill the living support that protects your target, or leave the yellow tide line. The Abbess physically approaches a Totem to receive healing; the sea-green ring is beneficial to its side, never a damage zone.
- First clear: existing per-character skill-point milestone, guaranteed Silver T2 from the Abbey pool, +2,000 gold and +400 cogs. The older skill-book proposal is not activated by W7.

### 3.6 Gearwright (A06 · W8 implementation)

| Phase | Enters at | Mechanics |
|---|---|---|
| 1 | 100% | Melee range 55. A non-retreating 240-unit engagement disc keeps opponents with shorter reach able to counter. Deploys up to two stationary, rewardless Turrets per cast; first call at fight opening, subsequent 420-tick cadence, max four live/pending. The ordinary reward-bearing Turret also appears from wave 14. |
| 2 | 60% | Two rewardless Chargers arrive once. Deployment remains capped at four. Overheat on a 480-tick cadence: a 60-tick warning fixes a 90-unit vent circle; the 180% physical impact is followed by 150 ticks with attacks suppressed and +30% incoming damage before defense. Evading the circle does not prevent Exposed. Independent Turrets may still attack. |

No third phase, six-Turret cap or skill-book roll in W8. First clear: one derived character skill point, guaranteed Silver from the real Rust Tier III pool, +3,000 gold and +600 cogs. A cleared card can challenge the boss again for ordinary boss rewards, never the initial payout. See the [Rust measurements](../W8_PLAYTEST.md).

### 3.7 Weeping Stag (A07)
| Phase | Enters at | Mechanics |
|---|---|---|
| 1 | 100% | Melee antler sweep: 45-tick cone 100°, range 90, 150% PATK. **Petal Volley** every 240 ticks: 5 guided-30-tick orbs 110% MATK. |
| 2 | 60% | Summons **3 Casters** once; volley every 200 ticks. |
| 3 | 30% | **Lament**: 60-tick telegraph, whole arena except a safe circle r 80 that appears around a random edge point; 250% MATK. Every 420 ticks. |
- Counterplay: idle movement must path to the safe circle (EXT-50); Defensive preset recommended.
- First clear: +1 SP, guaranteed Silver T3, Skill Book 15%, +4,000 gold, +800 cogs.

### 3.8 Herald of the Void (A08)
| Phase | Enters at | Mechanics |
|---|---|---|
| 1 | 100% | Alternates Physical melee (60 ticks) and Magic void bolt (straight, 260 range, 120% MATK). **Blink Strike** every 300 ticks: 30-tick shimmer, `blink_to` behind the player (uses `actor_facing`), 200% PATK. |
| 2 | 65% | **Void Rifts**: 2 rifts at edges, each summons 1 Phaser + 1 Caster every 360 ticks until destroyed (rift HP 3,000, no DEF). |
| 3 | 30% | **Collapse**: arena shrinks by a `ground_zone` ring (edges inward 120 units over 600 ticks, 10% max HP per 30 ticks outside). Blink every 200 ticks. |
- First clear: +1 SP, guaranteed Gold-quality T3 item (boss item, Gold lock respected), Skill Book 100% (first clear only), **2 Class Fragments** (Rank II hook, §5.7), +6,000 gold, +1,200 cogs. Unlocks Infinite Farming at the top band and the Void Rift (parent EXT-17).

### 3.9 Boss first-clear summary

| Boss | SP | Guaranteed item | Skill Book | Gold | Cogs | Other |
|---|---:|---|---|---:|---:|---|
| Warden | — | W2 boss roll | — | 100–150 | 30–40 | existing |
| Matron | — | Silver T1 | — | 300 | 60 | |
| Colossus | — | Silver T1 | — | 600 | 120 | Foundation (EXT-05) |
| Ember Khan | 1 | Silver T2 | — (campaign) | 1,500 | 300 | |
| Abbess | 1 | Silver T2 | — (campaign) | 2,000 | 400 | |
| Gearwright | 1 | Silver T3 | — (campaign) | 3,000 | 600 | |
| Weeping Stag | 1 | Silver T3 | 15% + pity | 4,000 | 800 | |
| Herald | 1 | Gold T3 | 100% | 6,000 | 1,200 | 2 Class Fragments |

The full design projects 5 SP from Rank I bosses (EXT-08); the six currently populated areas include three Rank I first-clear SP sources (A04–A06). First-clear currency is paid in addition to the normal boss kill table.

### 3.10 Idle movement against telegraphs (EXT-50)
- Query each decision tick: active enemy telegraphs from the read model (shape, remaining ticks, expected damage).
- If the controlled actor is inside one and the threshold applies (§3 common rules), emit a move intent to the nearest point outside all active telegraphs, preferring the side away from the boss; resume normal targeting when clear.
- Safe-circle mechanics (Stag Lament) invert the test: move inside.
- Purely intents; the simulation decides movement and damage. Same code for Base (P1) and Rank I tactics presets (P2).

---

## 4. Elites (parent EXT-11, details EXT-52)

- Chance: **1%** per ordinary enemy at spawn (own RNG stream `elite`). Not eligible: bosses, boss adds, Splitter children, Totems. At most **2 elites alive**; a roll that would exceed this is skipped (not re-rolled).
- Stats: ×3 HP, ×1.3 ATK (after area and wave scaling). Visual: outline + affix icon above the health bar.
- Affix (one, uniform):

| Affix | Exact effect |
|---|---|
| Hasted | +40% move speed, attack ticks × 0.7 (round down) |
| Armored | +(8 + area DEF add) PDEF and MDEF |
| Vampiric | heals 30% of damage it deals (post-DEF, round down, at impact) |
| Volatile | on death: 45-tick telegraph circle r 60 at its corpse, then 150% of its ATK on its channel to the player if inside |

- Rewards: ×3 XP, equipment outer gate **100%**, Silver weight ×2 within its group's pool (small elite 30:30:0, large elite 30:30:0), **no Gold** (Gold stays boss-only), gold currency amount ×3, cogs unchanged.
- **Rift stacking:** on Rift floor `f`, each elite has `1 + floor(f/5)` distinct affixes (max 4), and elite chance is `1% + 0.5% × floor(f/10)` capped at 5%. Max alive stays 2.

---

## 5. Loot

### 5.1 RNG streams (EXT-53)
Seeded per attempt from the existing attempt seed with distinct salts. Area 01 keeps its current streams and draw order exactly.

| Stream | Draws |
|---|---|
| `combat` (existing) | combat only |
| `equipment` (existing) | outer gate, quality, template, rolls |
| `currency` (existing, W2 lock) | gold and cog chance and amount |
| `elite` (new) | elite promotion and affix |
| `smart_loot` (new) | slot pick, profession-vs-any pick, family pick (A02+) |
| `material` (new) | Skill Book, fragment, Class Fragment |

A draw in one stream never moves another. Each kill draws in a fixed order inside each stream so replay with the same seed is exact.

### 5.2 Equipment tables per group (EXT-54)

Area 01: unchanged W2 table (small 45%, large 35%, boss 100%; weights 30:0:0 / 30:15:0 / 30:20:5; weapons only; equal across the five Base families).

Areas 02–08: the two-stage rule and weights stay; the **outer gate is lowered** so a Pack of 30 is not flooded (A01 rates would give ~11 offers per 45 s cycle).

| Group | Outer gate A02–A08 | Quality weights B : S : G | Gold eligible |
|---|---:|---|---|
| small | 3% | 30 : 0 : 0 | no |
| large (and medium) | 6% | 30 : 15 : 0 | no |
| elite (any group) | 100% | 30 : 30 : 0 | no |
| boss | 100% | 30 : 20 : 5 | **yes (boss-only lock)** |

Expected offers per Farm cycle ≈ 0.7–1.0 (about one per minute at 1×), plus elites. These new-area gates are a delegated default; Area 01's locked values are not changed.

Affixes per quality (W2 lock): Bronze 0, Silver 1, Gold 2 distinct lines. Main stat and affix ranges per tier are owned by the equipment fork's tables; this file only chooses which tier drops where (§1.1).

### 5.3 Slot pick and Smart Loot (parent EXT-10, algorithm EXT-55)

1. **Slot** (A02+; A01 stays weapon-only): weights Weapon 30, Helmet 10, Chest 12, Pants 10, Gloves 10, Boots 10, Necklace 9, Ring 9 (sum 100). Area boosts (§5.4) double the listed slots' weights before normalizing.
2. **If Weapon**, pick the family:
   - Base character (A02–A03): equipped family weight 3, other four trial families weight 1 each (equipped ≈ 43%). Area family boosts ×2 apply on top.
   - Rank I character: draw `u` in [0, 10,000) from `smart_loot`. If `u < 7,000`: choose among the **profession's three families** (equal weights, ×2 for area-boosted ones). Else: choose among **all 15 families** (equal, ×2 for boosted). Off-class weapons are allowed (D35) and go to Pack/Stash; equipping still checks eligibility (D36).
3. **If armor or jewelry:** no class restriction in V1.0.1 (shared pool). The main-stat channel leans to the profession: Wizard rolls MDEF main stat 60% / PDEF 40%; other classes 40 / 60; Base 50 / 50.
4. Quality from §5.2, then the template's rolled stats and affixes (existing roll-once path, D07–D08).

### 5.4 Target farming: "Drops here" (EXT-56)

Shown on each area card. Boosted entries have ×2 weight in step 1 or 2.

| Area | Boosted slots | Boosted families | Boss-only items |
|---|---|---|---|
| 01 | — (weapons only, W2) | — (equal five) | Gold-quality trial weapons |
| 02 | Boots, Gloves (armor) | Slingshot, Wand | Gold T1 any slot |
| 03 | Chest, Helmet | Sword, Gloves (weapon) | Gold T1 any slot |
| 04 | Chest, Pants | Existing five weapon families; named Cinder gear | Gold T2 any slot |
| 05 | Necklace, Helmet | Existing five weapon families; named Abbey gear | Gold T2 any slot |
| 06 | Weapon, Ring | All five existing families share the doubled weapon weight; rings shift a fixed attack budget toward physical | Gold T3 any slot |
| 07 | Ring, Necklace | Dual blades, Dagger, Sword | Gold T3 any slot |
| 08 | Boots, Pants | Wand, Gloves (weapon), Slingshot | Gold T3 weapons ×2 |

A04–A06 use the five existing legal families. A07–A08 and their future family expansions remain design proposals, not populated destinations.

### 5.5 Currency per area (EXT-57)

Chances stay the W2 values; amounts are multiplied by the area currency multiplier (§1.3), rounded half up per draw. Area 01 is unchanged.

| Area | Small gold (30%) | Small cog (10%) | Large gold (40%) | Large cog (20%) | Boss gold | Boss cogs |
|---|---|---|---|---|---|---|
| 01 | 1–3 | 1 | 2–5 | 1–3 | 100–150 | 30–40 |
| 02 | 2–5 | 2 | 3–8 | 2–5 | 160–240 | 48–64 |
| 03 | 3–8 | 3 | 5–13 | 3–8 | 250–375 | 75–100 |
| 04 | 4–11 | 4 | 7–18 | 4–11 | 350–525 | 105–140 |
| 05 | 5–14 | 5 | 9–23 | 5–14 | 450–675 | 135–180 |
| 06 | 6–18 | 6 | 12–30 | 6–18 | 600–900 | 180–240 |
| 07 | 8–23 | 8 | 15–38 | 8–23 | 750–1,125 | 225–300 |
| 08 | 9–27 | 9 | 18–45 | 9–27 | 900–1,350 | 270–360 |

Elites: gold amount ×3 on their group's row. Currency is credited to the earning character's wallet through the existing kill receipt (W2 lock), never shared.

### 5.6 Skill Books and fragments (EXT-58)

The parent plan's "Area farm 0.5% per kill" would give about **10 books per hour** (2,160 kills/h × 0.5%), which empties the skill tree's book gate in minutes. Replaced by:

| Source | Drop | Who |
|---|---|---|
| Rank I boss kill (A04–A08, any kill incl. Challenge) | Skill Book 15% | Rank I characters |
| Boss book pity | guaranteed on the **7th** consecutive Rank I boss kill without a book | per character |
| Herald first clear | Skill Book 100% | once |
| Ordinary kill in A04–A08 | **Skill Book Fragment 0.05%** (elite 1%) | Rank I characters |
| Void Merchant | 1 fragment offer per refresh (parent EXT-13) | — |
| Fragments → book | 5 fragments = 1 Skill Book (menu action) | — |

Expected: ≈1.1 fragments/h from farming (≈0.2 books/h) plus boss books; ≈4–6 books across the Rank I journey, enough for the class tree's book-gated nodes but not all of them by Lv.60.

Skill Books, fragments and Class Fragments are **wallet materials** (counters on the character, like gold), not Pack items. They take no slot and are never lost to a full Pack.

### 5.7 Class Fragments (Rank II hook, D30)

Dropped only in A08: Herald first clear 2, Herald repeat kill 1 (100%), A08 elite 2%, Rift floor ≥ 20 boss-floor 1. Stored as a wallet counter; no V1.0.1 consumer (Rank II is out of scope, D33).

### 5.8 Pity and guarantees

- First ordinary drop guarantee: **unchanged** (W2 lock, Area 01 behavior; it is consumed once per character, wherever the first eligible ordinary kill happens).
- Boss first-clear guaranteed item (A02–A08): if the Pack is full it goes to the **Unclaimed queue** (max 5, shared with Milestone Chests, parent plan) instead of being lost; ordinary and repeat-boss equipment offers still follow the W2 full-Pack loss rule.
  - **Implemented (2026-12-23).** A claimed marker per area grants the item exactly once. Every Area 02/03 already `cleared` without a marker is still owed one item. Loading does not write the save; the chest is queued by the Loop Director or by the first Bounty Board command. A Rank I character has no Bounty Board entry in the menu yet, so an owed item stays saved until that UI exists.
- Skill Book pity: §5.6. No pity for Gold quality (would change the locked 5/55 boss odds).

### 5.9 Full-Pack behavior per reward type

| Reward | Pack full |
|---|---|
| Ordinary / elite / repeat-boss equipment offer | Lost (W2 lock), reported in the reward chip |
| Boss first-clear guaranteed item | Unclaimed queue (max 5); if the queue is also full, the oldest queue entry is kept and the new one waits as a persistent "claim" prompt on the area card |
| Gold, cogs | Credited (no slot) |
| Skill Book, fragments, Class Fragments | Credited (wallet materials) |
| Milestone Chest | Unclaimed queue (parent plan) |
| XP, Mastery | Credited (existing) |

---

## 6. Economy model per band (EXT-59)

Income uses the farm compositions (§1.4), currency tables (§5.5) and the pacing hours (§7). Expected per kill: small gold 0.6 × area ×, small cogs 0.1 ×; large gold 1.4 ×, large cogs 0.4 ×. Salvage income (W2 1/2/3 per item, ≈65 items/h in A02+) adds ≈ 70 gold and 70 cogs per hour and is left out of the ratio. Area 01 with W2 gates yields ≈ 880 items/h if all are salvaged; that is Base's main cog source for its 0.37 h.

**Sinks:**
- Enhancement (parent EXT-12) to level `n`: gold `20·n²·Fg`, cogs `12·n·Fc`, with tier factors **T1 Fg 1 / Fc 1, T2 Fg 2.5 / Fc 3, T3 Fg 3 / Fc 7**. The parent's flat `2·n` cogs makes cogs a dead currency (Base would spend 240 of 1,512 cogs); `12·n` with tier factors fixes that. Flagged for the parent plan.
- Intended enhancement state at band-group end, with 1.5× churn for replacing gear: Base all 8 slots avg +4; T2 avg +5; T3 avg +8.
- Merchant (parent EXT-13): band item Bronze 60·Fg, Silver 200·Fg gold; fragment 400 gold; refresh 50 gold. Bounty reroll 25 gold. Respec 50 × level gold.

| Band group | Hours (§7) | Gold in | Cogs in | Enhancement gold | Other gold sinks | Gold ratio (sink/in) | Enhancement cogs | Cog ratio |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Base Lv.1–30 (A01–A03, T1) | 2.46 | 7,234 | 1,512 | 7,200 | 200 (8 rerolls) | **1.02** | 1,440 | **0.95** |
| Rank I Lv.30–50 (A04–A05, T2) | 5.20 | 33,977 | 7,368 | 33,000 | 3,875 (15 rerolls, 10 merchant buys, 1 respec at Lv.40) | **1.09** | 6,480 | **0.88** |
| Rank I Lv.50–80 (A06–A08, T3) | 11.80 | 156,298 | 35,933 | 146,880 | 16,250 (30 rerolls, 30 merchant buys, 2 respecs) | **1.04** | 36,288 | **1.01** |

Per-band income behind the table (the Base hours predate the P1-WP13 XP retune and were not recomputed; see §7):

| Band | Area | Gold/h | Cogs/h | Hours | Gold | Cogs |
|---|---|---:|---:|---:|---:|---:|
| 1–10 | 01 | 1,401 | 274 | 0.37 | 518 | 101 |
| 10–20 | 02 | 2,150 | 406 | 0.90 | 1,935 | 365 |
| 20–30 | 03 | 4,018 | 879 | 1.19 | 4,781 | 1,046 |
| 30–40 | 04 | 5,727 | 1,253 | 2.23 | 12,771 | 2,794 |
| 40–50 | 05 | 7,140 | 1,540 | 2.97 | 21,206 | 4,574 |
| 50–60 | 06 | 10,150 | 2,302 | 3.35 | 34,003 | 7,712 |
| 60–70 | 07 | 13,057 | 3,013 | 3.87 | 50,531 | 11,660 |
| 70–80 | 08 | 15,669 | 3,616 | 4.58 | 71,764 | 16,561 |

All ratios land in **0.8–1.2**. Boss first-clear currency (§3.9, ≈ 17,000 gold total) and elites add ≈ 5–10% income; P3 measurement checks the live ratio.

---

## 7. Pacing check (vs the parent model)

Band XP from the unchanged curve `15 + 8L + L²`. "Spec" uses the farm cycles of §1.4; "model" is the parent plan's 0.66 XP/s × area multiplier.

| Band | XP | Area | Model XP/s | Spec XP/s | Diff | Model h | Spec h |
|---|---:|---|---:|---:|---:|---:|---:|
| 1–10 | 780 | 01 | 0.660 | 0.593 | −10% | 0.33 | 0.37 |
| 10–20 | 3,495 | 02 | 0.792 | 0.719 | −9% | 1.23 | 1.35 |
| 20–30 | 8,195 | 03 | 1.188 | 1.147 | −3% | 1.92 | 1.98 |
| 30–40 | 14,895 | 04 | 1.980 | 1.854 | −6% | 2.09 | 2.23 |
| 40–50 | 23,595 | 05 | 2.376 | 2.207 | −7% | 2.76 | 2.97 |
| 50–60 | 34,295 | 06 | 2.772 | 2.847 | +3% | 3.44 | 3.35 |
| 60–70 | 46,995 | 07 | 3.168 | 3.372 | +6% | 4.12 | 3.87 |
| 70–80 | 61,695 | 08 | 3.564 | 3.742 | +5% | 4.81 | 4.58 |

Totals: Base farm is 3.70 h by the spec column and 3.48 h by the model column. The model's 0.6 kills/s is slower than the measured game, so for the Base band the bot measurement in §7.1 governs the pacing target, not the model. Rank I farm 17.0 h (+ bosses and Conquest ≈ 1 h ≈ **18 h**, model only).

### 7.1 Measured Base band (P1-WP13, SHA `44dae8ea`)

A bot (`tests/measure/V101_LOOP_PACING`, seed 11, headless Godot 4.8) played from a new profile to Level 30 and the Area 03 boss clear. **Minutes are simulated game time at 1× plus a fixed 20 s per menu visit.** This is not a human playthrough and does not by itself pass D39 or P1-WP13 for a human player.

| Family | L10 | L20 | L30 | Area 01 clear | Area 02 clear | Area 03 clear | Deaths | Menu visits |
|---|---:|---:|---:|---|---|---|---|---:|
| Sword | 14.6 | 67.1 | 147.2 | 11.7 (L8) | 22.4 (L12) | 75.7 (L21) | 2 in A01 | 26 |
| Wand | 13.4 | 62.0 | 136.8 | 10.0 (L8) | 20.2 (L12) | 69.9 (L21) | 0 | 24 |
| Slingshot | 12.7 | 58.0 | 135.7 | 9.5 (L8) | 19.1 (L12) | 66.4 (L21) | 0 | 24 |
| Gloves | 14.7 | 67.4 | 147.6 | 11.8 (L8) | 22.7 (L12) | 75.6 (L21) | 2 in A01 | 26 |
| Dagger | 14.1 | 65.6 | 152.3 | 10.6 (L8) | 22.0 (L12) | 78.0 (L21) | 3 in A03 | 27 |

Lv.30 takes 135.7–152.3 min (about 2.3–2.5 h), inside the 130–160 bot-minute target set for this retune. The earlier multipliers (×1.8 / ×3.0) measured 90–100 min with the same bot.

Flags:
- All bands are within ±10% of the model. The Area 02/03 retune comes from the measured run (§7.1), not from this comparison.
- **Lv.80 risk:** if real kill rate in A06–A08 beats 0.6/s (likely with full Rank I kits), total time drops below 20 h. P3 measurement must check this first; the lever is the A06–A08 XP multipliers (parent rule: retune multipliers only).
- A01 runs 10% slow, which W2 already ships; not changed.

---

## 8. Data shape, save, tests, risks

### 8.1 Content types (aligned with existing content)
Existing anchors: `WaveFixture` (constants + `counts(w)`), `ArenaDefinition` (shell, spawn interval, cap), `FixtureCombatTables` rows, `V101ItemTemplate`, the W2 reward composer (`v101_w2_reward_composer.gd`, `v101_conquest_rewards.gd`). New types follow the same pattern: typed `RefCounted`/`Resource` definitions, validated at load, integers in bps and ×100.

```text
AreaDef
  area_id, display_key, rank_gate (base|rank_1), level_min, level_max
  unlock_requires_area_boss: area_id?, unlock_min_level
  final_wave, boss_wave, farm_wave, intermission_ticks=120, farm_intermission_ticks=180, heal_pct=30
  spawn_interval_ticks=20, enemy_cap, arena_shell_id
  roster: [archetype_id], new_archetype_id, prev_archetype_id?, composition_rule_id
  hp_mult_bps, atk_mult_bps, def_add, xp_mult_bps, currency_mult_bps
  item_tier_rule [{from_wave, tier}], loot_table_id, drops_here {slot_boosts[], family_boosts[]}
  boss_id, soft_enrage_ticks, first_clear_reward_id

EnemyRowDef
  archetype_id, group (small|large|boss), elite_eligible
  max_hp, patk, matk, pdef, mdef, move_speed, radius, attack_range, attack_interval_ticks
  xp_x100, telegraph_ticks, behavior [{primitive_id, params}]   # composition only

BossPhaseDef
  boss_id, phase_index, enter_hp_bps
  actions [{action_id, cooldown_ticks, telegraph_ticks, shape, size, damage_bps, channel, zone?}]
  adds [{archetype_id, count, scale_wave, edge_rule, once}]
  modifiers [{stat_id, kind, value}], exposed {ticks, damage_taken_bps}?

LootTableDef
  table_id, group, outer_gate_bps, quality_weights {bronze, silver, gold}
  slot_weights {slot_id: w}, family_rule (equal5|equipped3|smart7030), tier
  currency {gold_chance_bps, gold_min, gold_max, cog_chance_bps, cog_min, cog_max}
  materials [{material_id, chance_ppm, rank_gate}]
EliteAffixDef
  affix_id, modifiers[], on_hit?, on_death?
FirstClearRewardDef
  area_id, skill_points, guaranteed_item {tier, quality, pool}, skill_book_bps, gold, cogs, class_fragments
```

Validator rules: every `archetype_id` has a row; composition caps match; weights > 0 sum; Gold weight non-zero only on `group = boss`; A01 tables byte-identical to the W2 composer's values; every primitive id is registered.

### 8.2 Save fields (one versioned profile bump, default-on-missing, no V1 import — D37)
Per character:
- `areas: {area_id: {unlocked: bool, frontier_wave: int, boss_cleared: bool, first_clear_claimed: bool, boss_kills: int}}` — the existing A01 frontier and Conquest clear map to `area_01`.
- `wallet.materials: {skill_book: int, book_fragment: int, class_fragment: int}` beside gold/cogs, integer-bounded like the wallet.
- `pity: {skill_book_miss_streak: int}`.
- `unclaimed: [{reward_id, source, item_instance?}]` max 5 (shared with Milestone Chests).
- `rift_best_floor: int` (P4).
Profile-wide: none new (Stash unchanged).

### 8.3 Test oracles
1. A01 regression: same seed → identical waves, rewards, RNG draws, currency and first-drop guarantee as the current W2 build.
2. Composition: `counts` for every area and wave 1–20 matches the formula and caps; farm wave = wave 15.
3. Row build: every area × archetype stat equals §1.3 values (rounding half up once).
4. Unlock: boss + level gate, Rank I gate for A04+, return to earlier areas, Challenge Boss only after first clear.
5. Each new primitive (§2.8) has isolated fixtures: facing turn rate, frontal arc edges inclusive/exclusive, heal radius edge, area impact shapes, hold-range, ground zone ticks, on-death spawn count/no recursion, dash stop on contact, blink destination tie-break, knockback immunity for bosses.
6. Telegraph minimums (30 / 45 ticks) enforced by validator.
7. Boss phases enter exactly once at their HP threshold, including a single hit crossing two thresholds (both fire, in order).
8. Soft enrage starts at 240/300 s and stacks every 15 s.
9. Retry restores boss full HP and phase 1; no reward without a kill.
10. Elite: 1% per enemy, max 2 alive, skip-not-reroll, no Gold, affix effects, Rift affix stacking.
11. Loot two-stage: per-group gate then normalized weights; Gold only on boss tables; A02+ gates 3/6/100/100.
12. Smart Loot 70/30 distribution within tolerance over 100,000 seeded draws; Base equipped-family 3:1.
13. Stream isolation: adding elites or materials does not move equipment or currency draws.
14. Skill Book 15% and pity on the 7th consecutive miss; fragments 5→1 conversion transactional.
15. First-clear rewards once per character, idempotent across crash/reopen.
16. Full Pack: ordinary offer lost; first-clear item queued; materials credited.
17. Idle telegraph avoidance: actor leaves a telegraph above threshold; safe-circle inversion.
18. Economy simulation: gold and cog sink/income ratios per band group in 0.8–1.2.
19. Pacing simulation per band within ±25% of §7; measured 1 h per band (P3 gate).
20. Save: new fields default when missing; old W2 A01 progress maps to `area_01`; corrupt counts rejected.

### 8.4 Risks
- **Primitive count:** six new P1 primitives (not three) and four more in P2. Mitigation: build them once with player skills in mind; one owner per primitive.
- **Idle AI telegraph dodging** is the biggest behavior change; without it, bosses become pure DPS checks. Mitigation: ship it in P1 with the Matron and Colossus as test beds.
- **Lv.80 time near 20 h** lower bound (§7).
- **Lower outer gates in A02+** change drop feel versus A01; mitigated by elites, boss tables and target farming. Owner can raise them without touching anything else.
- **Totem/Abbess healing stalemates** for low-DPS builds; soft enrage bounds them.
- **Economy depends on tier factors** for enhancement that differ from the parent plan's flat cost; must be reconciled before P3 coding.

## EXT register (this file)

EXT-40 area table and gates · EXT-41 Challenge Boss · EXT-42 archetype base rows · EXT-43 area multipliers · EXT-44 wave composition and farm wave 15 · EXT-45 Splitter children full XP · EXT-46 enemy telegraph minimum · EXT-47 Totem-first targeting · EXT-48 primitive dependency list · EXT-49 boss common rules · EXT-50 idle telegraph avoidance and Exposed-window skill hold · EXT-51 boss first-clear rewards · EXT-52 elite details · EXT-53 RNG streams · EXT-54 A02+ equipment gates · EXT-55 Smart Loot algorithm · EXT-56 Drops here · EXT-57 currency per area · EXT-58 Skill Book and fragment rates · EXT-59 economy model and enhancement tier factors.
