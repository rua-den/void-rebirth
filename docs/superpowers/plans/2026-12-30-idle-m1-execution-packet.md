# Idle M1 execution packet · M1.1 first

**Owner authorization 2026-12-30 17:41:30 ICT: both lanes in parallel, no overlap.** This branch owns Idle M0–M1 only. Approval is for branch implementation/test/checkpoints, not main merge, release, or M2–M4. A03 art infrastructure is a separate branch. A1 art goal board remains quota-blocked and its retry follows separate approval. Do not change art, assets, rendering defaults or other game modes incidentally.

Pin runtime main `64b6c861745ee860b4890f9016b7bb99973ae9d2` tree `2e6f9ab91b1f4d4b06aa1a675140b17d43ae8363`, [postmerge bootstrap 4/4](https://github.com/rua-den/void-rebirth/actions/runs/52725842805), exact owner spec/plan at `dd04dd8358d6b162f955290ca6127dcf89a64468` now imported unchanged. Read [production plan](2026-12-30-idle-production-plan.md) M0/M1, [owner locks](../specs/2026-12-30-idle-design-reconciliation.md) 05–06, AGENTS, review workflow. Keep W21.5 50 Pack/stash24/skill loadout and 33 high-detail profiles. Repo had zero open PRs at pin. Original native desktop unavailable to Dot; no known active overlap; stop and report if another writer changes files/ref.

## M0 baseline evidence (already executed, code unchanged)

Pinned Godot 4.8.0 6b1d9928d + GUT 9.7.1; fresh isolated exact checkout. 8 existing canonical suites/21 scripts **128/128 tests, 4533 assertions**, runner exit 0, negative controls PASS; manifest SHA `86eae8751c34b16e7ce65028c5dd1579440681d3f34546f96ee6dfdd9ddf0ef7`, result SHA `af9965769271fc28cf129dc83e3cbe1c8e7cf1e2a78770b5e348b2db8b04c365`. M0 readiness not hardware signoff: F00 Windows visual/criterion device BLOCKED / NOT_RUN, preserved as such. Never claim 4h already implemented: baseline passes old 8h assertions.

## Ownership and first task M1.1

Dev Idle (actual role/model verified on spawn; requested GPT-6.2 Astra High) owns **only** these five existing files initially:
- `game/application/composition/v101_offline.gd` (CAP_SECONDS + relevant comment)
- `game/application/farm/farm_rates.gd` (quote cap)
- `tests/unit/V101_LOOP_OFFLINE/test_offline.gd`
- `tests/integration/V101_LOOP_OFFLINE/test_offline_runtime.gd`
- `tests/unit/V101_FARM_RATES/test_farm_rates.gd`

OC owns any canonical manifest/shared localization/docs conflict, serialized with other lane. If actual additional active UI cap references exist, report path first; only OC assigns separately verified narrow fix. No shared-file edit by either writer. Worktree isolated. Dev does not push main, no force update, no edits to old save data or live player profiles. Publish exact branch candidate via OC, retain commits/logs. QA & Advisor independent on same exact SHA then CI. Stop if three failed corrective rounds or unresolved scope.

### Red → Green checks (first slice only)

1. Review actual `V101Offline.settle/stamp/record/best`, `V101ProfileRuntime.settle_away`, save store and `FarmRates.quote`. Existing two independent caps are 28800 in v101_offline.gd:5/163 and farm_rates.gd:70. Preserve all other formulas, measured XP source selection, 5-cycle window, cogs/gold channels, saturation/overflow/reserve, integer rules and all UTC checks. No save-version migration (stay v8) or retroactive grant changes. Measured rates example 6237/35/8: 59→0; 60→11226/63/14; 3600→673596/3780/864; 14399→2694196/15118/3455; 14400/14401/multiday 259200 →2694384/15120/3456. Pure quote max rate uses ×432 not ×864; assert arithmetic. 
2. Adapt named tests with new 4h expectation and extra edge cases **before touching production**, run unchanged production and capture actual assertion mismatch (not parse/tool failure). Use existing required names and canonical suites `V101_LOOP_OFFLINE`, `V101_FARM_RATES`; actual cold launch fixture must verify full observed UTC (not capped timestamp), single durable offline|anchor and exact recipient, duplicate reopen no payout, failed write retains anchor for one successful retry. Preserve rollback, insufficient sample/active/no-rate, suspend/uptime, rank/cap and wallet overflow tests. Add precise test for already legitimate 8h historical grants retained if possible without speculative migration.
3. Minimal production cap change only; choose one shared constant through existing dependency only if no new layering; maintaining two constants is allowed if equality covered. Run identical focused suites green using same pinned engine/tool, fresh disposable profile root. Record exact red/green command, SHA of pre-fix test commit and final clean code commit, JUnit counts/exits/logs. Prove no changed rate calculation or selected source. Check `rg` for active old bounds only; don't rewrite historical docs. 
4. After reviewer GO on exact slice, OC checkpoint branch and use canonical full CI before any merge (owner approval separately). Then handoff for M1.2; no starting dashboard or death/full Pack yet. Preserve previous failures; no weakening required-case lists.

### Sequential after M1.1 verified
M1.2 new low-power dashboard from detached authoritative projections, existing clock/session/rewards untouched. Scope/owner/test packet before edits. M1.3a forced different-Area death fallback eligible floor pickup durable before travel; M1.3b optional full-Pack safe-wave stop default off and durable hold. Do these sequentially after each independent verified checkpoint, never combine into unsafe global `mvp_game` edits. Use approved spec/plan, no new gameplay mechanics outside locks. Owner first gameplay F5 M1 only. Full feature qualification and Windows separately. 
