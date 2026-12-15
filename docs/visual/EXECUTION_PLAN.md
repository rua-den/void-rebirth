# Visual overhaul execution contract and dependency plan

**Current status (2026-12-15):** Original G0/G1 and W0–W5 plan below is historical, not an active dispatch queue. V1 Foundation merged at `3399c3c8bf93ce489fe6d6a9b82e488f4b9c0158`. [Visual status](../VISUAL_UX_OVERHAUL.md) tracks implemented features; [presentation bridge](PRESENTATION_BRIDGE.md) describes existing interfaces; [roadmap](../ROADMAP.md) governs new approved slices. Do not repeat G1 or completed waves. Preserve original acceptance criteria, shared-file ownership and evidence rules. Old DRAFT/baseline statements apply to original scope; native qualification is separate in [acceptance ledger](../MVP_ACCEPTANCE.md).

Status: **DRAFT**; reviewed base `a4de372f257a4d0a5f0f29756074bacb64e8ca4f`. Governed by [canonical handoff](../REVIEW_HANDOFF.md), [AGENTS](../../AGENTS.md), [delegated rules](../decisions/DELEGATED-2026-12-13.md) and [review findings](REVIEW_REPORT.md). Owner approval required before any implementation. No F status edits.

## G0 and G1 — serialized gates

G0: owner approves review scope, original reference lock, proposed platform/input scope and V00 board. Before coding, capture actual normal-launch baseline at reviewed SHA on Windows (menu, classes, both fights, inventory, world, boss/death, labelled fixtures as needed), preserve isolated save and fixture/seed commands. Record what cannot be reached. Freeze style tokens, camera-safe rectangle, pivot/scale and asset license policy. Existing placeholder guide remains historical until owner approves new art bible.

G1: Orchestrator with F01/F03/F04/F14/F15 custodian freezes a minimal **presentation-only** interface register, version and consumers before parallel dispatch. A shared adapter assignment is a serialized pre-wave integration slice, not permission to change combat. First reuse existing APIs; if necessary propose narrowly approved additive observer signal on MvpGame. Keep old signal for legacy callers until migrated. No edits to SimulationHost/domain/persistence unless independently authorized outside visual scope. If exact applied damage or before-removal positions cannot be obtained from existing resolved results, omit unavailable visuals/number or block criterion rather than modifying rules.

| Interface | Current contract and proposed seam | Owner |
|---|---|---|
| P01 UI model | MvpGame.get_read_model/state_changed; app_state, selected_character_id/class_id, available_characters, level/exp/exp_to_next, area_id/name/areas flags, run_mode/wave/wave_total/farm_cycle/run_phase/tick, player/enemies/boss, inventory/equipment/stats, save_notice/last_message/time_scale/paused. Render unavailable states explicitly; do not use fallback as a playable profile. | V15 adapter; V06–V08,V10,V11 read only |
| P02 command router | select_character, select_area, start_run, retry, leave_run, stop_run, set_paused, set_time_scale, equip, unequip, discard, confirm_discard, cancel_discard, quit/focus checkpoint. Route accepted/queued/rejected action_id and action_completed; preserve confirmation token and pending feedback scope; no writes outside facade. | V15 single router; screen emits intents |
| P03 actor view | SimulationSnapshot(generation,tick,running,actors); CombatantSnapshot actor, team,radius,attack_range,cooldown_ticks,target; ActorRef generation+id. Render-only projection, feet pivot, stable mounts, no authoritative read-back. Cache previous pose/position by producing scope, never use it for mechanics. | V01 rig contract; V15 projection/wiring; V03/V04/V05 read |
| P04 resolved event envelope (proposal) | Consume accepted StepResult SimEvent ATTACK_HIT/ACTOR_DIED in authoritative order, with producing session/generation + character_id + persisted attempt_id, event_id, tick, actor and other_actor refs, event type, formula amount and explicitly tagged applied if available. Copy values, not mutable references. Preserve pre-step/last-known actor positions for fatal removal and final event batch; drop stale session events. Other facade event_published conquest and enemy_reward types remain separate stream; dedupe by stream/scope/id (reward spawn_id if no event_id); don't equate attempt_id with generation or duplicate rewards. | G1/V15 facade bridge; V03,V04,V09,V14 consumers |
| P05 presentation clock | D16 simulation 60 Hz; 1/2/4x supported, pause/focus/minimize/restore governed by adapter. Rendering may interpolate snapshots only; freeze combat poses/FX on pause as proposed, UI responsive, clamp/coalesce purely cosmetic backlog. Never set engine-wide time scale, add timer-driven combat, hitstop or delayed damage. Reset caches on stop, retry, class/profile/session change. | V15 lifecycle; V03,V09,V14 read |
| P06 gear | Committed equipment dict weapon/armor/trinket by template_id and selected character; item_instance_id for command; V02 mapping for display only. Use existing stat read model and immutable catalog, no new stat calculator. | V02 gear map; V10 consumer |

