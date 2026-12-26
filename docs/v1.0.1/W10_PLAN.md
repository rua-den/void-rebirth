# Wave 10 · Build choices in Rust Labyrinth

Base [main ccb05a20](https://github.com/rua-den/void-rebirth/commit/ccb05a20ad2cc8792d5e3db8d254354eefc358b3). The owner authorized planning first, Sol development, independent testing and review, then integration. This plan proposes tuning. Results belong in the PR. Follow [the decision lock](DECISIONS.md), [shared combat architecture](REUSE_ARCHITECTURE_LOCK.md), [skill designs](continuous-loop/SKILLS_AND_WEAPONS.md) and [the W9 baseline](W9_PLAN.md).

The player should be able to choose between sustained damage, a condition they can set up, and a short burst during Gearwright's vulnerability. Keep the two active slots, existing SP gates, family synergy, menu respec, first-clear credit and v5 save format. Use the existing reserved skill IDs. No new area, book, currency, input mode or progression gate.

## 1 · Give each class another build

Activate five ordinary row-two passives at their catalog gates. They cost SP, need no slot, work with any legal weapon and stop on respec. Values are basis points at ranks 1 through 5.

| Skill | Condition and benefit | Values |
|---|---|---|
| Warrior · Bloodlust | Attack speed per complete 10% missing HP, capped at ten steps. Healing drops steps. | 100 / 125 / 150 / 175 / 200 |
| Archer · Eagle Eye | Damage to a target at least 150 units away | 600 / 700 / 800 / 900 / 1000 |
| Wizard · Attunement | Damage against a Slowed or Burning target. Both together give one bonus. | 600 / 700 / 800 / 900 / 1000 |
| Brawler · Predator | Damage against a target at or below 50% HP | 500 / 600 / 700 / 800 / 1000 |
| Assassin · Reaper's Edge | Damage against a target at or below 30% HP | 600 / 700 / 800 / 900 / 1000 |

Use one typed condition evaluator. Sample authoritative pre-hit state per direct target and impact, before that hit adds a status. Apply once to eligible player normal, weapon and class contacts through the shared damage path. No secondary splash, DoT, reflected or zone-pulse recursion. Bloodlust contributes speed once before a new action, never retimes one already running. Preserve D65 rounding, caps and source identity. Show current and next conditions in the Skill Build view.

Activate Archer's row-three **Scatter Bolts** as a close alternative to Volley and Rain. Use the D81 instant cone, 60°, range 220, up to seven distinct victims at tick 16, end 40, cooldown 720, cost 45 Focus. Each victim takes one 8000 / 8800 / 9600 / 10400 / 11200 coefficient hit. The seven bolts are visual. No sevenfold boss overlap or new projectile authority. Existing Slingshot remains viable and unsupported equipment stays unavailable.

## 2 · Archer under pressure

W9's level 60 Archer took 158.70 and 153.55 seconds in paired Rust boss samples. Rain cast just once in each capstone rematch. Preserve D46–47 Focus generation, projectile qualification, 50% hit loss and capacity. First compare Trap at 24 Focus versus 35 and Rain at 30 versus 50. Keep Volley at 18. Treat these as candidates. Retain changes only with actual improvements to availability or outcomes, no early-game runaway and no new stalled route. Measure the standard Hunter separately from a legal Ranger/Eagle Eye build, Scatter Bolts and an upgraded Rain rematch. Keep the same allocation and loadout within each comparison. Report casts, landed contacts, boss time and deaths. A shorter time after a death is no gain.

## 3 · Decisions inside Rust

- Add two Rust-only elite variants through the ordinary seeded promotion path. Suggested profiles are a fast but less protected pursuer and a slow damage specialist vulnerable to control. Give each a distinct shape, name and readable motion using existing art and stat channels. Preserve promotion odds, draw count, cap, reward multipliers, earlier areas, boss and scripted-add exclusions. Keep enemy warning floors. Test both variants with forced deterministic fixtures and a natural seed.
- Dismantling a Gearwright-deployed turret earns one visible opportunity. Bank a single nonstacking bonus for the next actual Overheat release, then extend that Exposed window from 150 to 210 ticks at the same 1.30 multiplier. Keep the ordinary 150 ticks without a qualifying kill, including on a missed release. Use actual owned deaths, exclude ordinary turrets and despawns. Clear pending credit on teardown and restart. Never mutate the shared boss definition. Preserve phase triggers, turret cap, damage lockout and existing rewards. Show a ready cue and the effective remaining window, both distinguishable without color. No new mandatory target or manual-only route.

## Ownership and verification

1. Publish this file before dispatch. The skills Sol owns skill and combat catalogs, skill compiler, transactions, availability and Scatter Bolts, Archer costs and tests. Freeze the typed condition fields, rank values and compiled handoff with the passive developer first.
2. The combat Sol owns conditional evaluation, runtime binding, host, shared damage and attack-speed seams and their tests. No per-class combat loops. The encounter Sol owns elite promotion and definitions, boss driver and content, encounter tests and detached cue facts. Route shared host edits through combat.
3. The coordinator owns presentation, gameplay cues and skill effects, suite registration, measurement probes and integration. Use isolated worktrees, pinned Godot 4.8 and GUT 9.7.1, isolated user data and one writer per path. Push recoverable checkpoints to the same integration branch. Preserve unrelated work.

Test exact thresholds on both sides, multiple targets, refresh and expiry, simultaneous statuses, healing, idle and manual casting, insufficient Focus, slot order, respec, reload and stale commands. Verify both boss windows, reset, duplicate deaths, scripted add rewards and absence of attacks during the entire effective window. Render stock gameplay and the updated skill screen at 1280×720 and 1920×1080. Record staged and natural evidence separately.

Compare Rust seeds 11 and 23 across all five standard classes at levels 50 and 60 against W9, including wave reached, kills, terminal HP before Farm, boss time, attack windows, loot errors and timeouts. Include targeted builds above. Report remaining gaps and all unrun checks. Require independent Tester PASS, Reviewer GO with no mandatory issue, and all PR CI shards green at one unchanged SHA. After any fix repeat the gates. Check main ancestry, merge tree and main CI. No public release or physical-device qualification is implied.
