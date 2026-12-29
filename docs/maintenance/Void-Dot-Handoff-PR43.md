# VOID REBIRTH · Dot handoff after PR #43

Updated 2026-12-29. Dot takes over as OC. Communicate with the owner in Vietnamese and write repository documentation in English.

## Owner priority — finish the enemies first

**Start with Brute. Complete the enemy visuals before running one consolidated performance qualification.** This supersedes the hardware-first order in the earlier handoff. Defer dedicated timing runs, GPU comparisons and performance reports until the roster is complete. Do not block individual art changes on Windows availability. Keep functional tests, visual inspection, independent review and required CI for each change.

1. Review Grunt and Swarmer in the current build, then upgrade Brute, Spitter, Shieldbearer and the bosses Hollow Warden, Mire Matron and Quarry Colossus. Check any rank variants sharing their rigs. Only Grunt currently has the registered modular cutout set. Swarmer uses enhanced vector parts. The old whole-body atlases do not supply separate joint art.
2. For each profile, preserve the gameplay clock, hitboxes, facing, foot plants, HP anchors, layer order, props, flash and death fade. Verify that unrelated enemies keep their existing appearance. Check both directions and actual gameplay scale against the arena background. Keep a short normal and slow clip, real framebuffer evidence, a deterministic replay and the reviewed commit. Track completed and remaining enemies in the repo.
3. Keep the current opt-in default. Integrate tested, reviewed changes into main through PRs. This handoff does not authorize a public release or changing the default for all players.
4. After the roster is complete, run the single consolidated benchmark described below. Keep equipment polish in the backlog so it does not delay enemy completion.

## Start from the current main

