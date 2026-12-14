# V0.9.8 Windows arena and canonical regressions

Tested source: `0c32a60295c02c640a72317fcd20315882290c39`. Windows Server 2025 x64 GitHub-hosted VM; no RTX A1000 qualification. Workflow changes are isolated on `qa/windows-v098-exe-smoke`; production and main are untouched.

| Check | Result | Evidence and limit |
|---|---|---|
| Full default Windows regression wrapper, including the canonical 30-wave boss/Farm scenario | PASS | [Canonical job](https://github.com/rua-den/void-rebirth/actions/runs/49332628612/job/151805673601), exit 0, automation PASS; device feature verdict BLOCKED. F07 uses a strong deterministic debug player, not a balance or throughput benchmark. |
| Win64 EXE normal headless launch | PASS | [Packaging job](https://github.com/rua-den/void-rebirth/actions/runs/49333198275/job/151807752366): clean export/audit, receipt hash validation, log and exit 0. |
| EXE normal graphical menu startup on VM | Menu loaded; clean graphical/audio acceptance NOT PASS | Actual main scene loaded; the VM lacked OpenGL 3.3 and Godot switched to ANGLE. WASAPI initialization failed and audio fell back to Dummy. This does not reproduce an RTX A1000 failure. |
| EXE with the external arena script | NOT_RUN as a game-flow proof | This release binary followed normal startup and never emitted the external script markers; watchdog timed it out. Do not conflate this with a game startup hang. |
| Exact exported PCK on pinned Windows Godot | PASS, scripted headless | Two launches verified Warrior `slash_1` and Mage `cast`, 15 bones, 1×/2×/4× selector calls plus 30 manual ticks per class and setting, pause/resume, equip tier-2 armor, normal Quit, then each class's armor persisted on relaunch. This is not live timing between frames or a human playthrough. |
| Audible output and physical desktop 1080p Farm A/B at 4× | NOT_RUN / BLOCKED | VM evidence does not close the target device gate. |

On arena job rerun, the freshly verified package SHA-256 was `c5d5da54107aeea14aaf196a640fc1fb6b330714d0d4ab4d1450e77693efeb27`, EXE SHA-256 `d34d36f3be1a6c49c56525ae86469b92e4f417ddf0b43cf00dd80c385c4b0562`, PCK SHA-256 `d528d0a3b035a6a50f2331f606a548cda2e8e4535c54d965ed978c86b8bb33d6`. The earlier package had a different PCK/ZIP hash despite the same commit. Do not assert byte-for-byte reproducible export; each job validated its own exact receipt and adjacent payload.

Raw proof: [arena job logs, receipt and hashes](https://github.com/rua-den/void-rebirth/actions/runs/49333198275/artifacts/16782200061) (archive SHA-256 `3d72d6f9227f45443544614d1918ee31e472b299ea18af8c9a69741ba4be89de`), [canonical logs/JUnit/results](https://github.com/rua-den/void-rebirth/actions/runs/49332628612/artifacts/16779070971). An initial arena job failed before execution on PowerShell here-string parsing; the completed packaging job fixed only how the verifier is passed to PowerShell. No implementation change. **Release recommendation remains HOLD if requiring native 1080p gameplay, audio and Farm performance.** No merge or tag.
