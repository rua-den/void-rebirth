# V0.9.8 independent Win64 release gate

**Device verdict: BLOCKED. Release recommendation: HOLD V1.0.** No native Windows machine was available to the reviewer. No EXE launch or Windows benchmark took place. This is an access blocker, not a measured V0.9.8 regression.

## Source and evidence reviewed

- Repository: `rua-den/void-rebirth`. At verification start, `feature/production-character-lab` was exactly the requested handoff, `0c32a60295c02c640a72317fcd20315882290c39`. The diff from implementation `9eface988f2f76f03e344130ab045959dd6e5181` was limited to review documentation and evidence under `docs/visual/`. No runtime or packaging input changed in the two commits.
- `main` was `029915647a2eb513ce675f76816e5087f088eeca`, an ancestor of the handoff (98 ahead, 0 behind). No open PR for this head, workflow run or combined status was returned for the handoff SHA. Integration CI is **OPEN**, not PASS.
- Reviewed the [active assignment](https://github.com/rua-den/void-rebirth/blob/0c32a60295c02c640a72317fcd20315882290c39/docs/visual/MILO_HANDOFF.md), [Windows build checklist](../../integration-v094/WINDOWS_RC.md), [playtest log guide](../../../../playtests/README.md), [review workflow](../../../../REVIEW_HANDOFF.md) and [prior independently executed results](../EXECUTION_SUMMARY.json).
- Prior result at implementation SHA `9eface988…`: 721/721 canonical tests, eight matching combat traces, Win64 export/same-preset audit PASS, packaged PCK save/relaunch PASS **on Linux**. The prior package SHA-256 is `2ac73d95b8a1ef29b3164b3aacd0c205b02eecfbb629f97d5ba9e8c160a06b57`. Do not use that historical hash to validate a build from the handoff; use its new receipt. No new build/package/hash/raw device log was produced by this review.
- The old Warrior editor log (pre-ink `037ed3ab…`, 51.48 weighted FPS at 4× Farm, 1860×1046) is a reason to prioritize that scenario, not a comparable native 1080p result or evidence about the cost of V0.9.8 ink.

| Criterion | Status |
|---|---|
| Handoff pin, production freeze and main ancestry | PASS |
| Access to Windows x64 / RTX A1000 Laptop GPU | BLOCKED |
| Native Windows build, audit receipt and fresh ZIP/EXE/PCK hashes | NOT_RUN |
| Exact packaged EXE startup and Warrior/Mage lifecycle, independent saves and relaunch | NOT_RUN |
| Physical 1920×1080, 1×/2×/4×, late waves, Warden/enrage and sustained Farm | NOT_RUN |
| Matched ink on/off; visible attack/contact/death timing; real audio; alt-tab/restore | NOT_RUN |
| Integration PR/CI, exact integrated-main build, explicit owner approval | OPEN |

## Local runbook (Windows PowerShell)

Use the target RTX A1000 laptop, plugged in, a dedicated Windows test account (preferred), and a real 1920×1080 display. Keep original saves untouched. Run from an existing repository checkout. The detached worktree leaves developer files and the current branch alone. If the branch has advanced, first inspect that range; if it touches runtime or build inputs, agree on the replacement SHA and rerun affected gates. If it is only this review or other verified docs-only descendants, keep the explicit handoff pin below.

```powershell
$sha = '0c32a60295c02c640a72317fcd20315882290c39'
$root = Join-Path $env:LOCALAPPDATA "VoidRebirth-QA\$($sha.Substring(0,8))"
$checkout = Join-Path $root 'source'
$evidence = Join-Path $root 'evidence'
$game = Join-Path $root 'game'
if (Test-Path $root) { throw 'Preserve the old run; choose a fresh QA root.' }
git fetch origin
if ($LASTEXITCODE) { throw 'Fetch failed' }
$remote = git rev-parse origin/feature/production-character-lab
if ($LASTEXITCODE -ne 0 -or -not $remote) { throw 'Remote branch not found' }
git log --oneline "$sha..$remote"
git diff --stat "$sha..$remote"
if (git diff --name-only "$sha..$remote" | Where-Object { $_ -notlike 'docs/visual/*' }) { throw 'Non-review changes: re-pin before testing' }
git merge-base --is-ancestor $sha $remote
if ($LASTEXITCODE) { throw 'Branch no longer descends from handoff' }
New-Item -ItemType Directory -Force $evidence | Out-Null
git worktree add --detach "$checkout" $sha
if ($LASTEXITCODE) { throw 'Worktree failed' }
Set-Location $checkout
if ((git rev-parse HEAD) -ne $sha -or (git status --porcelain)) { throw 'Wrong SHA or dirty worktree' }

py -3.12 --version
if ($LASTEXITCODE) { throw 'Python 3.12 required' }
$steps = @('tools/release/test_build_windows.py', 'tools/release/build_windows.py --check-only', 'tools/release/build_windows.py')
for ($i = 0; $i -lt $steps.Count; $i++) {
    $stepArgs = $steps[$i] -split ' '
    & py -3.12 @stepArgs 2>&1 | Tee-Object -FilePath (Join-Path $evidence "build-$i.log")
    $rc = $LASTEXITCODE
    "$($steps[$i]) exit=$rc" | Add-Content (Join-Path $evidence 'execution.txt')
    if ($rc -ne 0) { throw "Build step $i failed" }
}

$out = Join-Path $checkout "artifacts\release\$sha"
$zip = Join-Path $out 'VOID-REBIRTH-win64.zip'
$receipt = Get-Content (Join-Path $out 'receipt.json') -Raw | ConvertFrom-Json
if ($receipt.source_sha -ne $sha -or $receipt.status -ne 'EXPORT_AND_SAME_PRESET_AUDIT_PASS_WINDOWS_RUNTIME_NOT_RUN') { throw 'Wrong receipt or failed audit' }
Copy-Item (Join-Path $out 'receipt.json') $evidence
Copy-Item -Path (Join-Path $out '*.log') -Destination $evidence
$zipHash = (Get-FileHash -Algorithm SHA256 $zip).Hash
if ($zipHash -ne $receipt.package_sha256) { throw 'ZIP hash mismatch' }
"ZIP $zipHash" | Set-Content (Join-Path $evidence 'hashes.txt')
Expand-Archive -LiteralPath $zip -DestinationPath $game
foreach ($member in $receipt.payload_sha256.PSObject.Properties) {
    $hash = (Get-FileHash -Algorithm SHA256 (Join-Path $game $member.Name)).Hash
    if ($hash -ne $member.Value) { throw "Payload hash mismatch: $($member.Name)" }
    "$($member.Name) $hash" | Add-Content (Join-Path $evidence 'hashes.txt')
}

Set-Location $game
Start-Process -FilePath '.\VOID-REBIRTH.exe' -ArgumentList "--fullscreen --resolution 1920x1080 --log-file `"$evidence\warrior-on-r1.log`"" -Wait
# Restore the same QA starting save/checkpoint with the game closed.
Start-Process -FilePath '.\VOID-REBIRTH.exe' -ArgumentList "--fullscreen --resolution 1920x1080 --log-file `"$evidence\warrior-off-r1.log`" -- --no-player-ink" -Wait
```

### What to run and return

1. Record OS build, GPU/driver, AC and power mode, native display and drawable sizes, scaling/refresh, renderer and VSync/FPS cap. Confirm the log has both `[PERF]` and `[PERF_WORK]`. If the absolute log argument did not work, copy the engine log immediately after each normal quit, before another launch. Do not substitute F5 or the logical viewport size.
2. Play both classes with ink **on** (shipping default), ordinary and dense Farm at 1×/2×/4×, waves 24–30 and Warden/enrage; mark earned vs checkpoint. Match **on/off** at 1× and dense 4× by class, seed, gear, wave, checkpoint, camera, drawable size and conditions. After warmup, aim for at least 120 s steady dense 4× per class/variant and repeat in alternating order when possible. Keep video captures out of scored timing runs where practical; note any capture overhead. Do not downgrade scene or simulation to meet the target.
3. Observe real menu, Run/Slash/Cast, contact/death timing, equip/unequip, inventory, pause/resume, retry, leave, normal quit/relaunch, separate class persistence, audible music/SFX and alt-tab/minimize/restore. Include native screenshots or an uncut clip and note any cases not exercised.
4. Keep original receipt, hashes and logs for review. For each segment report time window, context, frames/elapsed seconds (weighted FPS), per-window P95/P99, max interval, >33 ms count/rate, draw calls, nodes/enemies/dying/FX, pipeline time, steps/s, UI rebuilds, contact queue/fallback deltas and cache/errors. Do not combine window percentiles as if they were raw intervals. Keep warmup/loading/focus changes separate and visible. Target is approximately 60 FPS with stable pacing, without inventing a tolerance; 4× should remain authoritative (~240 steps/s).
5. Return the above evidence under this review directory or via a private share. Check logs/screenshots for personal paths or identifiers before publishing; preserve originals privately. Do not commit saves, caches, binaries or archives. Do not replace the existing F5 log. An independent reviewer should verify the receipt/log linkage, recompute the metrics and report PASS/FAIL for each scenario.

**Release blocker:** obtain exact Win64 native evidence and hardware/owner acceptance; then clear integration and requalify the eventual integrated-main build. Keep the approved V0.9.8 scope frozen while data is missing. Minor diagonal stepping and broader UI/UX polish are deferred, not a reason to start redesign work. No production code, main or tags were changed.
