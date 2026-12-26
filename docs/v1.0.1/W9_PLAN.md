# Wave 9 · Rank I weapons, capstones and class balance

Baseline [W8 main](https://github.com/rua-den/void-rebirth/commit/2da1a24b4d859ab909286e6f5a1072b812838985). The owner authorized planning, development, testing, independent review and integration in that order. Push this plan before development. This is a proposal and recovery point, not evidence of a playable build. Follow [D20, D74 and D80](DECISIONS.md), the [shared combat rules](REUSE_ARCHITECTURE_LOCK.md), [skill designs](continuous-loop/SKILLS_AND_WEAPONS.md) and the [W8 route](W8_PLAYTEST.md). The proposed W9 adjustments below are tuning choices, not new owner locks.

## What a player can do

Keep the five starters and existing saves. After promotion, obtain class-eligible weapons from the existing rewarded campaign, compare them in the Pack, equip, cast manually or automatically, stash, swap back and reload. Keep the two class slots separate from the weapon active. At the end of the current campaign, buy one transformative upgrade per profession on the tree. No new destination, class, cap increase, reset, paywall, public release or art experiment.

## 1 · Weapons and drops

Use the three families scheduled after Area 04. Start from the design timings below in simulation ticks at 60 Hz. Coefficients are physical basis points per contact before defense. Preserve the existing class resource, critical hit and mastery accounting paths.

| Class and family | Normal | Weapon active |
|---|---|---|
| Warrior · Saber · STR | 70° cone, reach 45, up to 3, 9000 at 14, end 33 | Crescent Slash, 120° cone, reach 60, up to 5, 15000 at 14, end 36, cooldown 240 |
| Warrior · Hammer · STR | Reach 40, one impact 16000 at 22, end 48 | Ground Slam, radius 70, up to 6, 17000 and 18-tick stun at 20, end 44, cooldown 300 |
| Brawler · Claws · AGI | Reach 32, 3500 on ticks 6, 12 and 18, end 30 | Pounce toward a legal enemy within 120, bounded movement then single contact 20000 at 14, end 34, cooldown 300 |

Use exact IDs `saber`, `hammer`, `claws`. Keep the original trial list and Base eligibility unchanged. Define Rank I support once and use it in loadout validation, gameplay, progression, previews and saved gear. Keep fixed starter IDs and all prior item IDs. No silent Sword or Gloves fallback. Use the existing weapon budget in Areas 04–06, keeping class eligibility, slot odds, quality and first-clear idempotence. Retain Rust Tier II through wave 9 and Tier III from wave 10 including Farm, with the level 55 equip gate for Tier III. Exercise equipped and stashed gear across cold reload. Bind the registered Tier II and Tier III looks, icons and distinct action cues. Preserve stock fallback for genuinely unknown IDs.

## 2 · Five reachable capstones

One existing row-four ID per class ships first. Others stay visibly locked. The design draft placed row four at 65. Propose 60 for these five to give the current level 60 band a payoff. Retain Rank I, 10 SP spent in the same branch, a learned target, one rank and 3 SP. A capstone modifies its existing target when learned. Never grant another slot, duplicate a cast or mutate the shared catalog. Start with the following effects and record measured changes.

| ID | Target and behavior |
|---|---|
| `warrior_maelstrom` | Whirl gains impacts at 40 and 50, radius 110, ends at 62 |
| `archer_storm_of_arrows` | Rain of Arrows gains three impacts, preserves at least its live 108-unit radius and finishes after the last hit |
| `wizard_meteor` | Fireball expands to radius 100 with a stronger impact and 120 additional cooldown ticks. Start at 1.5 times direct damage and preserve Burn rules |
| `brawler_thousand_fists` | Hundred Fists reaches 18 impacts at six-tick spacing, finishing after tick 108, with stun on the final contact only |
| `assassin_lotus_bloom` | Death Lotus gains impacts at 50 and 60, radius 110, ends after the sixth hit |

**Books and saves.** D74 requires v5 before learning. Keep old saves readable without rewriting on read or touching the backup until the normal successful write. Reject malformed, duplicate, cross-class, unavailable or unearned entries. Use one character-bound Skill Book credit on the first Gearwright clear, also for prior legitimate clears. A single guaranteed credit covers the one available capstone per class. Later clears, rematches and Farm neither increase nor restore this credit. Derive ownership from durable progress and known capstones to prevent rerolls and duplicate grants. Merchant fragments, trading and random books belong to a wider economy. Require one book only on first learning. Persist knowledge separately from learned ranks. A menu respec costs the existing 50 × level gold, refunds spent SP, removes the upgrade and retains knowledge. Relearning costs 3 SP after prerequisites and never a second book. Save failure, stale command or retry must leave a consistent profile. Show the missing requirement and actual upgrade in the menu.

## 3 · Measure before adjusting class power

The [W8 matrix](https://github.com/rua-den/void-rebirth/pull/16#issuecomment-8071972890) showed strong single-target timing differences at level 60. On seeds 11 and 23 Wizard reached roughly 84 seconds against Gearwright, Warrior 102–104, Brawler 106–108, Archer 165–166 and Assassin 169–170. At level 50 Wizard also finished with little health. These are paired build observations, not population win rates. Check missed casts, overkill, reach, target uptime and resource starvation before changing damage.

- Repeat paired W8 controls with the same seed, gear, allocation and loadout. Record failures, wave reached, kills, boss time and remaining HP separately. Compare all five professions on Rust at 50 and 60, seeds 11 and 23. Keep a baseline without capstones.
- Compare the three new weapons against their starter-family counterpart at equivalent gear. Account explicitly for AGI versus STR. Verify auto and manual use, charge bounds and guards against duplicate mastery hits or on-hit inflation. Ensure Saber cannot splash back onto an already hit target.
- Compare each target before and after its upgrade in a legal post-clear build. Measure cadence, actual contacts and crowd coverage as well as boss outcomes. Prefer narrow changes to underperforming actions over a global Wizard nerf. Retain a change only with an observable benefit and no new unreachable fight or stalled wave. Publish final values, unresolved balance gaps and test conditions.

## Delivery and recovery

1. The coordinator owns the W9 integration branch, manifest, presentation, measurements and PR. Push this plan first and verify the fetched tree. Assign isolated Sol worktrees from that commit. Freeze shared paths with one writer per file.
2. Sol combat owns weapon action definitions, delivery, reach, stat scaling, AI and mastery tests. Sol items owns templates, reward pools, eligibility, inventory and equipment transaction wiring. Sol skills owns skill catalog, skill compiler, transactions, book and save version handling, class tuning and their tests. Combat owns the shared simulation host, items owns the profile runtime, skills owns the save codec and the coordinator owns all presentation. Route edits through those owners. Integrate family and gear contracts before capstone validation.
3. Push scoped checkpoints with unfinished work and evidence references. Exclude local saves, imported caches and unrelated work. Resume by fetching the active PR and main, comparing actual trees and continuing the earliest incomplete check. No forced updates or branch cleanup.
4. Test real rewards and menu-to-run paths, class lockouts, rank gates, invalid IDs, full Pack, old saves, reload, failed writes, respec and retry. Exercise positive and negative cases in pinned Godot/GUT. Render stock gameplay and UI at 720p and 1080p. Distinguish staged visuals, automated combat outcomes and physical hardware qualification.
5. Require independent Tester PASS, Reviewer GO and green full PR automation on the same head. Recheck after changes. Merge the reviewed head, verify both parents and the resulting tree, then verify all main CI shards. Record SHA, commands, exits, proof and unrun checks. Keep release separate.
