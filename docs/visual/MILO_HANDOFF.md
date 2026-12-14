# Milo — V1 source release candidate packaging gate (no further art iteration)

Owner requested processing the new V0.9.4 review. Freeze the lean V0.9.4 silhouette and original floor; no more width, rim, card or environment changes in V0.9. Defer residual Warden floor/card contrast to V2. **Independent source QA passed; packaging implementation and Windows runtime are NOT_RUN. Owner art acceptance and main merge remain PENDING.**

- Branch: `feature/production-character-lab`
- Game implementation reviewed: `3a832b04fbfc8bb05b2431bf439cbbe8cc467413` — [709/709 Linux, eight identical traces, bounded visual PASS](reviews/integration-v094/INDEPENDENT_REVIEW.md).
- Packaging implementation: `e3b265dd547828397cce49cfe510c4b4e50f9261`; a docs-only descendant is acceptable for packaging if its actual exact SHA is recorded in the receipt.
- Main must remain `029915647a2eb513ce675f76816e5087f088eeca`. Confirm ancestry again before any owner-approved integration.
- Read [Windows RC instructions and checklist](reviews/integration-v094/WINDOWS_RC.md), [release handoff](reviews/integration-v094/RELEASE_HANDOFF.md), [canonical workflow](../REVIEW_HANDOFF.md).

## Independent verification tasks

1. Review the five-path packaging commit; no game, asset, character lock, project settings, test suite or save change. Run Python offline policy tests and real committed source staging check:
   - `python tools/release/test_build_windows.py`
   - `python tools/release/build_windows.py --check-only`
   Author independently counted 401 selected source blobs from the committed tree and verified all eleven required paths exist, no docs/test/tool/addon root admitted. This was a connector-side inventory check only; neither Python command was executed by the author.
2. Run `python tools/release/build_windows.py` using the pinned Standard Godot 4.7.2 toolchain. Standard export template TPZ digest is pinned from the official release API; use an existing verified archive if available (download ~1.28 GB). Validate fresh stage, clean import, no parse/missing-resource errors, release Win64 x86_64 PE, separate PCK, and same-preset resource ZIP audit. Confirm both live motion JSON hashes match source and QA/docs/lab entries are excluded. Keep logs, receipt and exact ZIP/EXE/PCK hashes. If an existing needed runtime dependency is excluded, report exact path; do not fix by broadening to docs or changing gameplay. A resource-audit ZIP is not proof of actual PCK byte identity or Windows execution.
3. If a Linux build is possible, additionally launch the actual exported PCK outside the source tree with the pinned Linux Godot and isolated user data, confirm actual rig initialization/Slash/Cast and save profile. Do not call it a Windows executable test. If a build fails, keep failure logs and mark FAIL or BLOCKED; do not claim an artifact exists unless built.
4. Owner Windows device gate: exact unsigned EXE/PCK package outside the repo, fresh and copied test saves, Warrior/Mage, combat, equip/unequip, retry, relaunch/class switching, ordinary/Warden at 720p/1080p 1x/4x, actual frame times on RTX A1000 4GB, focus/minimize/restore/pause and human audio. If Windows unavailable, leave target gates NOT_RUN and give the owner exact build/package instructions. Do not modify real owner saves. Preserve QA separately from distributable.
5. Report source QA separately from pack QA and device QA, exact commands/exit codes/SHA and artifact locations under `docs/visual/reviews/integration-v094/`. Do not commit large executable/template archives to Git. Source regression history remains intact; re-run source tests on final approved integration SHA. No merge, tag, version declaration or new art changes until explicit owner decision.

Author cannot execute Godot or clone the repository in the current runtime; packaging tests/build are NOT_RUN. Preserve the reviewed V0.9.4 evidence, and keep the V0.9.3 floor study for V2.
