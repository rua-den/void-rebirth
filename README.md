# VOID REBIRTH

A 2D idle RPG built in Godot. On **`develop/v1.0.1`**, start as Base, open the Pack and equip one of five trial weapons. Clear 30 waves to defeat the Hollow Warden. At level 30 with the boss cleared, you can make a permanent Rank I choice. The W2 playtest shows the resulting profession in a read-only preview.

Open `project.godot` with Godot 4.7.2 Standard and press **F5**. Normal launch uses the same W2 reward profile. See the [player guide](docs/wiki/README.md), [current status](docs/maintenance/FINAL_STATUS.md) and [recovery guide](docs/maintenance/RECOVERY_GUIDE.md).

**Foundation history.** V1 Foundation merged into main at `3399c3c8bf93ce489fe6d6a9b82e488f4b9c0158`. [CI](https://github.com/rua-den/void-rebirth/actions/runs/49465088821) passed. Public release remains on hold. The stock renderer is the default and atlas flags are opt-in. See the [roadmap](docs/ROADMAP.md), [architecture](docs/ARCHITECTURE.md) and [acceptance ledger](docs/MVP_ACCEPTANCE.md).

See the [game wiki](docs/wiki/README.md) for character designs, enemies, screenshots, and the development log. The [feature index](docs/features/INDEX.md) and [MVP acceptance checklist](docs/MVP_ACCEPTANCE.md) track implementation, merge evidence, and open checks.

## Quick start

Prerequisites: Git, Python 3.12, and Windows x64 or Linux x86_64. From this checkout:

```text
python tools/bootstrap/setup.py --engine
python tools/bootstrap/check.py
```

Setup installs checksum-pinned **Godot 4.7.2 Standard** and **GUT 9.7.1** into ignored tool/dependency directories. It does not install paid services or gameplay assets. If the approved engine is already installed, omit `--engine` and provide `--godot <executable>` to the check command; see [executable discovery](docs/PHASE00_EXECUTION.md#commands-and-executable-discovery).

On the target Windows laptop, also run:

```text
python tools/bootstrap/check.py --rendered
```

A bootstrap window should show the VOID REBIRTH title, readable startup details, and colored panels, then close automatically after about five seconds. Keep the generated result and log together with the visible outcome, GPU driver, and display details.

## Play on Windows

Start the class selection menu with the pinned Godot executable after setup:

```powershell
.tools\godot\Godot_v4.7.2-stable_win64_console.exe --path .
```

## Debug arena

Launch the development arena directly on Windows after setup:

```powershell
.tools\godot\Godot_v4.7.2-stable_win64_console.exe --path . res://game/presentation/debug/first_combat/first_combat.tscn
```

Use `1` for Warrior, `2` for Mage, `R` to retry, `Space` to pause, and `F` to change speed. [Prototype evidence](docs/verification/DEMO1-F12.md)

## Windows release candidate

For an isolated Win64 export from an exact clean commit (not the developer checkout's editor cache):

```powershell
python tools/release/test_build_windows.py
python tools/release/build_windows.py --check-only
python tools/release/build_windows.py
```

See the [release candidate build and device checklist](docs/visual/reviews/integration-v094/WINDOWS_RC.md). The build downloads the checksum-pinned Godot Standard export templates (~1.28 GB) unless supplied with `--templates-archive`. Only the generated game ZIP is distributable; keep audit logs separate. Packager and policy tests are integrated; the exact foundation Win64 export, resource audit and native device acceptance remain release qualification work. Do not distribute an older RC as the current V1 build. See the [current ledger](docs/MVP_ACCEPTANCE.md).

## Development log (F5)

On the bugfix playtest branch, F5 writes an ignored local log to
[`docs/playtests/playtest-local.log`](docs/playtests/README.md). Quit normally,
then attach that file or paste the relevant lines when reporting a bug.
Do not overwrite the historical tracked `docs/playtests/latest.log`. Exported
games keep their normal user-data log location.
