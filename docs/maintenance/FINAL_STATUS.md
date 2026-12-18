# W2 owner playtest status · 18 December 2026

**Use [develop/v1.0.1](https://github.com/rua-den/void-rebirth/tree/develop/v1.0.1) for development and owner playtest.** The earlier consolidation checkpoint is `c22ca69b81e6ef7af81f325b8e9867ca9704decb`; the W2 presentation changes below build on [`a8828aae`](https://github.com/rua-den/void-rebirth/commit/a8828aae22b438f5be265db4411eba10cd1a3de2). Resolve its exact tip with `git rev-parse HEAD` and check the matching [Actions run](https://github.com/rua-den/void-rebirth/actions/workflows/bootstrap.yml?query=branch%3Adevelop%2Fv1.0.1) and export receipt before using a package. Public release, merging to main and W3 remain on hold.

## Start on Windows

Use a new folder so existing checkouts and local changes stay intact. These commands install the pinned Godot 4.8 Standard tools, import the project and launch normal play.

```powershell
git clone --branch develop/v1.0.1 --single-branch https://github.com/rua-den/void-rebirth.git D:/stu/void-w2-playtest
Set-Location D:/stu/void-w2-playtest
git rev-parse HEAD
python tools/bootstrap/setup.py --engine
$engine = '.\.tools\godot\Godot_v4.8-stable_win64.exe'
& $engine --headless --editor --path . --import
& $engine --path .
```

To update an existing clean development checkout, run `git pull --ff-only origin develop/v1.0.1` on that branch. For a packaged playtest, extract the entire ZIP into its own folder and launch `VOID-REBIRTH.exe` normally. Use **Open Pack → Equip → Continue / Start**. See the [player guide](../wiki/README.md) for swaps, skills, saves and progression.

## Decisions that affect play

- The [latest W2 entries](../visual/reviews/w1-live-swap-windows/FINAL_W2_PLAN.md) use STR, AGI, VIT and INT. Gloves use STR. W2 trains the family on the accepted lethal action for 100% of the normal Character XP award, including reserve. W1 retains its separate 10% rule. A weapon swap cannot transfer airborne credit.
- Level 30 and a durable Foundation Boss clear unlock one permanent Rank I choice. The resulting profession is a preview. W3 combat and new class skills remain outside this build.
- The W2 Pack shows icons, labels and read-model values for HP and both types of attack and defense. The combat HUD retains its HP bar and shows the other four stats.
- The live Base rig uses the [Wooden Slingshot R01 atlas](../../game/presentation/characters/gear/v101_w2_weapon_visuals.gd) for its held fork, elastic and pouch; the normal and active still use the original combat rules. The Pack still uses its SLG fallback and the equipped Base menu preview does not display the R01 prop.
- A green headless suite is not a rendered sign-off. A cross-export is not Windows iGPU FPS or a cold save/reopen. The 2–3 h Lv30 target needs an elapsed, fresh 1× playthrough, not a sped-up simulation. Check evidence against the exact build before marking any of those gates complete.
- Repository consolidation added regression coverage and restored the editor-only atlas viewer, Wiki, design history and reference images. It leaves the single save and reward authorities intact.

## Evidence

See the [audit](BRANCH_AUDIT.md), [original inventory](BRANCH_INVENTORY.csv), [integration matrix](INTEGRATION_MATRIX.md), [validation report](VALIDATION_REPORT.md), [retirement log](CLEANUP_LOG.md) and [restore procedure](RECOVERY_GUIDE.md). The owner archive uses `build-<full SHA>/` for each build and `verified/` for exact CI and remote records. Numeric CI results apply to the stated revision only.