Event sequencing test oracle: snapshot after a tick may lack deceased actors; copy last positions before removal and deliver terminal visuals once even when session stops. Only produce death cues from ACTOR_DIED, not administrative despawn. D15-a hits are instant at phase 3; animation may follow them but no simulated projectile, telegraph window, hitbox or extra damage. Same tick multiple attackers and simultaneous boss/player death must preserve D03 failure and rewards. Formula damage != per-hit applied damage; freeze label before display.

## Dependency DAG and proposed execution waves

All below gated by owner approval and verified prerequisites at exact SHAs. Up to five simultaneous role agents TOTAL, not five developers plus testers; schedule smaller batches when independent verification consumes slots. W1 has six runtime tasks, so split as indicated. G1 is serialized prior to W1. V06 navigation and V02 display interfaces frozen before consumers (no circular dependency).

```mermaid
graph TD
  V00 --> G1
  G1 --> V01
  G1 --> V04
  G1 --> V05
  G1 --> V06
  G1 --> V08
  G1 --> V11
  V01 --> V02
  V01 --> V03
  V01 --> V07
  V06 --> V07
  V03 --> V09
  V02 --> V10
  V09 --> V14
  V01 --> V15
  V02 --> V15
  V03 --> V15
  V04 --> V15
  V05 --> V15
  V06 --> V15
  V07 --> V15
  V08 --> V15
  V09 --> V15
  V10 --> V15
  V11 --> V15
  V14 --> V15
  V00 -. design only .-> V12
  V02 -. design only .-> V13
```

| Wave | Parallel work packages (logical, not staffing guarantee) | Exit gate |
|---|---|---|
| W0 | V00, baseline capture; then G1 serialized | Reference/board owner approval; interface versions, compatibility and baseline evidence frozen. |
| W1a | V01 rig, V04 enemies, V05 arena | feature harnesses and independent test/review; no shared writes |
| W1b | V06 menu, V08 HUD, V11 world | UI contracts and navigation verified; no shared writes |
| W1-D | Optional V12 design-only after V00; consumes one role slot | concept explicitly not implemented |
| W2 | V02 gear, V03 animation, V07 classes | verified rig and menu contract; integrate preview with real gear later |
| W2-D | Optional V13 design-only after V02 | no runtime dependency |
| W3 | V09 FX, V10 inventory | resolved events and gear mapping verified |
| W4 | V14 audio | V09 event mapping verified |
| W5 | V15 serial normal-launch integration and independent QA | same-SHA review+test, owner visual sign-off, F15/F16 blockers not waived |

V09 uses V04 event interface but not enemy art implementation for authoring; combined verification in V15. V10 uses existing V06/V08 navigation contracts; since W1 precedes W3, no overlap. V11 can author against frozen V06 navigation without waiting for V06 integration. V12/V13 optional and excluded from runtime critical path. Earlier wave work can be authored with local scene fixtures but VERIFIED/INTEGRATED claims require specified dependency and actual evidence.

## Write ownership and migration

Individual specs supply disjoint subtree allowlists. At assignment refine each to exact filenames; include .tscn/.tres/.gd/.uid/.import generated according to F00 metadata policy, tests/unit|integration|scenarios/Vxx as assigned. Shared writes forbidden to feature agents. V00 art-bible and theme only (not all docs/visual). V02 owns assets/characters; V07 consumes only. V04 owns assets/enemies; V05 assets/tiles; V09 assets/fx; V14 assets/audio; V00 assets/ui/theme; V08/V10 may consume icons but shared assets/ui/icons edits require one separately assigned writer (recommend V00 token/icon registration or serialized V15). No whole assets ownership.

Existing F04/F14 arena and F14 screens ownership remain historical; temporarily delegate exact migration files only with owner/Orchestrator approval. V15 owns `game/presentation/mvp/mvp_main.gd/.tscn`, `game/presentation/arena/arena_view.gd`, legacy `stickman_rig.gd` and preview/debug compatibility integration within arena. Existing debug/first_combat callers read-only until separate narrow migration assignment if needed. G1/V15 alone may edit `game/application/composition/mvp_game.gd` for additive read-only observer seam after approval; `project.godot`, default audio bus layout, shared contracts, fixtures, test discovery/CI changes need separately serialized exact path assignment. F01/F03/F15 custodian reviews additive seam; domain, controllers, balance content, save files/schema and gameplay application algorithms forbidden. Do not change engine or renderer. No generic DI/event bus.

