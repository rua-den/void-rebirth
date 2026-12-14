# Interactive playtest: packaged VOID REBIRTH RC

**PASS for captured Linux release-runtime gameplay and save/reload. Win64 EXE and target laptop NOT_RUN.** This is actual captured gameplay from the published RC data pack, not editor footage, a presentation fixture, or a simulated replay. No gameplay script or save values were injected or edited.

## Identity and setup

- Source RC `06758273a69d48ada0e4af5a1d865305b467b5a6`; [independent export verification](RC_FIX_REVIEW.md) at `303f64ee350bedb028420ed275f04d7a63a48031`.
- Package ZIP SHA-256: `4efde73db8dc463b3fd33fc0712981e83aee29a0354ee4865832d10aa1f5d8b7`. Unpacked exact adjacent `VOID-REBIRTH.pck` SHA-256 `7907a42fd3ef969e4707be1a438a8a5c1dabd6505a89e22a09341a11f44e44df`. The Windows EXE was not launched.
- Linux runner: official Standard `templates/linux_release.x86_64`, extracted from the same checksum-pinned Godot 4.7.2 TPZ. Runner SHA-256 `d9f79ab89b5ae369aeed11c6052d402e8218cd503bf85b4a235f9c30c46a7c63`. Standalone release executable loads the same-named PCK beside it; no editor, no test harness, no path override. Linux X11/OpenGL Compatibility and software llvmpipe. Screen 1280×720, captured X11 framebuffer plus real Linux PulseAudio monitor. 24 fps recording is not a performance measurement.
- Isolated fresh save folder; only real menu, inventory, speed and pause controls clicked via X11 mouse/keys. Game combat is automatic by design. No owner's save was touched.

## What worked

| Segment in [recording](rc-play-evidence/VOID-REBIRTH-RC-0675827-Playtest.mp4) | Result |
| --- | --- |
| 0:00–0:13 | Fresh Warrior profile, normal menu → arena, real Wave 1 auto-combat at 1×. |
| 0:13–0:37 | Opened inventory, equipped earned Rusted Blade in Wave 2, switched to 4×, played into Wave 4, paused/resumed, then Stop / Save & Menu. |
| 0:37–1:01 | Relaunched a new process: Warrior's level 3 and its equipped weapon restored; then switched to fresh Mage and saw actual spell casts at 1×. |
| 1:01–1:09 | Mage fought at 4×, reached level 3 and saved. |
| 1:09–1:16 | Second relaunch and real class switching; both level-3 profiles retained. |

Normal Quit returned exit code 0 for all three successful runs. Final isolated profile evidence: Warrior level 3 with Rusted Blade equipped, resume checkpoint wave 5; Mage level 3, resume checkpoint wave 4 and four loot entries in its separate inventory. “Checkpoint wave” is the next resume wave, not a claim to have cleared it on-screen. No Godot script/resource errors in the recorded sessions. VSync warning from software X11 driver is environmental. Recorded audio is non-silent game output, not a native Windows audio check. [Screenshots](rc-play-evidence/playtest-stills.jpg) and [inputs/media/save summary](rc-play-evidence/proof.zip).

## Merge scope

This is repeatable evidence that the corrected RC's exported PCK preserves the shipped gameplay path. It supports opening the source PR and reviewing the recorded behavior. Keep GitHub integration CI, owner approval and native Windows validation separate. Exact post-merge Win64 EXE launch, frame times, audio and focus/minimize on the RTX A1000 laptop remain required before tagging/shipping. Warden/Farm was checked in the earlier V0.9.4 review; this capture does not claim a new Warden run. No merge or tag was performed.
