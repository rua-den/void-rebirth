# VOID REBIRTH — agent entry point

**Art generation and integration** · Start with the [art intake guide](docs/art/README.md). Use the exact skill ID and offline gallery for skill tiles. Use the production art skill for registered game assets.

## Language
Write repository documentation, specifications, decisions, handoffs and reviews in English. Use Vietnamese for conversation with the owner unless requested otherwise.

## Working branch and owner playtest

`main` is the single branch for development, integration and owner play (owner decision, 2027-01-01). Record the full starting SHA of local `main` before assigning work. Work on a task branch, verify it, then merge it into local `main` and commit without asking again. Never push: the owner pushes, and pushes only `main`. `develop/v1.0.1` and `dev` are retired and far behind `main`; do not base work on them. [W2 decisions](docs/visual/reviews/w1-live-swap-windows/FINAL_W2_PLAN.md) and the [player guide](docs/wiki/README.md) remain references. Preserve the single rewarded launch route, isolated fixtures and W2 saves. New scope (including W3), release, tags and art promotion need separate authorization.

Prefer detached local worktrees and one writer per shared path. Reuse the existing task branch for reviews and fixes. Do not create remote branches. Keep individual compile attempts, retries, screenshots, test runs and review comments off new branches. Store evidence in CI artifacts or an external evidence directory keyed by SHA.

Check for existing behavior and tests before porting code. Use deterministic scripts for repeated checks, the lowest sufficient reasoning effort and escalation limited to the specific risk. Report actual exits, test counts, failures and NOT_RUN. Integrate verified work promptly within the approved scope. Retire temporary branches under the [recovery rules](docs/maintenance/RECOVERY_GUIDE.md) after checking their exact heads, backups, outstanding dependencies and authorization.

## Foundation checkpoint (2026-12-15)
V1 Foundation merged into main at `3399c3c8bf93ce489fe6d6a9b82e488f4b9c0158` ([PR #1](https://github.com/rua-den/void-rebirth/pull/1), [CI](https://github.com/rua-den/void-rebirth/actions/runs/49465088821)). Retain this revision for release qualification. W1 reached `main` at `c3dc43ffde18727b6369dd94c065bf68a0f69021`. Public release remains on hold.

Read the [foundation roadmap](docs/ROADMAP.md), [acceptance ledger](docs/MVP_ACCEPTANCE.md), [feature index](docs/features/INDEX.md), [architecture](docs/ARCHITECTURE.md), [visual status](docs/VISUAL_UX_OVERHAUL.md) and applicable specs. The foundation pages preserve historical evidence and release criteria. Follow the working branch section above for the current branch and scope.

## Next approved design direction
Read [V1.0.1 master scope](docs/v1.0.1/MASTER_SPEC.md) and [owner decision lock V101-D01–D39](docs/v1.0.1/DECISIONS.md) before planning new gameplay. The owner approved design through Rank I (Lv.80), a clean Closed Beta reset and one shared Battle Core with mode-specific balance. [Source review](docs/v1.0.1/REVIEW.md), [execution plan](docs/v1.0.1/IMPLEMENTATION_PLAN.md), [equipment plan](docs/v1.0.1/EQUIPMENT_PLAN.md) and [visual pipeline](docs/v1.0.1/VISUAL_PIPELINE.md) are planning documents; proposed tuning and implementation order are not blanket code approval. V1.0.1 decisions supersede conflicting old next-scope proposals, not foundation release evidence.

## V1.0.1 W0 contract lock
Read [technical data contract](docs/v1.0.1/DATA_CONTRACT_LOCK.md), [asset/animation contract](docs/v1.0.1/ASSET_ANIMATION_LOCK.md), [vocabulary fixture](docs/v1.0.1/contracts/LOCK_V1.json) and [W0 review](docs/v1.0.1/W0_REVIEW.md). These freeze W1 integration boundaries and pilot technical defaults; final tuning and implementation remain separate. No agent may silently change an ID, unit, mount, asset registration, clock or ownership rule.

Read [W1 starter packet](docs/v1.0.1/W1_PACKET.md), [synthetic fixture](docs/v1.0.1/contracts/W1_FIXTURE.json), and [skill design/runtime/art handoff](docs/v1.0.1/SKILL_HANDOFF.md) for pilot and content assignments. These are documentation-only engineering defaults, not final balance. Use the existing Orchestrator/Developer/Tester/Reviewer/Artist workflow.

## Reuse / technical-debt gate
For V1.0.1 gameplay, follow [reuse architecture lock](docs/v1.0.1/REUSE_ARCHITECTURE_LOCK.md) R01–R08. Skill/class/weapon content composes shared action, targeting, delivery, typed effects and stat contributions. No per-skill/class combat engines or dynamic field mutation; new mechanics require a shared primitive and explicit tests. W1 must demonstrate a data-only skill variant and shared damage/modifier paths. Do not prebuild unused status/network systems. One writer per shared path, independent review and growth/dependency checks.

## Role skills
Use the canonical [develop](.claude/skills/develop/SKILL.md), [verify](.claude/skills/verify/SKILL.md), [review](.claude/skills/review/SKILL.md), [orchestrate](.claude/skills/orchestrate/SKILL.md) and [void-production-art](.claude/skills/void-production-art/SKILL.md) procedures. Codex shims under `.agents/skills/` refer to the same source. Skills do not grant scope or replace actual verification. No automatic branch cleanup or force removal.

## Workflow and authorization

Owner authorization (2026-12-15): continuous agent-skill maintenance may be committed directly to `main` after relevant validation, without repeated approval. This applies to skill instructions, resources and validators under `.claude/skills/` and `.agents/skills/`, not gameplay/runtime code, asset promotion, release, branch cleanup or unrelated changes. Keep exact version and evidence; never bypass acceptance gates.
Follow [docs/REVIEW_HANDOFF.md](docs/REVIEW_HANDOFF.md) for every coding agent, including independent verification and exact task/result fields. Owner-approved V1 integration does not authorize every later feature. Obtain explicit scope and applicable decisions for new implementation, balance, migrations, art lock changes, tag/release or branch cleanup. Do not ask again for already authorized work or infer a public release from CI. Documentation synchronization may proceed within the owner's requested scope.

Use disjoint worktrees and one narrow writer per shared path. Merge reviewed, verified slices into local `main` as described above. Preserve combat/domain rules, save schema, locked body/motion, stock default and opt-in atlas for visual-only tasks. No speculative foundation refactor, duplicated simulation, paid prerequisites or silent acceptance threshold changes. Reuse the existing presentation projection and controller seams rather than inventing a new framework.

Report exact base/head, commands, exits, evidence, blockers and NOT_RUN. No fabricated agents, tests, captures or benchmarks. Milo owns physical Windows iGPU qualification; software rendering is not equivalent. All new UI/art changes require actual Godot rendering and appropriate regression; static concept art is not runtime evidence.