Create isolated task worktrees from approved phase head, independent check worktrees at clean candidate SHA, isolated Godot cache/saves/evidence. Developer→Tester + Reviewer at identical SHA→fix→retest/review (max three fix rounds)→Orchestrator integration. Diff allowlist, dependency verified SHA and new integration tests mandatory; any changed integrated result invalidates prior evidence. This review's explicit docs-only push does not override the standing no-push/no-main rule for later coding agents.

## Verification and evidence

1. Baseline and candidate on pinned Godot 4.7.2 Standard / GUT 9.7.1 / Compatibility, same OS, fixture, seed, commands and initial save copy; compare matched tick records incl. positions, HP, cooldown, targets, wave/mode/attempt, event order/amount/type, rewards, item/EXP/level/unlocks and canonicalized save. Compare at 1x,2x,4x, pause/focus/retry; no new failure or changed authoritative result. Existing baseline failures tracked separately; if baseline itself fails, record and compare identical failing behavior, never claim full MVP PASS. No changes to balance in this branch.
2. Exact known commands (future authorized execution; NOT_RUN in this review):
   - `python tools/bootstrap/setup.py --engine` only when necessary in new isolated checkout.
   - `python tools/bootstrap/check.py` (preserve result.json, positive/negative runner controls and exit codes).
   - `python tools/bootstrap/check.py --rendered` on target Windows (bootstrap smoke only).
   - Normal launch: `.tools\\godot\\Godot_v4.7.2-stable_win64_console.exe --path .`; use isolated user data directory by approved harness/environment, never actual user saves.
   - Canonical F15: `.tools\\godot\\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/scenarios/F15/test_canonical_bot.gd -gexit`.
   - Feature tests use same runner with `-gtest=res://tests/.../Vxx/test_<name>.gd` (replace with actual assigned file) and F14 normal-launch smoke `--headless --path . res://tests/scenarios/F14/mvp_launch_smoke.tscn` if accepted by runner; capture real commands, exit codes, counts and logs. No zero-test PASS. Run F02–F07 combat and F10–F15 boundary suites plus F08/F09/F13 and full bootstrap regression.
3. Capture native 1920×1080 and proposed 1280×720 (actual viewport/window recorded) full unedited Godot frames: menu, both classes, both combat types, enemy mix, inventory, equip change, world locked/unlocked placeholder, boss before/enrage, death/retry, farm, pause/focus; record continuous normal-launch gameplay per class through actual actions. Capture fixture-only states separately if normal progression blocked; clearly label debug/noncanonical and cannot satisfy normal 30-wave acceptance. No generated static concept as game screenshot, no image-based HUD or actor sprites baked into background. Side-by-side annotated R1/R2/R3 comparison with original file hashes, explain deviations (including two distinct class visual accents, canonical name, omitted unapproved UI).
4. Target Windows measurement: RTX A1000 Mobile 4GB VRAM, 32GB RAM, driver/CPU/OS recorded, same representative and worst approved load (normal enemy cap and boss/add bypass) at 1x/4x, both resolutions. Proposal for owner: 60s warm-up, 120s measured per workload, 30min sustained farm; target 60 FPS at 1080p, p95 ≤16.7ms and p99 ≤33.3ms proposed, confirm hitch threshold/budget and practical 4x sim advancement with owner; record actual simulated ticks, step/backlog, mean/p95/p99, CPU/GPU availability, draw/instance count, RAM/VRAM, event/FX/audio queue, save size/latency. Missing counter stated, no invented numbers. No headless substitution.
5. Evidence paths: `artifacts/visual/<feature>/<sha>/` for raw test logs, traces, screenshots, video, perf and saves; repository `docs/visual/evidence/<feature>/` for concise manifests/links after verification. Include exact base/head/fixture/resolution/platform/capture method/event IDs and timecodes, raw log/hash, owner reference hashes, acceptance matrix with PASS/FAIL/BLOCKED/NOT_RUN. Preserve separate independent Tester and Reviewer reports from same head, per canonical result contract.
6. Manual first-session owner test: distinguish class/attack, explain damage/death, equip and understand rejected action, navigate retry/stop/farm/world/placeholder, reload. Owner visual sign-off separate from code/test approval. Do not claim retention, balance or production readiness. F15 seed 1 blockers and F16/D08 matrix remain open independently.

## Evidence gate summary

G0 reference lock + owner approval BLOCKED; G1 interface freeze DRAFT; all V feature execution NOT_RUN. Runtime acceptance blocked on exact-SHA evidence. No implementation, no main merge; stop after docs review push and request owner decision.
