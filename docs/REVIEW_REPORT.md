# Independent design review and self-review

Status: REVIEW DRAFT / documentation-only. Source reviewed: main commit 6059a3c2fe9bd72045f001317a8ebbbdbdebb934; all four original docs (GAME_DESIGN, ARCHITECTURE, FEATURE_BREAKDOWN, REVIEW_HANDOFF). This is a design review and self-correction, not an independent execution/playtest report.

Historical review record: the separate [INDEPENDENT_REVIEW](INDEPENDENT_REVIEW.md) reviews all 25 Markdown documents at `fe81408d8295e2ef883b135420c683927fa7d307`. The findings below are retained as history, not accepted as proof by that later review. Neither report grants owner approval or changes a feature out of DRAFT.

## Verdict

Concept: PASS as a direction, not market or fun validation. Architecture: PASS WITH CHANGES. Feature inventory: revised, pending owner review. Implementation readiness: NOT READY until relevant P0 decisions, contracts and explicit owner approval. No engine or gameplay code exists in the reviewed baseline.

Strengths: small 2D scope, clear auto-combat loop, distinct Warrior/Mage behavior, stable post-conquest farming with player-controlled advancement, headless-test-oriented boundaries, and tool-neutral agent workflow. Compared with a 3D combat project, this reduces asset complexity; performance and retention remain unmeasured.

## Findings and corrections from first review

| Finding | Severity | Correction |
|---|---|---|
| Death, retry, simultaneous boss/player death and reward ordering undefined | P0 | D02/D03/D06 explicitly linked; one entitlement policy; F07/F10/F13/F15 cases. |
| Wave completion, farm cadence/exit and boss replay unspecified | P0 | D01/D04; distinguish conquest/farm and test stable difficulty. |
| Area selection and placeholder behavior ambiguous | P0 | D05; F08 prevents locked/unplayable launch and forced advance. |
| Loot capacity and duplicate rewards unclear | P0 | D06; transactional delivery, idempotency and retry edge cases. |
| MVP save language optional versus F13 mandatory | P0 | D07 proposes checkpoint-only local persistence; owner must confirm. |
| Architecture principles without interfaces | P0 | D11 and F01 contract surfaces; inward dependencies, explicit step/order/identity. |
| Dependency gaps and late performance testing | P1 | Corrected DAG and phase sequence; F04 depends on F03 for enemy movement/attacks so combat is not duplicated; upstream profiling and final F16 gate. |
| Idle loop may lack meaningful choices | P1 | Proposed pillars; gear and farm/advance choices; manual playtest questions; no retention claim. |
| Overcommitted evolution and class identities in first review | P1 | Evolution a hypothesis, not five locked forms; no invented class names or advanced mechanics in MVP. |
| Unmeasured hardware and scoring | P1 | 1080p/60 FPS is proposed target; no numerical quality, market, FPS or balance result claimed. |

The previous review's suggested five-wave test is a debug fixture only. Canonical 30-wave coverage stays mandatory. The prior folder tree risked unnecessary scaffolding; create only needed directories. The previous architecture diagram was illustrative; dependency direction and ownership here are authoritative *proposals*. Do not add ECS, generic DI, offline simulation or action mode to MVP.

## Required approval / next review

Review D01–D07 and D11 slices; approve phase 00 only when engine/tooling decisions and bootstrap scope are accepted. D08–D10 can be resolved when needed; later D12/D13 remain hypotheses. Validate each feature's interfaces, acceptance criteria, proposed ownership and task granularity before READY. The Orchestrator must set explicit dependencies on approved contracts and test evidence. Review test commands after F00 establishes them.

## Verification performed in this documentation revision

- Compared proposed changes against all four original source documents; preserved agreed baseline and original 17 IDs.
- Expanded direct dependencies, checked each dependency precedes its dependent (acyclic in listed order), enumerated F15 prerequisites, and aligned milestone order.
- Drafted a specification per feature, with unique feature-local task IDs, decisions, proposed paths, acceptance and test plan.
- No code, engine, CI, agent skills/adapters, gameplay tests, performance tests, market research or external independent agent review was performed. No PASS claims for implementation. Owner approval of design proposals remains pending.
