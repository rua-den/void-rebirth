# MVP acceptance and integration

Use this checklist for a candidate that is going to `main`. The individual feature specifications remain the source for detailed acceptance criteria. Record the exact executable revision and evidence for each row. Current approved rules are in the [delegated decisions](decisions/DELEGATED-2026-12-13.md).

## Consolidation scope

The local candidate is `codex/mvp-integration`. It combines the foundation, combat and wave work, world and farm flow, progression and save recovery, normal MVP HUD, and the shared Godot rig with its combat event feed. The standalone progression scenario is included for repeatable acceptance testing. Selected UI and save fixes were cherry-picked from their worktrees. The temporary alternate art atlas was superseded by the approved Stickerman direction. Main and the remote are outside this local commit handoff.

## Acceptance checklist

| Area | What must be demonstrated | Existing evidence and remaining work |
|---|---|---|
| F00–F01 · Launch and shared contracts | Pinned import, positive and negative runner controls, normal game launch, and target Windows rendered smoke. Run from a fresh copy with isolated saves. | Foundation and contract evidence exists. Rerun the complete regression suite and both launch checks on the combined revision. |
| F02–F07 · Combat rules | Target selection and movement stay deterministic in fixtures. Warrior pursues and attacks in melee. Mage holds center and casts at range. Waves advance once, wave 30 contains the boss, death stops the fight, Retry restarts the same wave, and the Warden visibly enrages. | Combat and wave tests cover the shared mechanics. The debug-strength 30-wave scenario verifies scheduling. Normal progression and visual readability have separate checks below. |
| F08–F09 · Area selection and farm | Clear conquest, unlock the Coming Soon area once, and transition to fixed-difficulty farm in the cleared area. Verify Stop, retry after death, and reopening from a saved conquest. | Domain and short farm-cycle tests exist. Run the complete unlock-to-farm-to-reload path and the sustained farm check. |
| F10–F12 · Progression and equipment | First kill gives starter loot, kills award EXP, and the player can equip, swap, unequip, and confirm discard. Full inventory rejects loot while awarding EXP. HP and stats reconcile in the correct step. | Domain and integrated facade tests exist. Confirm live controls, visible rewards and equipment feedback in the normal game. |
| F13 · Persistence and recovery | Use separate Warrior and Mage saves. Verify new profile, checkpoints, quit/reload, same-wave resume, invalid primary and valid backup, future version, and interrupted writes. Rewards, unlocks, and attempt identity stay consistent in each recovered snapshot. | Codec, store and facade regressions cover recovery and selected interruptions. Complete the runtime crash points across death, reward, unlock and checkpoint in [F15-AC04](features/F15-vertical-slice.md#acceptance-criteria). |
| F14 · HUD and articulated Stickerman | Open the normal menu and exercise class selection, arena, inventory, Pause, Retry, Leave, and Stop at default 1920 × 1080. Warrior and Mage use the same joint rig with distinct gear, about 90–105 visible body pixels in the neutral pose, and recognizable Idle, Run, Attack and Cast in play. Dash is available in the rig preview. | Settings, launch and action-feedback checks exist. Record a rendered session and owner observations on the combined build. Verify that health bars, actor poses, and the inventory remain readable. [Rig and framing](GAME_DESIGN.md#stickerman-rig-and-framing) |
| F15 · Normal 30-wave loop | Use each standard class with ordinary drops and the approved equipment strategy. Record levels, loot, deaths, retries, terminal outcomes, one unlock and the farm transition. Cover simultaneous death and late events in the combined runtime. | Seed 1 exposed two progression blockers. Warrior reached wave 30 and Mage reached wave 18. Both reached the five-failure retry limit at their blocking wave. Diagnose those encounters, rerun seed 1, then verify the remaining seeds. |
| F15 · First-session playtest | On the candidate, observe whether players can distinguish the classes, tell which attack they saw, explain a death, equip a useful item, retry, and recognize the area placeholder. | Manual participant observations are pending. Record their inputs and outcomes, including the cause of any unclear death or rejected action. |
| F16 · Balance and target-device performance | Run the [D08 matrix](decisions/DELEGATED-2026-12-13.md#tuning-clause-important-so-agents-do-not-stop) for seeds 1–5, including early-wave retry limits, the gearless boss control and simulated duration. On target Windows, record frame timing, hitches, sustained farm retention, and save latency under the approved load. | Full seed matrix, gearless control, and measured target-device workload are pending. Fix the seed-1 progression blockers first. Agree representative/worst workloads and sample duration before assigning a performance verdict. |

## Reproduce the normal combat baseline

After bootstrap setup and import, run the [normal progression scenario](../tests/scenarios/F15/test_canonical_bot.gd) separately from the supervised regression suites. It uses its own save directory and ordinary class stats, drops, and equipment. Allow at least three minutes for the two seed-1 cases on the current target laptop.

```powershell
.tools\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/scenarios/F15/test_canonical_bot.gd -gexit
```

The initial run at `6dda40b` exited 1 after approximately 168 seconds. Warrior reached wave 30 at level 24 in 52,741 simulation steps. Mage reached wave 18 at level 19 in 44,738 steps. Both used ordinary equipment and reached five failures at the blocking wave. Repeat this observation after tuning and extend it to the rest of the D08 matrix.

## Evidence for a merge

1. Record the destination `main` SHA and candidate SHA. List the included changes and any superseded work. Run `git diff --check` on the candidate against `main`.
2. Run `python tools/bootstrap/check.py` on the candidate and preserve its `result.json`. Run the target Windows rendered check and attach the in-game capture and observations for the normal game, including the shared player rig.
3. Run the normal 30-wave progression scenario separately from the debug fixture. Preserve per-class and per-seed results. Record incomplete cases as FAIL, BLOCKED or NOT_RUN as applicable.
4. Pair the test outputs with the independent review of the same executable revision. Record any remaining must-fix findings and the owner observations required by the feature criteria. Use [the review handoff](REVIEW_HANDOFF.md) for the exact evidence fields.
5. Advance `main` after the required merge checks pass. Verify the destination SHA on GitHub. Record the MVP acceptance verdict separately from the Git operation.

## Work still needed

1. Capture both playable classes with the integrated rig at 1080p. Check Run, melee Attack, Mage Cast, hit readability, and the menu and inventory after Stop or Retry.
2. Trace enemy damage, player uptime, gear and HP going into Mage wave 18 and Warrior wave 30. Adjust approved fixture values if appropriate, then rerun the canonical matrix.
3. Execute the lifecycle crash matrix, a sustained conquest-to-farm session with save/reload, and the manual first-session playtest.
4. Measure the representative and approved worst-case rendered workloads on the target laptop and compare them against the approved budgets.
