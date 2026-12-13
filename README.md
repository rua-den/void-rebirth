# VOID REBIRTH

A 2D Godot idle RPG in foundation development. The owner authorized **Phase 00 only** on 2026-12-13. This branch provides the F00 bootstrap candidate and the gated F01 contract plan; it does not contain a playable combat loop.

Repository documents are English. Owner conversation may be Vietnamese. Start with [current feature status](docs/features/INDEX.md), [owner decisions](docs/DECISIONS.md#owner-approval--2026-12-13), and [Phase 00 execution](docs/PHASE00_EXECUTION.md).

## Quick start

See the [game wiki](docs/wiki/README.md) for character designs, enemies, gameplay screenshots, and the development log.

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

A 960x540 window should show the VOID REBIRTH bootstrap title, readable startup details and colored panels, then close automatically after about five seconds. Keep the generated result/log and record the actual visible outcome, GPU driver and display details. Automated exit success alone does not complete this human observation.

## Current boundaries

Warrior and Mage will have separate character identities and progression ownership in this base. Same-character class switching is a recorded future preference. Combat, progression systems, persistence and monetization are not implemented by Phase 00.

F00 is [verified](docs/verification/F00-bootstrap.md), including the rendered smoke on the target Windows laptop; F01 executable work awaits Orchestrator dispatch. The [F01 core plan](docs/contracts/F01-core-v0.md) prepares the next bounded task. [AGENTS.md](AGENTS.md) and [CLAUDE.md](CLAUDE.md) share the same workflow and checks.
