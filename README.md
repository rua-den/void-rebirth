# VOID REBIRTH

**Art generation and integration** · Start with the [art intake guide](docs/art/README.md). Use the exact skill ID and offline gallery for skill tiles. Use the production art skill for registered game assets.

A 2D idle RPG built in Godot. Start as Base, open the Pack and equip one of five trial weapons. Defeat the Hollow Warden in Area 01 to open Area 02, then work toward the Quarry Colossus in Area 03. Reach level 30 and save the Foundation Boss clear to choose a permanent Rank I profession. All five professions can fight in Areas 01–03. All five professions have live skills from level 31. Open **Skill Tree** to spend points and equip up to two active skills. [Wave 5 playtest notes](docs/v1.0.1/W5_PLAYTEST.md) include the class roster, combat changes and limits.

Open `project.godot` with Godot 4.8 Standard and press **F5**. Normal launch uses the same reward profile. The [playtest status](docs/maintenance/FINAL_STATUS.md) covers the live build and verification. The [game wiki](docs/wiki/README.md) preserves the earlier W2 player guide, character designs, screenshots and development log.

**Foundation history.** V1 Foundation merged into main at `3399c3c8bf93ce489fe6d6a9b82e488f4b9c0158`. [CI](https://github.com/rua-den/void-rebirth/actions/runs/49465088821) passed. Public release remains on hold. The stock renderer is the default and atlas flags are opt-in. See the [roadmap](docs/ROADMAP.md), [architecture](docs/ARCHITECTURE.md), [feature index](docs/features/INDEX.md) and [acceptance ledger](docs/MVP_ACCEPTANCE.md).

## Quick start

Prerequisites: Git, Python 3.12, and Windows x64 or Linux x86_64. From this checkout:

```text
python tools/bootstrap/setup.py --engine
python tools/bootstrap/check.py
```

Setup installs checksum-pinned **Godot 4.8 Standard** and **GUT 9.7.1** into ignored tool/dependency directories. It does not install paid services or gameplay assets. If the approved engine is already installed, omit `--engine` and provide `--godot <executable>` to the check command; see [executable discovery](docs/PHASE00_EXECUTION.md#commands-and-executable-discovery).

On the target Windows laptop, also run:

```text
python tools/bootstrap/check.py --rendered
```

A bootstrap window should show the VOID REBIRTH title, readable startup details, and colored panels, then close automatically after about five seconds. Keep the generated result and log together with the visible outcome, GPU driver, and display details.

## Play on Windows

Launch the playtest with the pinned Godot executable after setup. The shared W2 and W3 playtest save folder is `user://saves_v101/w2_reward_playtest/`. An existing W1 profile stays in `user://saves_v101/`. If you have only played W1, the current playtest starts with a fresh Base character. Back up the playtest save folder before switching revisions. Pre-W3 builds can reject a profile with learned Rank I skills.

```powershell
.tools\godot\Godot_v4.8-stable_win64_console.exe --path .
```

## Debug arena

Launch the development arena directly on Windows after setup:

```powershell
.tools\godot\Godot_v4.8-stable_win64_console.exe --path . res://game/presentation/debug/first_combat/first_combat.tscn
```

Use `1` for Warrior, `2` for Mage, `R` to retry, `Space` to pause, and `F` to change speed. [Prototype evidence](docs/verification/DEMO1-F12.md)

## Windows release candidate

For an isolated Win64 export from an exact clean commit (not the developer checkout's editor cache):

```powershell
python tools/release/test_build_windows.py
python tools/release/build_windows.py --check-only
python tools/release/build_windows.py
```

The build downloads the checksum-pinned Godot 4.8 Standard export templates (~1.35 GB) unless supplied with `--templates-archive`. It writes an unsigned Windows playtest ZIP, a resource audit and a receipt for the source commit. Keep the audit and receipt with the test evidence. Native Windows runtime and device acceptance remain separate gates. See the [Windows device checklist](docs/visual/reviews/integration-v094/WINDOWS_RC.md) and [acceptance ledger](docs/MVP_ACCEPTANCE.md).

## Development log (F5)

On the bugfix playtest branch, F5 writes an ignored local log to
[`docs/playtests/playtest-local.log`](docs/playtests/README.md). Quit normally,
then attach that file or paste the relevant lines when reporting a bug.
Do not overwrite the historical tracked `docs/playtests/latest.log`. Exported
games keep their normal user-data log location.
