# Integration checklist

1. Confirm approved target branch, clean checkout, actual head and base lease. Re-plan if the branch advanced. Each task has exact-SHA Tester PASS and Reviewer no open must-fix, approved dependencies and allowlisted diff.
2. Merge into authorized integration branch in dependency order. A conflict, rebase or changed dependency invalidates stale evidence; test/review new candidate. No automatic main merge or push.
3. Execute affected regression, deterministic fixtures, bootstrap and required native/rendered checks on integrated SHA. Record actual commands/exits and evidence; no CI-only native claims.
4. Record VERIFIED/INTEGRATED status only after required gates. Report failures to Developer with verbatim findings, not silent reverts or relaxed tests. Public release remains a separate owner decision.
5. Report exact SHAs, changed paths, results, blockers, deviations and next actions. Cleanup only explicitly authorized clean owned worktrees and merged branches, without force.
