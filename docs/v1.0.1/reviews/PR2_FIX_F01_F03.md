# PR #2 developer fix candidate — F01–F03

- Role: Developer/integrator, serialized connector-only changes.
- Base: `c82d830552c28d0a941b19802b41a0caecc0d97d` (independent review commit; reviewed code `811af363e177f820aa1ff48ffbf5f6fb3addab6b`).
- Status: REVIEW candidate / runtime verdict NOT_RUN. This file travels in the fix commit; the Git commit containing it identifies the candidate SHA.
- Scope: PR2-F01–F03, C03/C04/C06/C07, D29, R01/R04/R05. No owner decision, tuning, production art, save schema, host or CI change.
- F01: enforce symmetric request/actor contract at the existing HP owner; regression covers nonlethal/lethal legacy request rejection and pending death; legacy/typed existing positive oracles unchanged.
- F02: retain per-actor allowed successor categories through the next pre-tick command boundary. A forbidden late submit is rejected and never queued. A cancel without a queued successor requires NO_SUCCESSOR; if not authored, enqueue an allowed successor first. Accepted cancellation remains accepted when an allowed queued successor fails start validation; no cooldown refund or retry. Tests cover both orderings, allowed/forbidden transitions, next-tick reset and rejected start.
- F03: validate all catalog entries (including unused ones), explicitly deep-copy templates and nested rules on restore, keep the dictionary private and read-only, share it only with staged owners. Defend equipped slot/definition lookup. Tests mutate caller-owned definitions/rules/catalog after restore, then stage/admit/equip/encode; reject invalid unused definitions.
- Seven existing code/test paths changed; six additional GUT methods in existing registered suites. No generated UIDs, new test registrations, or previous test oracle changes.
- Local checkout/import/bootstrap/individual GUT execution NOT_RUN: git ls-remote failed (DNS resolution), no Godot executable found. Required commands: `python tools/bootstrap/setup.py --engine`, `python tools/bootstrap/check.py`. Existing PR CI can run on push; check exact checkout SHA/tree, job logs, JUnit discovery/assertions and exits before reporting any PASS. Independent Tester/Reviewer, native Windows and actual normal launch NOT_RUN.
- Remaining merge blockers: G01 exact profile/HP/checkpoint transaction; G02 full closed v2 envelope and recovery; G03 single normal-launch host/projection and deterministic parity; long-run capacity audit. Do not merge or mark VERIFIED.

## CI fix round 1 — fixture contract migration, 2026-12-16

- Failed candidate `18605e868074efb975db6102df98a76fb909cd8b`, tree `3d9f761d4eaada92fc2a9788cf3ea9d38d544aa5`. [CI run 49688767284](https://github.com/rua-den/void-rebirth/actions/runs/49688767284), job 153056797244, [artifact 16949985913](https://github.com/rua-den/void-rebirth/actions/runs/49688767284/artifacts/16949985913). Actual result.json, suite log and JUnit inspected. Checkout merge SHA `421cc9acdf6e9ba2807c24e111e3bc85bce6b110` has identical tree and expected parents main and candidate.
- Linux Godot 4.7.2 / GUT 9.7.1; pinned dependency setup, static checks, release policy, clean import, F00/F01/F02 passed. Bootstrap exit 1 at V101_W1_STATS: 16/21 tests, 165/182 assertions. Five HP reconciliation tests still used legacy DamageRequest.create against typed actors, which F01 now correctly rejects. Later suites were not reached. Source scan found another typed HP helper using legacy request in test_loadout_transaction.gd.
- Migrate these two fixture helpers to typed physical DamageRequest.create_v101 with the identical attack amount/neutral coefficient. No expected values, assertions, production code, suite discovery, owner lock, or legacy actor oracles changed. This is an intentional input-contract migration rather than weakening a regression.
- Fresh CI required on this commit. G01–G03 still open. No local or independent verification claimed.

## Verified automation at F01–F03 fix head

- PR head `7fa63864b530a502046ffa3e4f5bd3e336ea64e2`, tree `30e5d3ce0979a35ba455164e171f24e2ef274707`; CI checkout merge SHA `e7ac29fbc3aaa6be81453406ad1b5c16c987c6a3` has identical tree and expected main/PR parents.
- [CI run 49689045109](https://github.com/rua-den/void-rebirth/actions/runs/49689045109), artifact 16948887884; actual result.json and JUnit inspected. Pinned setup and check exit 0; 811/811 registered tests, 33 suites, zero failures/skips; W1 stats 21, items 20, actions 33, persistence 6. Static, clean import, normal, headless/MVP smoke and six negative-control detectors passed. Engine 4.7.2, GUT 9.7.1. Independent criterion verification and Windows rendered F00-AC04 remain NOT_RUN.
- Later G02 changes require a fresh run. This is historical exact-tree evidence, not a blanket approval of later HEAD.

## G02 checkpoint candidate

Full W1 v2 envelope uses C11 root/character fields; exact nested world fields (next_wave/conquest_complete/area_unlocks), tactical preference with empty reserved custom rules, empty reserved settings, scoped reward_claim_ids. Profile ID default profile_local; W1 single local profile. Skills require an authored class/active catalog projection; W2 tuning/skill rank caps, EXP curve/reserve limits and custom-rule grammar remain deferred. No legacy import. Shared numeric helper and same temp/backup protocol; v2 promotion is the commit point (a post-promotion fault notification does not return rejection). Before promotion, load prior primary/backup. No claims about power-loss fsync or process relaunch from store-reopen tests. Not wired into normal-launch facade; G01/G03 still open. No art registration.
