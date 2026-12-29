# Enemy overhaul status

Updated 2026-12-29 18:54 ICT. Source main `3c9107a84c88956bf02f78deeb91f588c9878821`. Handoff commit d595d606 is an ancestor, PR43 merged, no open PRs on takeover. Older R01 lab work is reference-only, not to replay.

| Slice | State | Evidence / next action |
|---|---|---|
| Grunt E + Swarmer | Existing merged (PR43); recheck pending | Exact current-main native baseline/replay and actual scale review. |
| Brute | IN PROGRESS | Single branch work/enemy-overhaul-brute; rig module and presentation selectors/probe separate owners. |
| Spitter + Shieldbearer | READY after Brute | Design/encounter inventory; start only after verified integration. |
| Hollow Warden / Mire Matron / Quarry Colossus | Planned | Legal encounter and boss phase fixtures; preserve gameplay. |
| Remaining exact registry profiles incl ranks, summons, children | Inventory in progress | Advisor provisional count 33; explicit splitter_child coverage required. |
| Final consolidated performance | DEFERRED | One ABBA on final reviewed main; physical GPU NOT_RUN currently. |
| Wearables and UI | Backlog | Read-only advisor queued. |

No new runtime change, CI or benchmark claimed at this checkpoint. Roles: OC root, enemy art/animation Advisor (Astra 6.2 ultra), Rig Dev and Presentation Dev (Astra 6.2 high), QA and independent Reviewer (Astra 6.2 ultra); one additional wearable/UI advisor queued under 5 active role limit.
