# W12 · Independent motion source review

**Scope** · [W12A and W12B](W12.md) · Source inventory verified against main `a50eef1b3d337d6ca11d476a181a5499df6bed1a` and [donor de7954792a08de4f803d617584b7fcfa695ca820](https://github.com/rua-den/void-rebirth/tree/de7954792a08de4f803d617584b7fcfa695ca820/docs/visual/art_candidates/r01-sprite-review). The donor motion tree is `b2ebf587d9d44afd93d64bc90987275bb4e10cd2`. The eight stock scene files have no differences between those revisions. Keep production gameplay and art decisions separate.

## Inventory

SHA-256 values below show the first 16 hex digits. Each actor's subdirectory in the linked donor contains the complete manifest, source attribution, geometry and hashes. The pivot is in the **motion cell**. Do not reuse the still atlas pivot.

| Actor | Body keys / clips | ImageGen keys | Reused idle_a cell | Pivot | Atlas SHA-256 | Grips |
|---|---:|---:|---:|---|---|---|
| swarmer | 12 / 5 | 11 | 0 | 128, 202 | `de8c993cbeae0a57` | None |
| grunt | 12 / 5 | 12 | — | 128, 202 | `87603c7183c6890a` | 12 cleaver |
| brute | 12 / 5 | 11 | 2 | 192, 303 | `7edcf1336f924398` | None |
| spitter | 13 / 6 | 12 | 3 | 128, 202 | `9ef173ed88176205` | None |
| shieldbearer | 13 / 6 | 13 | — | 192, 303 | `4899aa919f7a49a9` | 13 pole and 13 shield |
| mire_matron | 13 / 6 | 12 | 6 | 192, 303 | `3474ba30d187d67d` | None |
| hollow_warden | 13 / 6 | 13 | — | 256, 404 | `a5246fe009b418e0` | 13 sword |
| quarry_colossus | 13 / 6 | 12 | 7 | 256, 404 | `9ed588b90a126453` | None |

The [equipment manifest](https://github.com/rua-den/void-rebirth/blob/de7954792a08de4f803d617584b7fcfa695ca820/docs/visual/art_candidates/r01-sprite-review/equipment/manifest.json) records four separately generated props. Normalized PNG hashes are cleaver `64035c6e484ee6e7`, shield `15104fc1b3c584e4`, pole `66eeff1f75abb1f8` and sword `31a7e552174a9130`. Their scale and grip coordinates affect presentation only.

## Reproduction and disposition

An independent read-only Python check on Linux with Pillow 13.0.0 and Git 2.56.1 exited 0. Use the pinned donor via `git ls-tree -r` and `git cat-file blob` for these comparisons.

1. **PASS · inputs.** In each actor's `manifest.json`, compare all 96 ImageGen source PNGs with the recorded Git blob IDs and SHA-256 values. For the five existing neutral keys use `assets/review/r01/enemies.png`, blob `0fa56356059355fe031b8018ccb0fe67627039b4` on both revisions. Crop the zero-based 384-square cell in four-column row order. Encode the RGBA crop as PNG at compression level 6 before checking its Git blob and SHA-256. Those IDs refer to individual encoded crops. The four prop originals and normalized PNGs also match their recorded hashes.
2. **PASS · derivatives.** Verify all eight complete atlas hashes. Check cell bounds and distinct rectangles. Within each cell crop the manifest's `opaque_extent_in_cell` and hash raw RGBA bytes against `actual_rgba_hash`. All 101 regions match. Check the candidate scene offset against the negative feet pivot and every SpriteFrames rectangle and ordered clip sequence against the manifest. All 45 actor/clip pairs match. Every gear map follows the same ordered keys. All 51 prop registrations cover the relevant body keys.
3. **PASS · source identity.** Donor review copies and runtime copies match for eight atlases, four prop PNGs and three gear maps. Compare these 15 files plus eight scenes and eight SpriteFrames with the candidate using `git diff --exit-code de7954792a08de4f803d617584b7fcfa695ca820 HEAD -- 'assets/review/r01/motion/*.png' 'assets/review/r01/motion/*.json' 'assets/review/r01/motion/*.tscn' 'assets/review/r01/motion/*.tres'`. Review driver changes separately.
4. **HOLD · rights and promotion.** The donor describes earlier monster master rights as unresolved. Matching hashes prove lineage only. Keep every ID review-only and stock by default. Exclude source packs and raw proof from exports. Confirm rights and obtain owner acceptance before distribution or promotion.
5. **Separate evidence required.** The [older runtime report](https://github.com/rua-den/void-rebirth/blob/de7954792a08de4f803d617584b7fcfa695ca820/docs/visual/reviews/r01-wave1-motion/README.md) distinguishes natural Grunts from staged projections. Recheck cleaver and sword clearance, shield layering, Matron gait, cue readability, damaged-resource fallback, export dependencies, deterministic traces and both target machines on the integrated revision. This source check does not qualify any of those gates.

## Integration evidence before the focus correction

On Linux with Godot 4.8 and Mesa llvmpipe the staged EnemyLayer fixture exercised eight views and seven poses. Both the 1280 × 720 and 1920 × 1080 clients passed 207 checks each. The natural Area 01 run observed Grunt idle, travel, contact and death. The other seven sets remain staged evidence only.

The two matched 1280 × 720 traces from the same starting profile at 1× contained 690 samples. Both files hashed to `f67a0941979b6ece341c075beef97a61f0c43f2bb3460e8d5fb8367bf249d88a`. This checks tick, wave, speed, actor ID and type, HP, maximum HP and position. It does not qualify other seeds, rewards, save parity, graphics hardware or player comprehension. Reproduce with separate disposable copies of the same profile and the scripts in `tools/visual/r01_review`. Set distinct VOID_CAPTURE_DIR and VOID_TRACE paths. Compare `--stock-actor-art` and `--r01-enemy-motion`. Keep ordinary builds on stock.

The W1 pointer test now inspects the second weapon explicitly after equipping the first. The selection follows the same instance across a rebuild. Pack focus checks reject a control behind the scrim. The corrected W1 actions run passed 136 tests and the focused Pack inspect, salvage and recovery run passed 26. These are development checks. Review the integrated CI and device evidence separately.
