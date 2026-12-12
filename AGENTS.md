# VOID REBIRTH — agent entry point

## Language

Write repository documentation, specifications, decision records, handoffs and review reports in English so all development agents share consistent terminology. Use Vietnamese for conversation with the owner unless the owner requests another language. A request for a Vietnamese chat response does not change the repository documentation language.

## Workflow

Use [docs/REVIEW_HANDOFF.md](docs/REVIEW_HANDOFF.md) as the canonical workflow and task/result contract for every coding agent. Read the relevant feature specification, decision slices and architecture boundaries for the assigned work; use [docs/features/INDEX.md](docs/features/INDEX.md) for current status and [docs/ROADMAP.md](docs/ROADMAP.md) for phase gates.

The repository is documentation-only until the owner explicitly authorizes the relevant implementation scope. A review, proposed decision, fixture, task breakdown or this entry point is not approval. Preserve DRAFT status unless the owner has approved the feature and its applicable decisions. Documentation review/corrections may proceed within the user's requested scope.

Current authorization: the owner approved Phase 00 on 2026-12-13. Read the dated [owner record](docs/DECISIONS.md#owner-approval--2026-12-13) and [execution handoff](docs/PHASE00_EXECUTION.md). F00 is authorized; F01 is authorized after verified F00. Do not ask again for the same scope, infer later gameplay approval, or waive missing target-device evidence.

Use one narrow write owner per shared path and isolated worktrees for parallel implementation. Report exact base/head SHA, commands, exit codes and criterion-level evidence. Do not claim a skipped or unexecuted test passed, invent benchmarks, initialize Godot or implement gameplay as part of a documentation-only review. No paid tools or extra gameplay systems are implied by an agent handoff.

Keep workflow rules in the canonical handoff document; do not create competing Codex and Claude rule copies. Explicit owner instructions in the active task take precedence over repository workflow guidance.
