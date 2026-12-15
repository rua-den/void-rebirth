# V0.9.8 Windows VM executable smoke

**PASS: the exact Win64 executable booted and exited normally on Windows x64 in headless mode.** This closes the basic Windows startup smoke only. No native desktop rendering, interactive gameplay, GPU performance, audio or save/relaunch was tested. The physical Full HD/RTX A1000 qualification remains **BLOCKED**; device-qualified V1.0 remains **HOLD** if that gate is retained.

- Tested source SHA: `0c32a60295c02c640a72317fcd20315882290c39` (the handoff, a docs-only descendant of implementation `9eface988f2f76f03e344130ab045959dd6e5181`). The job checks out this exact SHA, verifies a clean tree, and does not build from the workflow branch.
- Workflow only: `qa/windows-v098-exe-smoke` at [6b9a3461](https://github.com/rua-den/void-rebirth/blob/6b9a3461a321535624c624161abbfa5118d1d516/.github/workflows/qa-windows-v098.yml). No product changes, merge or tag.
- Native guest OS: GitHub-hosted Windows Server 2025 x64 VM (not Wine; not a physical GPU qualification). [Actions run 49329923787](https://github.com/rua-den/void-rebirth/actions/runs/49329923787), [job 151795961329](https://github.com/rua-den/void-rebirth/actions/runs/49329923787/job/151795961329): completed successfully.
- The required step returned success only after packaging unit tests, the source allowlist check and the pinned Godot release export/audit succeeded. It validated the fresh ZIP and every extracted payload SHA-256 (including EXE and PCK) against the receipt from this build. It then launched the packaged EXE itself, with the original PCK adjacent, via `--headless --verbose --quit-after 240`. The step required exit code 0 and a Godot 4.7.2 log with no matching runtime error lines. No editor or Linux substitute was used.
- This Windows-built distributable's ZIP SHA-256, observed in the [build job output](https://github.com/rua-den/void-rebirth/actions/runs/49329923787/job/151795961329): `9b78be07f8fec951d5b68635f25f627f828ad6aaaa27c3a7245519ea6e5d3c5c`. This is not the historical Linux-built ZIP hash. The fresh receipt and `hashes.txt` preserve the separate EXE and PCK hashes.
- [Raw evidence archive](https://github.com/rua-den/void-rebirth/actions/runs/49329923787/artifacts/16775263926): 35,912 bytes; archive SHA-256 `fdae55fd329015ba85c9817b4b2b997cf676908d4d95b28cab3b492e3cca1e83` (this is **the evidence archive hash**, not the package hash). Contains fresh receipt, package and payload hashes, OS facts, command/exit records, and build/import/export/audit/EXE logs. GitHub retains the archive until 2026-12-28; download for retention if needed.

| Criterion | Status |
|---|---|
| Win64 export and resource audit on Windows, exact source | PASS |
| ZIP and extracted payload hash checks | PASS |
| Win64 headless startup and clean process exit | PASS |
| Headful rendering, physical 1080p, Warrior/Mage play, timing, audible audio, save round-trip | NOT_RUN |
| Native target laptop performance and ink A/B | BLOCKED / NOT_RUN |
| Integration PR/CI, final integrated-main build and owner approval | OPEN |

See the [physical-device runbook](INDEPENDENT_WINDOWS_REVIEW.md) for the remaining test. Do not use this QA workflow as evidence of integration CI or a device-performance pass.
