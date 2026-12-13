# VOID REBIRTH

A 2D Stickerman idle RPG built in Godot. Choose a Warrior who pursues enemies in melee or a Mage who casts from the center of the arena. The first conquest spans 30 waves and ends with the Hollow Warden.

See the [game wiki](docs/wiki/README.md) for character designs, enemies, screenshots, and the development log. The [feature index](docs/features/INDEX.md) and [MVP checklist](docs/decisions/DELEGATED-2026-12-13.md#mvp-playable-definition-morning-acceptance) track implementation and acceptance.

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