[PR #43](https://github.com/rua-den/void-rebirth/pull/43) **already merged**. Do not reapply the old patches or merge the lab branch again.

- Verified main merge [ea48eee](https://github.com/rua-den/void-rebirth/commit/ea48eee8ab20fe8b4e3baf571e95f520a5b6d368) on parent `6b78c323440d645c3d671799d26b3daa85440afa`.
- PR head `0507d037059929e18a84db5aa911d4a7d1104689` and merge shared tree `2221e3dc6fd22b314f3275927261f8f257cd7486`. Feature commit `d0789722de7f86de7f5a445a98797d26519b58af`. Only the camera workflow changed afterward in that PR.
- [Bootstrap](https://github.com/rua-den/void-rebirth/actions/runs/52509532011) 4/4, [Quarry camera](https://github.com/rua-den/void-rebirth/actions/runs/52509532019) 4/4 and [post-merge CI](https://github.com/rua-den/void-rebirth/actions/runs/52510800775) 4/4 passed. The camera negative control retains the original failure at `8490bfe` and checks ancestry.
- The merged integration branch was `integration/grunt-gear-ux`. The old lab branch `work/r01-grunt-modular-parts-pilot` at `772e658` is a reference only. The previous team stopped writing.

```sh
git status -sb
git fetch origin main
git rev-parse origin/main
git merge-base --is-ancestor ea48eee8ab20fe8b4e3baf571e95f520a5b6d368 origin/main
git log --oneline -8 origin/main
```

Inspect newer commits and open PRs before assigning work. If the ancestry check fails, investigate before editing. Preserve local work. Use a fresh task branch from current main, separate worktrees and one writer per shared path. Assign enemy art and UI owners and independent QA. Follow [AGENTS.md](../../AGENTS.md), [review handoff](../REVIEW_HANDOFF.md), the role procedures under .claude/skills and the [Grunt lab record](../visual/reviews/r01-grunt-modular-parts/README.md).

## Shipped playtest behavior

- Settings → Combat & Display → **High-detail enemies** (Quái rõ nét) is off by default. It overrides the earlier motion option on the exact Grunt and Swarmer profiles only. Turning it off restores the selected style. The Vietnamese locale and preference survived reopening MvpMain. Use `--enemy-clarity` alone for integrated checks and `--stock-actor-art` for stock.
- Grunt E uses 16 cutouts and a separate cleaver, cape offset −8, mip bias −0.55, midtone lift and unchanged mipmapped alpha. Runtime textures live in assets/enemies/clarity. Swarmer changes wings, eye, teeth, tail and color on the stock joints. Never apply the change to splitter_child by matching only the base rig.
- Pack and Stash → **Try on** (Mặc thử) changes only the preview portrait. **Show equipped** (Xem đồ đang mặc) or another selection restores the committed outfit. Equip is explicit. Five visible slots across tiers I–III use 15 atlases. Seven slots have 21 icons. Rings and necklaces are icon-only. Quality within a tier does not select new art.
- Under game/presentation, inspect enemies/enemy_layer.gd, enemies/enemy_view.gd, enemies/rig/grunt_clarity.gd and its shader, enemies/rig/swarmer_clarity.gd, audio/audio_prefs.gd, hud/audio_panel.gd, mvp/mvp_main.gd, screens/inventory/pack_popup.gd and ui/shared/vietnamese.gd.
- Equipment follow-up covers small Tier I boots, cuff visibility, far-hand overlap with Gloves and Slingshot, and clipping across menu, Pack and arena. Compare individual pieces and full outfits facing both ways at 720p and 1080p, including swap, removal and reload. Inspect characters/gear/v101_w2_wearable_visuals.gd, characters/gear/v101_tier_art.gd and characters/live/live_equipment_rig.gd. Reuse the existing preview.

## Regression evidence

The owner has `Void-PR43-Evidence.zip`, `Void-W29-VI.mp4`, `Void-Grunt-Swarmer.mp4`, `Void-W29-VI.png`, `Void-Mac-Thu.png`, `Void-Dang-Mac.png` and `Void-Settings-VI.png`. Repository checks do not depend on the previous workspace.

- Use `python tools/bootstrap/setup.py --engine` in a clean checkout. Pinned Godot 4.8 stable 6b1d9928d and GUT 9.7.1. Keep editor-generated GUT metadata and lab override.cfg out of clean bootstrap checks. Use disposable user directories, never owner saves.
- Local GUT passed 223/223 across V04, V14, V10, V101_W2_WEARABLES, V101_W2_WEARABLE_VIEW and V101_W2_TIER_ART. Deferred deletions appeared in V04. A separate 100-toggle check found zero retained painters and zero orphan delta after two frames.
- tools/visual/enemy_clarity_probe.gd and compare_enemy_clarity.py matched 1,800 samples at 1080p, both directions at 1.8× and 0.6646×. All Brute control regions were unchanged. When Brute becomes a target, retain the archived baseline, add explicit Brute expectations and select an unaffected control. The Windows Desktop pack replayed under Linux matched 14 sample PNGs and all region hashes. Physical Windows hardware remains untested.
- For integrated replay, use the fixed and capture commands in .github/workflows/grunt-live-gameplay-lab.yml with `--enemy-clarity` replacing the stock flag and no lab mount flags. Compare start.json, ticks.jsonl and final.json byte-for-byte. Area01 W29 seed11 Lv29 Base Sword STR/VIT ended at tick 1871 with 35 receipts, 17 Grunts and a peak of 7 among 10 enemies at T1217. T200 has four Swarmers. Tick SHA256 `31ec07abbc370b5e9caa93e26a6b73a2a0d17685bb87e5dca4536c9547da330f`. Add legal encounters for profiles absent from W29.

## Deferred performance qualification

Run once after enemy completion on the final candidate. Compare stock and enhanced on the same machine at 1080p, 1× and 4×, using ABBA order. Cover dense waves and bosses. Keep captures outside the timed loop. Compare p50, p95, p99, max, hitches, draws, nodes, texture memory, deferred steps and matched live/dying cohorts. Target Windows RTX A1000 Laptop 4 GB and Iris Xe. Report unavailable hardware as NOT_RUN.

Historical Linux llvmpipe stock/enhanced p95 was 77.13/72.77 ms at 1× and 122.35/105.13 ms at 4×, with 49 and 25 common cohorts. Enhanced rendering used about 21 additional draws and 5.9 MiB more texture memory. These results do not qualify physical GPUs. Keep them separate from the older D/E-only lab comparison.
