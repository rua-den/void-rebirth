# V1 RC fix: independent Win64 export and Linux pack verification

**Build and export PASS. Windows execution/performance/audio NOT_RUN.** This closes the three generated `.import` audit rejections in the previous RC review, not the Windows device gate or owner integration decision.

| Identity | Exact pin |
| --- | --- |
| Candidate built | `06758273a69d48ada0e4af5a1d865305b467b5a6` |
| Fix commit | `091ed70a1f57da9b9d01eac5189167221f1ea0f9` |
| Previous failed RC | `6ae869a6386e9461c7ff0541fcd6e1f22187ae9c` |
| Main | `029915647a2eb513ce675f76816e5087f088eeca` |
| Godot/host | `4.7.2.stable.official.ed1daf0bf`, Linux x86-64; Compatibility llvmpipe/X11 for the rendered PCK check |
| Official cached TPZ | SHA-256 `f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011` |

## Checks

- `python tools/release/test_build_windows.py`: **6/6 PASS** from actual checkout. All three expected generated import sidecars are admitted only for their selected importer-backed source assets. Orphan, wrong case/path, excluded source, scripts and JSON sidecars are rejected by the committed tests.
- `python tools/release/build_windows.py --check-only`: **PASS**, all 401 staged source paths and hashes identical to the prior RC. Main is an ancestor and a dry-run merge against it produces the exact candidate tree. No game, assets, project settings or gameplay test change since independently reviewed V0.9.4; the previous 709/709 Linux run is historical, not a claim to fresh final-integration CI.
- `python tools/release/build_windows.py --godot /usr/local/bin/godot`: **PASS, unmodified code**. Clean import, Win64 x86-64 PE, separate PCK, completed receipt and valid distributable ZIP. All 422 export-audit entries match the prior inventory. The original three metadata files are admitted with their exact source path. Both live-motion JSON hashes match; docs, tests, tools, add-ons, debug and audition scenes are absent. The two independently built packs are not asserted to be byte-identical.
- **Actual shipped-in-ZIP PCK on Linux: PASS.** Extracted outside the checkout. Verified its SHA-256 and both raw JSONs from inside the PCK (not just from the resource-audit ZIP). Started the normal scene, exercised the live 15-bone Warrior Slash I and Mage Cast, equipped tier-2 Ironbound Mail on each via the application facade, pressed normal Quit, relaunched and switched classes. The two independent loadouts restored correctly. Scripted presentation cues with fixture-admitted items test pack contents and persistence, not gameplay timing or Windows behavior. The Linux Dummy-audio run reported an ObjectDB warning on rapid shutdown, also seen on the full source-tree control in the prior review; clean save/reload succeeded. Native audible playback still needs verification. [Godot framebuffer evidence](rc-fix-evidence/rc-pck-reloaded-720p.jpg).

## Build artifacts and decision

The unsigned package contains `VOID-REBIRTH.exe`, `VOID-REBIRTH.pck`, and `PLAY.txt`. Deliver the verified game ZIP privately as **VOID-REBIRTH-win64-RC-0675827.zip**. Renaming does not change the bytes. Do not use the old diagnostic ZIP or commit game archives/templates to Git.

- ZIP SHA-256: `4efde73db8dc463b3fd33fc0712981e83aee29a0354ee4865832d10aa1f5d8b7`.
- EXE SHA-256: `d34d36f3be1a6c49c56525ae86469b92e4f417ddf0b43cf00dd80c385c4b0562`.
- PCK SHA-256: `7907a42fd3ef969e4707be1a438a8a5c1dabd6505a89e22a09341a11f44e44df`.
- [Receipt](rc-fix-evidence/receipt.json), [machine-readable summary](rc-fix-evidence/summary.json), [execution logs](rc-fix-evidence/execution.zip).

**Recommended next step:** owner device smoke and owner-approved PR with integration CI, then merge. GitHub's existing workflow verifies Linux source/tests; it does not run the Windows package builder or execute the EXE. The packaging check above is separate. No open main-targeting PR or exact-head CI run was found at this check. After integration, rebuild from the exact merged SHA and verify that EXE on the owner laptop before tagging/shipping. No merge, tag or art change performed.

Device smoke: extract all files together outside the checkout, use a separate Windows test account (or back up the existing profile), launch the unsigned EXE, check both classes and audible sound, equipment and save after normal Quit/relaunch, alt-tab/minimize/restore/manual pause, and 720p/1080p frame times in standard and Warden waves. Report the exact package SHA with observations. Do not infer Windows PASS from the Linux PCK test.
