# Dot takeover · VOID REBIRTH enemy overhaul

Dot, take over as OC. Spawn the team and implement the full enemy visual upgrade. Continue through reviewed merges into main, then run one consolidated performance qualification. Report in Vietnamese and write repository records in English. Proceed without routine approval requests. Stop only for a real blocker after completing independent work.

## Start now

1. Fetch origin, record current main SHA, inspect active PRs and local changes, and verify ancestry against the [handoff commit](https://github.com/rua-den/void-rebirth/commit/d595d6066819d0513aae9180074c7068345cb58e). Read [AGENTS.md](../../AGENTS.md), [review procedures](../REVIEW_HANDOFF.md), applicable role instructions and [PR #43 handoff](Void-Dot-Handoff-PR43.md) for exact paths, controls, commands and evidence. PR #43 is already merged. Never replay the old lab patches.
2. Spawn an enemy art and animation advisor, rig and presentation developers, a UI/UX and wearable advisor, a native QA tester and an independent reviewer. Use separate worktrees and one writer per shared path. OC owns integration, conflict resolution and merges. Keep equipment findings in the backlog.
3. Inventory every playable encounter from the current enemy registry, spawn data and boss phases. Map each profile and variant to its rig, available art, encounter and test. Maintain ENEMY_OVERHAUL_PLAN.md, ENEMY_OVERHAUL_STATUS.md and ENEMY_OVERHAUL_HANDOFF.md in this directory. Record owners, remaining work, blockers, reviewed SHAs, PRs, CI, evidence and next action as each batch lands. Resume from those records after interruption.

## Finish every enemy

Review Grunt E and Swarmer at gameplay scale. Start implementation with Brute, then Spitter, Shieldbearer, Hollow Warden, Mire Matron and Quarry Colossus. Cover remaining profiles discovered in the inventory, including ranks, summons and children. Explicitly verify splitter_child separately. Account for every entry before declaring completion.

- Make silhouettes, facing, weapon grips, windups, impacts, hurt and death readable in crowded combat. Check both directions, foot planting, gait, overlap, depth, HP anchors, flash, tint, fade and boss transitions. Fix shimmer, clipping and detached parts. Preserve attack timing and telegraphs.
- Reuse registered art, modular attachments or enhanced vector parts on existing rigs. Preserve source art, mipmaps, camera, scale and stock animation. Avoid whole-body frame swaps, global sharpening and extra rendering passes. Keep exact profile selection, stock fallback and High-detail enemies off by default. Verify the setting in Vietnamese and English.
- Preserve player, combat, hitboxes, spawn, rewards, save schema and export defaults. No public release or unrelated rollout.

## Verify and merge each batch

Use the pinned engine via `python tools/bootstrap/setup.py --engine`. Test real Godot at 1920×1080 with raw stock/enhanced frames at matching ticks and camera. Keep 1× and 0.25× clips and inspect gameplay scale before zooming. No screenshot retouching. For Brute, archive the old control, add explicit target checks and substitute an unaffected control. Verify unrelated profiles remain unchanged.

Run rig regressions, native tests, deterministic replay and error-log checks. Compare W29 seed 11 at T1217, camera 0.6646017, through tick 1871 and 35 receipts with identical actor, event and reward traces. Add real encounters for missing enemies and boss phases. Keep evidence keyed by SHA.

Push tested slices, get independent visual and technical review, fix failures, verify required CI on the reviewed head and merge each passing PR into main. Confirm post-merge checks. Continue to the next profile without waiting for hardware. Do not run dedicated benchmarks per enemy or PR.

## Once the complete roster is merged

Fetch and pin final main. Run **one** consolidated stock/enhanced ABBA campaign on that build using the handoff protocol at 1080p, 1× and 4×, dense waves and bosses. Keep captures outside timing and match tick, density and dying cohorts. Report percentiles, worst frame, hitches, draws, nodes, texture memory and deferred steps. Separate Windows RTX A1000 and Iris Xe from software rendering. Mark unavailable hardware NOT_RUN.

Return final main SHA, roster checklist, PR and CI links, before/after PNGs, clips, test counts, logs, remaining risks and separate visual, technical and performance GO/HOLD decisions. Keep the feature opt-in pending a separate default decision.
