# D08 temporary tuning proposal

Base `0498c3fe1cb12b48fe3395eddfebec038385beb2`. The changed tables carry
`fixture-v2-d08-candidate-2026-12-13`. The integrated candidate requires the
full five-seed matrix and independent verification before this proposal can
close the D08 gate.

## What the traces showed

On the unmodified build, fresh seed-1 runs ended after five failures at the
blocking wave. Warrior reached wave 30 at level 24 (52,741 ticks) and Mage
reached wave 18 at level 19 (44,738 ticks). A fresh retry from a copy of each
saved profile reproduced the failure:

| Encounter | Starting HP | Formula damage received | Result |
| --- | ---: | --- | --- |
| Warrior wave 30 | 750 | 495 Warden, 333 grunts, 1 swarmer | Died at tick 1,000. Warden had 756 HP after 23 player hits. |
| Mage wave 18 | 520 | 286 brutes, 248 grunts, 36 swarmers | Died at tick 1,379 with seven enemies left. Brutes required two shots. |

An intermediate adjustment (2,100 Warden HP, 90-tick grunt interval,
150-tick brute interval) cleared both captured retries. A fresh seed-1 GUT
run on that adjustment cleared Warrior in 45,834 ticks but Mage still
failed at wave 18 at level 17. Fewer prior retries yielded less EXP, so
the captured level-19 retry was insufficient as a readiness check.

## Proposed fixture values

| Fixture number | Original | Proposed |
| --- | ---: | ---: |
| Hollow Warden HP | 3,000 | 2,100 |
| Mage regeneration per 60 ticks | 3 | 52 |

The boss HP change shortens the period during which the Warrior is engaged
with the Warden and takes escort damage. The Mage regeneration change
offsets cumulative attrition in densely populated later waves. The existing
phase-5 regeneration call reads the amount from the combat fixture table.
Warrior regeneration stays at four HP per 60 ticks. Actor stats, enemy
attack cadence, targets, movement, enrage, wave schedules and reward rules
otherwise retain their existing behavior.

A higher enemy attack interval proposal was rejected. Although it passed
the focused checks, full bootstrap reported two F04 failures: the single
grunt and the capped multi-enemy workload both left a passive Warrior
dummy alive when the scenarios required its death. The proposed fixture
restores every original enemy attack interval and retains both F04 tests
as written. Increasing only Mage per-level growth also failed the
shortened wave-25 and wave-29 probes.

The proposed Mage regeneration cleared four synthetic late-wave probes
seeded from a copy of the same tier-2 profile. Each began at full HP with
seed 1 and a fresh reservation after attempt 20.

| Wave | Mage level | Minimum HP before a step | Probe result |
| ---: | ---: | ---: | --- |
| 18 | 17 | 437 | Cleared in 2,063 ticks |
| 25 | 21 | 148 | Cleared in 2,667 ticks |
| 29 | 23 | 279 | Cleared in 3,149 ticks |
| 30 | 23 | 302 | Cleared and reached farm in 1,081 ticks |

These profiles isolate encounters. Fresh normal progression, retry
limits, sustained farm, play feel and target-device performance remain
separate acceptance checks.

## Developer checks

On Linux x86_64 with checksum-pinned Godot 4.7.2 Standard and GUT 9.7.1,
the focused F02 stat calculator, F04 combat session and spawn-cap
scenario, F07 conquest director and F14 presentation boundary tests
passed (38/38). In the separate level-10 gearless boss test, both
classes correctly died on all five seeds. Both runs exited 0 with
isolated save directories.
