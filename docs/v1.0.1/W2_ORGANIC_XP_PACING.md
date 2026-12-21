# W2 organic XP pacing: evidence and acceptance

**Exact pacing baseline `9bbb8a4be7a703df4308006f8cc7b64d8517148a` / tree `12d06f8dfe781c4efcbb8919cee72c703fdc969e` (then owner F5). Organic Wave 1 and +3 XP observed; Wave 10, organic first Warden, matched 1×/4× Farm and elapsed Start→Lv30 remain unmeasured.** [V101-D39](https://github.com/rua-den/void-rebirth/blob/9bbb8a4be7a703df4308006f8cc7b64d8517148a/docs/v1.0.1/DECISIONS.md#L45) is a 2–3h Lv30 balance target, not a guarantee or a specified speed setting. This supplementary audit changes no gate, trial rate or playtest behavior. The earlier [4dba arithmetic packet](https://github.com/rua-den/void-rebirth/blob/3e34e5f76d1c5fca2615ccb05759d6c5b269c426/docs/v1.0.1/W2_ORGANIC_XP_PACING.md) remains historical; its explicit flag instruction is no longer the baseline at current F5.

## What was actually seen

| Evidence | What it proves | What it does not prove |
| --- | --- | --- |
| [Organic Wave 1 on 9bbb, Linux Xvfb (1080p), artifact 17199381696](https://github.com/rua-den/void-rebirth/actions/runs/50235488373/artifacts/17199381696) | Exact no-user-args W2, fresh Base Lv1, authored enemy schedule, 1× ordinary clock, equipped Sling from the actual menu with one real Active press. Sanitized positive lethal receipts at ticks **152, 215, 251**. The original HUD, decoded frames **140/200/255/285** (0-based), shows XP **0 → 1 → 2 → 3 / 24**, hostiles **3 → 2 → 1 → Wave 01 Intermission**, Lv1 and 220/220 HP. | Fixed-60 MovieMaker gives authoritative logical ticks and view frames, **not real Start→clear seconds**. R01 hook changes presentation only; this is not AFK-only play, native Windows, later-wave evidence or a 4× comparison. The organically assigned world seed is not retained in these sanitized rows; no seed is invented. |
| [G6 periodic-checkpoint receipt 17202773029](https://github.com/rua-den/void-rebirth/actions/runs/50243253283/artifacts/17202773029) | Exact 9bbb fresh Base Lv1 seed **123**, real ordinary first Grunt kill and **+100 x100 = +1 XP**, in real-wall Linux 1×/4× checkpoint tests. | The controlled setup deliberately stretched spawn cadence **20→15,000 ticks** to keep subsequent enemies pending. Neither its elapsed durations nor its population can stand in for an organic Wave 1. |
| [Rank I acceptance fixture source](https://github.com/rua-den/void-rebirth/blob/9bbb8a4be7a703df4308006f8cc7b64d8517148a/tests/integration/V101_W2_BASE/test_w2_reward_rank1_f5.gd#L183-L208) | A deliberately seeded **Lv30, seed 2, Wave 30 frontier, 12,500 XP x100 already reserved** case uses a real full-health Warden for Rank I. | It is not an organically reached Wave 30, Lv1→30 timeline, or substitute for D39. |

First-row reproducibility: proof overlay `a3eec2171101d1fb786a2b9f1e123b3a71d70515` on exact 9bbb; official Godot 4.7.2. Verified ZIP SHA-256 `2336cdef5510505a5255c318397b18d7d08eb781e93d8ee7f79ead13fd98ef6f`; full 292-frame no-audio MP4 `72332c08a19844de6b3d8227278a35a2a10569530f9c1c7d55b3fc56ff042d51`. Compare exact `receipts.ndjson` lethal rows and original HUD, not the reel duration. This existing receipt was reused; no new Wave 1 capture was required.

## Authored progression and route math (not observations)

The typed W2 composer uses the V101 trial table: **1 / 1.5 / 4 XP** for a grunt/swarmer, brute and Warden respectively; no wave multiplier. Currency, loot and Mastery are separate. Costs for leaving level `L` are `15 + 8L + L²` XP: Lv1→30 takes **12,470 character XP** (1,247,000 x100 units), with reserve starting only at cap. Do not use the other V1 fixture with 6/3/20/500 rates.

| Authored checkpoint, no retries or lost rewards | XP x100 | Cumulative Base result |
| --- | ---: | --- |
| Wave 1 full clear | 300 | **Lv1 +3 XP** (also observed above) |
| Wave 10 full clear | 7,550 | Lv3 +16.5 XP |
| Wave 29 full clear | 56,900 | Lv8 +100 XP |
| Organic first Warden defeated | 57,300–58,300 | Lv8 +104–114 XP |
| One complete Wave 20 Farm cycle | +2,650 | 13 grunts + 9 swarmers + 3 brutes |
| Five complete Farm cycles | +13,250 | Before cap, with no rejected rewards or interrupted cycles |

The Warden wave schedules a Warden, up to six grunt escorts and four enrage swarmers; only actual deaths before cleanup earn their reward. The first full campaign is therefore at most **4.68% of the Lv30 XP threshold**. Wave 30 is not a proxy for Level 30. Area 01 is the only playable zone at this pin. Farm becomes available after genuine Conquest completion (automatic Wave 20 Farm, or official Farm menu when the cleared frontier persisted). A retry after natural death and a normal Return→reopen are legitimate; report their extra XP and elapsed time, not deliberate failed-wave looping or edited frontier/XP. The clean Warden→Farm route has **11,887–11,897 XP** left, reaching Lv30 during Farm cycle **449** if all rewards settle. This is not a claim the current starter/loadout can actually clear the Warden or sustain that grind.

Recompute the integer arithmetic independently:

```python
from fractions import Fraction

def mobs(w):
    return 3 + w//2, (w-2)//2 if w >= 4 else 0, 1 + (w-8)//5 if w >= 8 else 0

def xp(w):
    g, s, b = mobs(w)
    return 100*g + 100*s + 150*b

to30 = 100 * sum(15 + 8*l + l*l for l in range(1, 30))
wave1, wave10 = xp(1), sum(xp(w) for w in range(1, 11))
wave29 = sum(xp(w) for w in range(1, 30))
boss_low, boss_high = wave29 + 400, wave29 + 400 + 6*100 + 4*100
farm = xp(20)
ceil = lambda n, d: (n + d - 1) // d
assert (to30, wave1, wave10, wave29, boss_low, boss_high, farm) == (
    1_247_000, 300, 7_550, 56_900, 57_300, 58_300, 2_650)
assert tuple(ceil(to30-v, farm) for v in (boss_low, boss_high)) == (449, 449)
ordinary_gaps = sum((sum(mobs(w))-1)*20 + 120 for w in range(1, 30))
# Give all optional boss-wave XP zero extra time. For the last partial
# farm cycle, favor the three brutes first, then 1-XP enemies.
left_after_448 = to30 - boss_high - 448*farm
last_gap_count = 3 + ceil(left_after_448 - 3*150, 100) - 1
floor = ordinary_gaps + 180 + 448*((sum(mobs(20))-1)*20+120) + last_gap_count*20
assert (ordinary_gaps, last_gap_count, floor) == (13_680, 13, 282_920)
print(float(Fraction(floor, 60*60)), float(Fraction(floor, 60*60*4)))
```

| Clock choice | Cadence-only optimistic floor for this route | Measured Start→Lv30 |
| --- | ---: | --- |
| 1×, ideal 60 steps/s | **78.5889 min** | Not measured |
| 4×, ideal sustained 240 steps/s | **19.6472 min** | Not measured |

These floors count spawn gaps and mandatory waits, ignore practical movement, combat, enemy cap, retries, UI/checkpoint I/O and throughput, and optimistically give optional Warden XP no extra time. No speed button guarantees a delivered steps/s; the capped frame accumulator can shed whole pending steps, and minimize/pause affects wall time. Dividing an observed 1× route by four is not an observed 4× route.

## Bounded Wave 10 hosting attempts: HOLD, stopped

Both one-shot attempts used the same stock no-user-args Linux 1× Sword baseline `9bbb8a4`; neither measured the separately active owner F5 `9fb66ec`. The original [run 50252196029](https://github.com/rua-den/void-rebirth/actions/runs/50252196029) returned only [sanitized HOLD 17205783099](https://github.com/rua-den/void-rebirth/actions/runs/50252196029/artifacts/17205783099), `launcher_validation_failed`; its exact subordinate error was not published.

The corrected editor-preflight isolation pinned `d76d176f1047a85542de5156b909bde0b7383922` (tree `fe61abb2d4ec3ef51fa7e675f4f07124b38036d3`). The authorized, distinct [run 50253666233](https://github.com/rua-den/void-rebirth/actions/runs/50253666233) used workflow head `ee0e4e1ba567cd2cae4881dddbbcc0863bf843b2`, attempt 1. Exact [artifact 17207496765](https://github.com/rua-den/void-rebirth/actions/runs/50253666233/artifacts/17207496765) contains only `hold.json` (ZIP SHA-256 `7179bbeddddad93fe15c7ef79c213ef24c53daf4844d58bdbc112cea54e749aa`). The actual code was **`window_or_profile`**: [after constructing and adding the configured Main](https://github.com/rua-den/void-rebirth/blob/d76d176f1047a85542de5156b909bde0b7383922/docs/v1.0.1/organic-w10/run_stock_w10.gd#L83-L107), the bounded observer could not jointly establish the live game, ready profile, valid focused window and expected store. This is a combined pre-Pack/Start check; no finer cause was observed. The 14-second runner step includes setup and is not gameplay time. No Start, Wave 10 receipt, screenshots, pacing measurement, native result or D39 outcome. Stop; no third hosted run or tuning is authorized.

## Future measurement contract (unexecuted)

The [observer source](https://github.com/rua-den/void-rebirth/tree/6400060847f23e35a117a94d826a378a16931465/docs/v1.0.1/organic-w10) is archived with the original evidence. A new foreground pacing trial needs separate approval.

1. **One genuine campaign:** exact 9bbb, configured Main with **no user args** (not a historical fixture), unedited isolated QA save namespace, fresh Base Lv1/0 XP and frontier 1. Record non-owner QA seed and attempt number from the freshly committed character, hardware/renderer, resolution, starter, permitted equipment/Active policy. Start a monotonic real stopwatch when Start Run is accepted. Keep stock pacing, a foreground window and ordinary elapsed wall time including normal menus/gear/retry waits; record disruptions rather than silently discarding them. Capture the Wave 10 reward/frontier and the real Warden death/persisted Conquest clear before entering Farm; report extra earned XP from retries explicitly. If the Warden does not fall, record the exact failure and stop condition, not assumed Farm pacing.
2. **Comparable short 1×/4× sample:** only after an organic Warden, close cleanly, make two byte-identical copies of that disposable naturally earned namespace into separate QA roots without modifying save bytes; record source + copy digests, same seed/attempt semantics, loadout and no combat-button change in sample. Choose the actual in-game 1× or 4× button. After one warm-up Farm cycle, record five uninterrupted full cycles **cycle 2 start→cycle 7 start**, monotonic elapsed and actual delivered steps/s via stock `[PERF]` / `[PERF_WORK]`, XP x100 start/end, actual deaths/interruptions. Expected clean delta is **13,250 x100** each. Use `campaign_wall + remaining_xp / measured_farm_xp_per_second` only as a **conditional** estimate for the observed loadout/speed segment, not a D39 pass; gear, level, mastery and enemy clear rates change. An illustrative 20-minute campaign would need roughly 13.4–21.4 real seconds per full Farm cycle on average to finish in 2–3h.
3. **Actual D39 wall result:** at the chosen reported speed continue one fresh Start→first actual Lv30, or explicitly record **>3h while still below Lv30** as that sampled route missing the target. To compare two complete speeds as measured, pair **byte-identical naturally initialized Lv1 pre-start** QA copies, change only the chosen HUD speed, and run both independently to endpoint; a post-Warden five-cycle pair does not retroactively measure the two campaign legs. Use physical Windows when claiming Windows pacing; a Linux result covers only that measured setup. Save only sanitized checkpoints/hashes/log excerpts/selected proof clips, not profile contents or owner data.

Capture rows: `build/tree, host/renderer, resolution, seed/attempt, HUD speed, wave/cycle, monotonic elapsed, delivered steps/s, XP x100/Lv, loadout, retry/menu notes`. Reconstruct cumulative XP as prior level thresholds plus within-level XP; reserve after Lv30 is a separate amount. No balance retune is proposed.

## Exact source anchors

- [Current no-args/compat alias policy](https://github.com/rua-den/void-rebirth/blob/9bbb8a4be7a703df4308006f8cc7b64d8517148a/game/application/composition/v101_w2_playtest_policy.gd#L64-L87), [product composer only](https://github.com/rua-den/void-rebirth/blob/9bbb8a4be7a703df4308006f8cc7b64d8517148a/game/presentation/mvp/mvp_main.gd#L127-L141); `mvp_game.gd:158–170` initializes a stock unseeded runtime using its RNG, `:359–377,942–953` preserves attempt seed flow.
- `mvp_game.gd:93–103,1018–1035,1160–1175` binds XP and publishes progression/frontier; [trial table](https://github.com/rua-den/void-rebirth/blob/9bbb8a4be7a703df4308006f8cc7b64d8517148a/game/content/progression/exp_fixture_data.gd#L35-L48) and `game/domain/progression/leveling/leveling_table.gd:41–46`.
- [Wave counts and timers](https://github.com/rua-den/void-rebirth/blob/9bbb8a4be7a703df4308006f8cc7b64d8517148a/game/content/waves/wave_fixture.gd#L6-L26), `wave_schedule.gd:21–39`, `conquest_director.gd:189–225,259–280`, `conquest_run.gd:83–102,121–129`, `arena_definition.gd:14–21`, `spawn_service.gd:238–274`, and `farm_entry_policy.gd:8–20`.
- `fixed_step_accumulator.gd:3–10,45–57`, `simulation_clock_adapter.gd:87–100,126–141`, and `playtest_performance_sampler.gd:64–89` distinguish real frames/windows from delivered simulation steps.
