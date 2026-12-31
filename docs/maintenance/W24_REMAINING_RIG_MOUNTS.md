# W24 remaining-rig intake contracts

This is a source-independent preparation checkpoint for the nine not-yet-R01 profiles. It neither generates images nor registers placeholder textures. Twenty-four shipped Part Atlas profiles are untouched.

The native Godot 4.8 stock rig inventory at baseline `e0368f3aee934efcdffacf80011b4897797efd73` was compared against the named-mount candidate, using the identical `tools/visual/w24_rig_mount_inventory.gd` script. The machine-readable [mount map](W24_REMAINING_RIG_MOUNTS.json) records actual host scene, foot paths, paintable path/parent/child address, joint-local and rig-space transforms, shape, bounds and visibility. It also records full observed old and new paths for exactly 33 renamed dynamic nodes; the original auto-generated numeric name suffixes are witnesses from this capture, not stable API. A future source cutout must be fitted to the named host and its own source digest and layout, not guessed from these host-space bounds.

## Reproduce

Use separate clean worktrees, pinned Godot, and the exact baseline and candidate. Copy the same extractor to the baseline worktree without changing the baseline runtime source. Run each:

```sh
godot --headless --editor --path . --import
godot --headless --path . --script tools/visual/w24_rig_mount_inventory.gd -- /tmp/void-rig-inventory.json
```

Then compare before and after from the candidate:

```sh
python tools/visual/compare_w24_rig_mount_inventory.py /tmp/void-rig-before.json /tmp/void-rig-after.json /tmp/void-rig-mount-map.json
```

The comparator requires identical traversal positions, parent ancestry, paints, geometry, transform, visibility, flags and authored scene for all 385 Node2D records. Only the 28 intended paintable mounts and five container names may change. Unique binder-key counts are checked for each named paintable attachment. Both stationary rift profiles retain their own root pillars and shard, with authored body painters hidden. No new render node, source PNG, runtime dispatch, animation, gameplay or save authority is added.

## Local evidence

- RED: focused suite `test_named_mounts_are_unique_exact_existing_painters` failed on the 28 missing mount keys and five missing named containers at baseline; the stock fallback test passed.
- GREEN: V04 unit directory 74/74 tests and 7,757 assertions. Includes repeated stock/clarity restoration, actual pose/facing/guard preservation, exact profile and named-painter ownership, hidden portal body and Herald scaffold, and existing live Caster mouth/Herald core painters.
- Stock inventory: nine profiles, 385 nodes, 33 intended dynamic names changed; every other captured field equal. This is not a framebuffer or performance measurement. Independent native capture, canonical workflow and route parity remain review gates.

Use the exact profile-specific source and actual gameplay requirements in W24 when ImageGen is available. Do not count this checkpoint toward the 33 atlas target.
