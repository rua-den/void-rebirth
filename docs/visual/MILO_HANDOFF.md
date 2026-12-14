# Milo independent review — V0.9.5 owner-reported defects

**Active assignment.** Owner reported severe frame drops under crowd/effect load and enemy deaths occurring before a visible player strike. This supersedes the previous release candidate handoff. The prior handoff is preserved at [52c22ee](https://github.com/rua-den/void-rebirth/blob/52c22eeca5b1a0dbcfec07b89b2bbb0a5c59a045/docs/visual/MILO_HANDOFF.md).

- Implementation SHA: `3c4475c8898cadcc8f86a480179a5cc590696784`; review the current branch including this documentation-only handoff.
- Comparison baseline: `52c22eeca5b1a0dbcfec07b89b2bbb0a5c59a045`. Main remains unchanged. Do not merge or tag.
- Scope, implementation, test additions and limitations: [candidate](reviews/integration-v095/CANDIDATE.md).
- Owner evidence: [Windows log](reviews/integration-v094/windows-evidence/godot.log) (six polygon triangulation errors; no FPS samples). Owner also reports heavy-load slowdown and mistimed deaths.

## Mandatory gates

1. Use pinned Godot 4.7.2 and GUT 9.7.1. Clean import, canonical suite (716 tests expected, verify actual discovery), and eight exact authoritative trace comparisons against baseline. Verify no domain, combat, balance, save, character geometry, resolution or map changes. Verify no new diagnostics, stale actor references, leaked held bodies or test regressions.
2. Exercise actual normal-launch Warrior and Mage, both directions, 1x/2x/4x, single kill, rapid kills, multi-target, crowded wave, Warden, player hurt and terminal death, pause/resume, retry/class switch. Record native successive frames showing approach, anticipation, contact and visible enemy collapse. Do not substitute a synthetic trace for this visual check. No release of an already-started contact before the contact pose, except terminal-player-death handling; inspect overflow/timeout fallback counts and document extreme-load exceptions. Verify audio/FX follow the same feedback release. Ensure the ordinary preview/legacy behavior remains intact.
3. Native 1920x1080 performance A/B at comparable actual wave/gear/speed and camera settings; collect frame intervals, p95/p99, hitches, draw calls, nodes, enemy/corpse/FX counts, queue and fallbacks. Reduced live FX/corpse profile is intentional; active enemies remain unchanged. Check HUD survives loot/stat updates while closed and inventory refreshes correctly when opened. Run a sustained heavy-wave session, check errors and memory/node trends. Linux software rendering cannot establish the owner's RTX A1000 60 FPS acceptance. Ask owner to supply fresh Windows `godot.log` containing [PERF] samples, or use available native target machine; mark unrun hardware criteria explicitly.
4. Only after source/visual acceptance, requalify the Win64 RC from the exact final SHA. Prior RC is obsolete for this fix. Keep V1.0 pending explicit owner approval.

**Author status:** source changes and seven regression tests authored; actual Godot runtime/tests/benchmark NOT_RUN here. Do not inherit the previous 709/709 PASS as V0.9.5 proof. Report failures and concrete reproduction before recommending merge.
