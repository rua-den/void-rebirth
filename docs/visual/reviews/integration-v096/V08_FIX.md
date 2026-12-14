# V0.9.6 final-gate follow-up — V08 regression contract

- Independent review: [final gate](INDEPENDENT_FINAL_GATE.md), review commit `a67ad38b154d043087e2aadbcd9d416b8ee29059`.
- Narrow test-only fix: `eb41d1242a1b1c70d2ca933af30d073d868ee45a`. Main remains `029915647a2eb513ce675f76816e5087f088eeca`.
- Prior actual results: 719/720 tests across canonical and supplemental runs; canonical wrapper failed at V08. Eight exact combat traces, matched Linux static-cache fixtures, scripted contact fixtures, and prior-source Win64 export/PCK audit passed. Native Windows executable and sustained 1080p target remain open.

The previous V08 layout-signature test asserted a rebuild for a closed inventory. V0.9.6 intentionally updates the count in place without constructing a hidden pack. Preserve all existing ticking/structural checks, change only that stale assertion, and explicitly verify opening the pack changes its signature and open-pack loot still invalidates it.

Add a real composition-root regression with an isolated profile, actual deterministic inventory admission, facade read model and normal UI button actions. Disable automatic test clock processing to control the exact boundary step. Verify closed-pack count, node identity and focus are retained; the newly admitted item appears on first open; pressing Equip queues the command, the next real step commits it, the visible panel reflects the equipped slot and capacity, and closing frees the panel. This is deterministic inventory/UI integration coverage, not a full earned-loot or native timing test. No product scripts, settings, visuals or combat changed.

Author checked the Git diff and existing APIs/test patterns, but did not execute Godot/GUT. Expected canonical discovery **721 tests** (one new test), with all suites passing in a single canonical run; actual discovery is authoritative. Preserve the review's historical 719/720 result, do not mark the new tests PASS until executed.

## Closure

1. Run targeted V08 (including real-control test), then the complete pinned standard wrapper without filters/bypasses. Re-run exact integration CI and authoritative parity against reviewed V0.9.4. If new coverage uncovers a genuine product defect, report the reproducible failure; do not weaken assertions or restore expensive hidden rebuilds.
2. Rebuild/audit the exact candidate Win64 ZIP and test actual PCK outside source. The old package evidence remains valid only for its own source SHA; record the new package identity and evidence.
3. Owner target device: actual exported executable, physical 1920x1080, both classes at 1x and late-wave 4x including Warden/Farm, audio and save/relaunch. CLI example from extracted package: `VOID-REBIRTH.exe --fullscreen --resolution 1920x1080 --log-file windows-rc.log`. Copy the log to the review evidence directory; editor F5 alone is not release acceptance. Report any residual hitch/fallback and seek explicit owner decision on deviations. UI/UX polish remains deferred.
4. No merge or tag until the canonical gate and target-device decision are resolved. After explicit owner integration approval, verify the exact main SHA and rebuild/test before V1.0 tagging.
