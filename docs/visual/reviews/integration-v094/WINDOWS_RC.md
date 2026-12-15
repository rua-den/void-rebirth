# V1 source release candidate — Windows x64 export and target-device gate

Status: **source reviewed; original packaging audit FAIL, narrow fix awaiting native export rerun; Windows run NOT_RUN**.
See [RC independent review](RC_INDEPENDENT_REVIEW.md) for the reproducible failure.
The official template, cold import, Win64 PE/PCK and resource ZIP export worked;
the original script rejected three generated asset .import sidecars. The
corrected audit requires each sidecar's exact source to be selected and its
extension to be importer-backed. No runtime allowlist expansion, gameplay
change, or approval of the diagnostic binary. A new committed-build pass is required.
Freeze V0.9.4 character dimensions, original floor and combat. No release tag,
owner approval or merge is implied. V0.9.4 independent review (709/709,
eight identical traces) is historical evidence for the game code, not for the
new packaging workflow. Read [independent review](INDEPENDENT_REVIEW.md).

## Build

Run from a clean exact committed checkout with Git and Python 3.12.
The script supports Windows x64 or Linux x86_64 as build hosts.

```powershell
python tools/release/test_build_windows.py
python tools/release/build_windows.py --check-only
python tools/release/build_windows.py
```

The first command exercises the allowlist/audit policy using synthetic data;
the second checks the real committed source inventory offline. The third
uses the existing checksum-pinned Standard Godot 4.7.2 installer (no GUT
needed for export), and downloads the official Standard export template TPZ
(~1.28 GB, cached under .tools/cache). The SHA-256 is pinned from the
Godot release API in tools/release/windows_templates.json. It extracts only
the required Windows x86-64 release template. To reuse a downloaded TPZ,
pass --templates-archive with its path; the archive is still verified. If
using an existing exact-version Standard Godot console executable, pass
--godot with its path; the version and binary hash are recorded, but the
external executable is not archive-authenticated by this script.

The tracked export preset targets Windows Desktop x86_64 with separate PCK,
GL Compatibility inherited from project.godot, no signing or external resource
editor. The build stages the committed project, not the checkout/editor
cache. The allowlist keeps runtime game/assets formats and explicitly
retains the six production-lab scripts and two motion JSONs that the live
rig imports. It excludes documentation, tests, tools, GUT, QA media,
debug/preview scenes and audition-only lab scripts. Authored asset files
are retained conservatively because some are loaded by path at runtime.
Do not export directly from the full development checkout; that bypasses
the staging allowlist.

Output: artifacts/release/<exact-source-sha>/VOID-REBIRTH-win64.zip.
Extract all payload files together; the executable requires its adjacent
PCK. Only that ZIP is the game distributable. The directory also contains
receipt.json, import/export/audit logs and a separate same-preset resource
audit ZIP (not part of the game ZIP). The audit compares both raw motion
JSON hashes against committed inputs and rejects unapproved resource paths.
PE architecture and PCK magic are checked. This is an export/inventory
gate, not proof that the Windows executable ran or that separate ZIP/PCK
bytes are identical. Exact package, executable, PCK and template hashes
are recorded. Fixed ZIP timestamps and pinned inputs support repeatable
builds; do not claim bitwise-identical independent exports until measured.

## Exact-package acceptance (owner laptop)

Use a dedicated Windows test account if possible: the project uses a custom
user data directory named void-rebirth. Back up existing saves before testing;
never overwrite/delete the owner's real profile for a clean-save check.
Extract into a fresh directory **outside the repo** and verify the ZIP and
EXE SHA-256 against receipt.json. Launch VOID-REBIRTH.exe, not Godot editor.
Keep all exported DLLs and the PCK alongside the EXE.

| Gate | Evidence required | Current |
|---|---|---|
| Source allowlist and pack build | Offline checks, clean import, exact commit, no error logs, PE/PCK, same-preset audit and receipt | NOT_RUN |
| Native executable | Fresh profile: launch, select Warrior, move/slash, Mage cast, equip/unequip, death/retry, quit | NOT_RUN |
| Persistence | Copied compatible save: continue, save, quit/relaunch, switch class; preserve original backup | NOT_RUN |
| Target performance | RTX A1000 4 GB, 720p/1080p, 1x/4x, ordinary and Warden; actual frame-time samples, driver/display and method | NOT_RUN |
| Focus/audio | Alt-tab/minimize/restore, manual pause and audible hit/cast/music/SFX as applicable; record observations | NOT_RUN |
| Art | Owner accepts V0.9.4 silhouette; residual card/floor contrast deferred to V2 | PENDING |
| Integration | Explicit owner decision, reconcile main, final integration SHA/source regression, build/test final SHA before shipping/tag | PENDING |

Compare actual runtime against the existing project acceptance criteria; do
not invent FPS or substitute Linux llvmpipe footage for device evidence.
A clean source launch, Linux resource pack run or unsigned PE file alone is
not Windows acceptance. Preserve evidence outside the distributable.

If the staging check finds a dependency excluded by the allowlist, report
the exact path and add only the needed runtime resource; do not broaden to
docs/tests or change gameplay to pass packaging. If a pack or export command
fails, keep its logs; an incomplete receipt is not a valid candidate. Rebuild
from a fresh output directory after preserving the failed receipts.
