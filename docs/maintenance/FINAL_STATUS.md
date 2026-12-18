# W2 owner playtest status · 18 December 2026

**Use [develop/v1.0.1](https://github.com/rua-den/void-rebirth/tree/develop/v1.0.1) for development and owner playtest.** The reviewed integration is `c22ca69b81e6ef7af81f325b8e9867ca9704decb`. This maintenance closeout changes documentation only. Resolve its exact tip with `git rev-parse HEAD` and check the matching [Actions run](https://github.com/rua-den/void-rebirth/actions/workflows/bootstrap.yml?query=branch%3Adevelop%2Fv1.0.1) and export receipt before using a package. Public release, merging to main and W3 remain on hold.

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
- Existing approved runtime registrations remain unchanged. The Wooden Slingshot R01 intake still needs art review. The direction and release tests cannot approve held art, its icon or animation. Organic Wave 10 pacing and physical iGPU qualification remain open.
- Repository consolidation added regression coverage and restored the editor-only atlas viewer, Wiki, design history and reference images. It leaves the single save and reward authorities intact.

## Evidence

See the [audit](BRANCH_AUDIT.md), [original inventory](BRANCH_INVENTORY.csv), [integration matrix](INTEGRATION_MATRIX.md), [validation report](VALIDATION_REPORT.md), [retirement log](CLEANUP_LOG.md) and [restore procedure](RECOVERY_GUIDE.md). The owner archive uses `build-<full SHA>/` for each build and `verified/` for exact CI and remote records. Numeric CI results apply to the stated revision only.
