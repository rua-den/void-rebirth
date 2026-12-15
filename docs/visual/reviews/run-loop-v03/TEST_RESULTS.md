# Run V0.3: exact-SHA technical results

Tested `bf7a2041546962986c14191ced4117379667f138` against `28125be9191d0825b14d0af56df4d252963e5090`. Fresh isolated worktrees/engine data. Godot `4.7.2.stable.official.ed1daf0bf`, Linux Compatibility/OpenGL Mesa llvmpipe. No player save or network game service. Read AGENTS, production-art skill and its acceptance checklist, V0.3 candidate notes, V0.2 defects, motion data, lab scripts and original checksum-matching Run reference. The complete source diff has seven paths: one validator, motion JSON, lab README/scene script/rig/smoke, and candidate notes; no gameplay, project entry, layout, atlas/profile, balance or engine config diff.

| Check | Verdict | Execution and result |
|---|---|---|
| Pinned engine import and normal entry | PASS | Fresh `--headless --editor --import --quit` and candidate `--quit-after 120` normal entry: exit 0, no errors. Main scene is unchanged (`mvp_main.tscn`). |
| Updated asset validator | PASS | Exit 0, 14 regions (192×255 committed WebP); 1,071 total pose samples with 721 Run samples. Atlas/profile SHA-256 exact matches and byte-identical with baseline. |
| Updated Godot smoke | PASS | Exit 0, 790 sampled poses and zero failures; checked stance/flight, winding, belt drift, stage and UI. Sampled smoke peak flight 9.5491 logical px at its coarser grid. |
| Independent, 721-sample Run reconstruction | PASS | Rebuilt world transforms from authored local matrices, made clipped convex hulls from all visible texel corners and applied the stated projection independently of the developer's row-end code. 443 support and 278 flight samples including both endpoints. Stance vertical gap 0; prereprojection 0.18637309 logical px; apex 10.03736205; total stage H 311.17133866 and half-width 147.54424231. This independently confirms the candidate numbers, not motion quality. |
| Authored key count and loop | PASS (positions) | 37 stored timestamps at 20 ms, 0.00–0.72 inclusive; endpoints exactly equal apart from time. Normal playback filmstrip showed no teleport. **Velocity continuity not achieved** (see motion analysis); technical position closure is not the visual gate. |
| Belt-relative slip and phases in actual Godot | PASS | At 1 kHz on both mirrors, graphical harness measured ankle error ≤0.08185 logical px over either 0.22 s support interval; clip-time mirror signs correct. Expected support/flight alternates; runtime apex 10.03735, 262/720 samples per facing with clearance >0.10 logical px. Separate offline sole-centroid cross-check confirms ~0.14 logical px span relative to belt. Not a gameplay-speed or world-space locomotion result. |
| Mirror, pause/resume, speed | PASS | Both facings rendered continuously. Actual focused key press/release paused and froze the current pose and belt time, then resumed the same Run. Observed 0.25/1/2× using rig playback; native 0.25× evidence with skeleton overlay. |
| Other five clips remain unchanged | PASS | Parsed Idle 3, Attack 6, Dash 6, Hit 5 and Death 5 frame entries are exactly equal. Independent normal/mirrored 120 Hz engine compare: 1,390 poses per revision; bounds, all 15 bone transforms, 8 slots and 14 sprite transforms/layers/flips match byte-for-byte (SHA-256 `768ba73e34d8f8a42903515e2b34da342fbe4c12edb26e1891ecbbecc21543aa` each). |
| Canonical gameplay regression | PASS | See execution receipt. Includes existing F07 30-wave/farm and canonical gameplay checks. Headless regression is not GPU pacing or a full seed/balance trial. |
| Visual acceptance | **FAIL** | 6.75/10 (gate ≥8 and each ≥7). Live footage and sampled cycles in each facing expose alternating stride shape, rigid arms and front-cutout overlap. Retest one pose/spacing pass, not other clips. |
| Native Windows / full D08 matrix / optional RGBA / owner sign-off | NOT_RUN | Linux graphical preview only; no claim on native GPU/device, balance, alternate atlas or owner acceptance. |

## Reproduce
From a clean detached exact checkout, use isolated XDG paths (or an isolated Windows profile).
```sh
godot --version
python .claude/skills/void-production-art/scripts/validate_layout.py assets/characters/production_core/core_layout.json assets/characters/production_core/core_atlas.webp
godot --headless --path . --editor --import --quit
godot --headless --path . -s res://game/presentation/characters/production_lab/smoke_test.gd
godot --headless --path . --quit-after 120
python tools/bootstrap/setup.py
python tools/bootstrap/check.py --godot /path/to/pinned/godot --output /absolute/scratch/receipts
godot --path . res://game/presentation/characters/production_lab/character_lab.tscn
```
For repeat footage use [capture harness](graphical_capture.gd.txt), copied to a scratch .gd, non-project path. Define `VOID_RUN_REVIEW_OUTPUT` pointing to an existing writable directory. Run with `--fixed-fps 30 -s /absolute/scratch/graphical_capture.gd --write-movie /absolute/scratch/run.avi`. After `--`, choose `slow` (0.25× joints), `neutral` (static floor, same rig), or `audit` (no AVI needed, input and exact PNGs). Standard mode captures both 1× facings. The in-engine audit used actual render output, not a synthetic animation. Original source art stays private.
