# Charger R01 rig-fit candidate

Base: `b5fbba2b59abd461237b8ea164515886e5186c32` (W24 PR76).
Immutable source archived at `f6619580d075151eea1cb7e6f97b0ca8973dac7d`; SHA256 `1884710dcc61e79a27fef4d461408e67bf5575fada3563bc091b3262bd96baa5`. Native RGBA 1536×1024, 24 independent foreground cells; 1,172,419 exactly transparent pixels and maximum alpha254. The dark RGB gradient on zero-alpha pixels is not baked visible background.

`layout.json` and `python tools/visual/pack_charger_r01_parts.py` (Pillow) produce 23 exact mount cells, packed RGBA at 512×976. Two consecutive independent repacks produced identical SHA256 `cfdbf890e3fc3bbf8e77345950a54178d24e24c3cc8c83b1204b389dc173404f` (atlas) and `6ad8df978a859da208243bb30a7f87e55baf4127b2bb80f4c76e09f86812a5b7` (manifest).

Local geometry is the existing Brute host. Long axes are reoriented to local +Y; every registered region retains its authored mount and the original joint transform, body, feet, collision, animation and live cue. Independent wedge, core, piston column, cap and rim use the existing named attachment geometry. Torso bottom and piston body are selectively cropped to avoid reusing built-in belt and cap imagery; use the independent belt and hardware. Source spare shoulder bolt is not introduced as a new joint. The live stock Eye is intentionally excluded from the atlas and the duplicated primitive paint is suppressed only while the exact atlas is enabled. Stock fallback restores each part without changing the rig.

Dev RED: existing stock-only expectations were intentionally replaced for the new exact profile; 2 tests failed as expected before registration. Pinned Godot 4.8 GUT V04: 74/74, 7,753 assertions PASS after registration. Native rendered verification, independent visual review, CI, and merge are **pending**, not self-certified. Consolidated performance remains NOT_RUN until 33 exact profiles are merged.
