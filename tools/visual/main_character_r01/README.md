# Main Character R01 native kit evidence (review only)

This isolated tool uses the actual MVP launch and simulation path, stock typed Base rig,
and the production catalog. There are 35 legal family/tier combinations, not 45:
five Tier I Base starters and 15 each Tier II and III Rank I families. Rust items
provide representative Tier II/III appearance. Cinder/Abbey use their separately
authored item IDs and shared registered look; these full alternate catalog IDs
are checked by the dedicated 100-template GUT contract (65 weapons + 35 wearables). No combat, save schema, art registry, default body
or animation changes.

A separate disposable save admits authored minimum bronze rolls through
V101ProfileItems.stage_admit before materializing a valid progression fixture. The
actual MvpGame menu equip and unequip commands then commit the items. The fixture
uses declared rank/level/area setup; it is not an organic progression proof.
Cold reopen is through the actual product scene and store, not a copied read model.

Explicit evidence types:
- PRESENTATION_ONLY: the same actual locked live body rig on committed gear;
  centered enlargement for review, deliberate left/right and authored idle/run
  previews. It is not a resolved gameplay event or normal gameplay camera.
- ACTUAL_GAME: actual MVP arena, fixed logical steps, existing live view, real
  player attack hit or projectile release received from the simulation. No forced
  enemy HP/heal, action injection, or fabricated aim/facing. If stationary ranged
  AI does not reach the gait threshold, ACTUAL run is marked NOT_OBSERVED; both
  pose-only running sides are still captured separately.
- LOGIC_ONLY: headless stage witnesses, no framebuffer generated or claimed.
- NATIVE: 1920x1080 actual root framebuffer, SHA256 and original dimension/CRC check.
  Pillow performs full PNG format/size/pixel decode; native visual approval, physical Windows/GPU, game performance and promotion
  are separate, not implied by the receipt.

Five actual wearable slots are validated by exact template ID and authored mount,
texture, visibility and region witnesses. Necklace/ring are icon-only. Native
far cuff is deliberately occluded by paired weapon props and uses its existing
body draw pass. A candidate shoulder may have a proposed new registration but
does not silently change any stock slot policy.

## Low-cost hosted capture

Use repository-pinned Godot 4.8 (official 6b1d9928d) and GUT via existing bootstrap.
Start from a fresh checkout of the **exact** requested branch SHA; record commit,
tree and engine in the artifact. Import with headless editor. In this isolated
checkout only, create:
```ini
[application]
config/custom_user_dir_name="void-rebirth-test-cf2ea489480a"
```
as override.cfg (not committed). Then run one job, or three sharded jobs on one exact
SHA; no separate Actions job per weapon:
```sh
xvfb-run -a -s '-screen 0 2048x1200x24 +extension GLX' \
  python tools/visual/main_character_r01/run_matrix.py \
    --engine "$PWD/.tools/godot/Godot_v4.8-stable_linux.x86_64" \
    --commit "$EXPECTED_SHA" --tree "$EXPECTED_TREE" \
    --namespace void-rebirth-test-cf2ea489480a --mode NATIVE --out "$RUNNER_TEMP/main-character-stock" --shard all
```
Supply EXPECTED_SHA and EXPECTED_TREE from the approved exact checkout, not from a mutable receipt. The independent Godot registry_contract.gd projection is emitted once into the batch artifact and used to verify exact template IDs, mount names, atlas regions, body script, pose and real event actor/generation/attempt/tick. Install Pillow in the hosted proof environment before invoking native validation.

For local headless checks use --mode LOGIC_ONLY without Xvfb. Output must not exist.
Do not run against an existing profile. Preserve all case logs and failed outcomes.

## Optional candidate review (Warrior T2 only)

capture_candidate.gd derives from the stock harness. It verifies the exact proposed
manifest and source atlas hash; only explicitly supplied candidate files may be used.
It temporarily alters actual wearable sprite texture/registration on the existing
body mounts during review captures, adding the two proposed chest-owned shoulder
parts, then restores the prior sprites immediately. Actual stock witness collection
runs before any candidate override. Candidate art is review-only, never shipped or
automatically used by gameplay. An unrelated new body/rig or unapproved fit is not
substituted. For an explicitly approved R02 pilot, use the same runner with --shard tier2 --family sword (or saber/hammer), --candidate-manifest PATH --candidate-atlas PATH and independently reviewed --manifest-sha256 HASH --atlas-sha256 HASH. It passes the pinned hashes to the capture script. Same manifest and atlas supplied by a caller cannot self-authorize a modified candidate. Use separate fresh namespaces. Compare only same family/tier/fixture and same evidence stage.

Candidate temporary override does not certify far shoulder draw ordering (visual
review required). R03 body/compact proportion proposal is not automatically admitted
by this tool. Authored root/body/mount topology stays unchanged.
