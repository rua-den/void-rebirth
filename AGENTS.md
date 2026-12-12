# VOID REBIRTH — agent entry point

Use [docs/REVIEW_HANDOFF.md](docs/REVIEW_HANDOFF.md) as the canonical workflow and task/result contract for every coding agent. Read the relevant feature specification, decision slices and architecture boundaries for the assigned work; use [docs/features/INDEX.md](docs/features/INDEX.md) for current status and [docs/ROADMAP.md](docs/ROADMAP.md) for phase gates.

The repository is documentation-only until the owner explicitly authorizes the relevant implementation scope. A review, proposed decision, fixture, task breakdown or this entry point is not approval. Preserve DRAFT status unless the owner has approved the feature and its applicable decisions. Documentation review/corrections may proceed within the user's requested scope.

Use one narrow write owner per shared path and isolated worktrees for parallel implementation. Report exact base/head SHA, commands, exit codes and criterion-level evidence. Do not claim a skipped or unexecuted test passed, invent benchmarks, initialize Godot or implement gameplay as part of a documentation-only review. No paid tools or extra gameplay systems are implied by an agent handoff.

Keep workflow rules in the canonical handoff document; do not create competing Codex and Claude rule copies. Explicit owner instructions in the active task take precedence over repository workflow guidance.
