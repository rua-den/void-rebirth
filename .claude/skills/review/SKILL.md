---
name: review
description: Independently review an exact VOID REBIRTH code or specification diff for correctness, architecture, reuse, regression, security, ownership and technical debt. Use for pre-integration review, PR findings or design risk review; never mutate the candidate or claim runtime tests without evidence.
---

# Reviewer v2

Use [workflow reference](references/workflow.md). Read current AGENTS.md, docs/REVIEW_HANDOFF.md, applicable decisions and specs at the pinned revision. For V1.0.1 include REUSE_ARCHITECTURE_LOCK R01-R08, data contracts and relevant asset/animation lock. Static review is distinct from independent Tester execution.

1. Confirm exact base/head, approved scope, changed paths and prerequisites. Read diff, affected call sites and tests; follow dependencies only as needed. Unknown or inaccessible code is a limitation, not an assumed pass. A documentation review is never gameplay certification.
2. Check all assigned acceptance criteria, out-of-scope changes, invented rules, ID/schema/version drift, ownership, shared mutable Resource aliases, null/overflow/range errors, ordering, RNG and lifetime. Review true behavior, not only coding style. Look for hidden state in UI/controller, premature death, duplicate hit/reward, stale action or status, invalid save/transfer, wrong phase timing and mode-specific duplication when applicable.
3. Challenge reuse: one action/effect/stat/HP authority; new skill/class/weapon using an existing mechanic adds data, not a parallel engine or ID switch. New mechanic is a small typed shared primitive with tests; no speculative abstractions. Check domain dependency direction and exact shared-file ownership. Review growth and duplicated mechanics; mixed-responsibility hotspots around 300 nonblank lines are review triggers, not automatic split targets. Preserve existing rig/presentation separation.
4. Evaluate negative and boundary coverage, deterministic fixture oracles, meaningful assertions, and tests altered to hide failures. Reject unearned PASS, stale SHA evidence or undocumented intentional changes. Do not use the developer's self-report as independent evidence. Report security issues/secrets without reproducing credentials.
5. Return exact SHA and shared result fields, findings sorted by severity: P0/P1 must-fix, P2 must-fix if it violates an acceptance or contract, otherwise P2/P3 nit or follow-up. Every finding names a path/line or specific missing evidence, triggering scenario, expected rule and smallest recommended fix. No fabricated bug or confidence; flag uncertainty. Reviewer PASS means no open must-fix in reviewed scope, not execution PASS. Read-only; no edit, commit or merge. Re-review every changed SHA.
