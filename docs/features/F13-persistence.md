# F13 — Save and load

Status: DRAFT — owner approval required. No implementation or verified tests yet.

## Goal and non-goals
Goal: Versioned local progression storage and approved checkpoint/recovery behavior.

Non-goals: No cloud save, offline time calculation or mid-wave resume unless D07 explicitly changes.

## Dependencies and decisions
- Direct dependencies: [F07](F07-conquest-waves.md), [F08](F08-world-selection.md), [F09](F09-endless-farm.md), [F10](F10-loot-inventory.md), [F11](F11-equipment.md), [F12](F12-exp-leveling.md).
- Decision gates / open questions: D07 plus D02/D03/D04/D06/D09/D10; D14/D15 for approved inventory/stat mutations and D16 for quit/suspend behavior. See [decision register](../DECISIONS.md). Resolve relevant slices before READY; fixture values are not final balance.

## Interfaces and ownership
- Contracts: Validated save DTO; storage adapter; profile/class, progression and checkpoint contracts.
- Proposed owned paths: game/persistence/; game/application/checkpoints/
- Feature-local tests: tests/unit/F13/, tests/integration/F13/, tests/scenarios/F13/ as applicable.
- Shared contracts, composition, engine config and CI changes require serialized approval; no agent may edit another feature's owned paths without Orchestrator coordination.

## Tasks
- F13-T01 — Freeze applicable decisions, contract and task ownership; document acceptance fixtures.
- F13-T02 — Define the approved versioned DTO, profile/class ownership and checkpoint fixtures, including reward-effect receipts and attempt identity.
- F13-T03 — Implement feature-specific checks, report commands and reproducible evidence; independent Tester verifies acceptance.
- F13-T04 — Implement the storage adapter and approved temp/replace/recovery protocol; expose failures without silently reporting success.
- F13-T05 — Validate and load a candidate snapshot before replacing live state; cover malformed, unsupported and wrong-owner data under D07.
- F13-T06 — Integrate application checkpoint timing and inject failures at reward/unlock/write boundaries; prove consistency with the approved durability policy.

T01 precedes T02; T04/T05 follow the frozen DTO/storage contract; T06 integrates them; T03 independently verifies the combined result. Assign exact files for each task before delegation; shared persistence files stay with one writer.

## Acceptance criteria
"Committed" must be defined by D07 as an in-memory or durable boundary, including what can roll back after crash/quit and when success is shown. Safe checkpoints alone do not decide whether every displayed per-kill reward survives a crash. No reviewer selects that gameplay policy here.

| ID | Scenario | Oracle and gate |
|---|---|---|
| F13-AC01 | Save/load an approved progression snapshot | Exact approved fields, profile/class, checkpoint, attempt identity and consumed reward effects roundtrip. BLOCKED until D07 defines ownership and saved fields. |
| F13-AC02 | Crash after death resolution, each loot/EXP effect, boss outcome or unlock, before/after checkpoint acknowledgement | Recovery matches the D02/D03/D06/D07/D10 preserve-or-rollback table; restored receipts and progression describe the same committed boundary. Mixed snapshots and replaying a consumed effect are rejected. BLOCKED until that table exists. |
| F13-AC03 | Interrupt temp write, flush, replacement or backup recovery | Recover the approved previous/new valid snapshot or report the approved recovery error; no silent wipe. Test actual Windows behavior and document durability limits. |
| F13-AC04 | Truncated/corrupt/unsupported/wrong-owner data or unavailable storage | Validate before changing live state; preserve valid files and expose a diagnostic. Exact recovery and retry behavior remain gated by D07. |
| F13-AC05 | Duplicate event after reload; valid new attempt/farm cycle | Previously consumed effects do not repeat; legitimate entitlements follow the approved policy. Include full-inventory rejection alongside EXP to avoid assuming both effects have identical outcomes. |

An application-consistent snapshot is sufficient for this local MVP; these checks do not require a distributed transaction system, general event store or mid-wave resume. Each policy-dependent criterion stays BLOCKED until its expected result is approved.

## Test plan (not executed)
Roundtrip; truncated/corrupt file; unsupported version; wrong profile/class; storage unavailable/full; interrupted temp write/replace; recovery backup; retry checkpoint; load in farm/conquest; crash-point matrix above; full-inventory item outcome plus EXP; duplicate unlock/reward after reload; quit/suspend per D16. Test data version rejection before adding any migration framework.

Include relevant unit tests, boundary integration tests, and rerun affected dependency regression cases; document applicability and the actual command once F00 establishes runner. Capture base/head SHA, seed/fixture, exact command, exit status and observed result. No PASS without execution.

## Balance, risks and unresolved questions
Measure save latency; no dependence on local wall clock; document any platform atomicity limits.

Review any pending decision IDs above; owner must approve mechanics or contract changes. Record deviations and blockers instead of assuming.
