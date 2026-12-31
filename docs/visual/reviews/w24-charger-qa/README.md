# Independent W24 Charger R01 qualification receipt

**QA proof branch only; not a production merge target.** Base main `b5fbba2b59abd461237b8ea164515886e5186c32`; exact [PR77](https://github.com/rua-den/void-rebirth/pull/77) candidate `18f674130e7b843fe7030c55d6cb7bd643e7150a`, tree `5b62ff4a322451ec289924fa32f76afc1d23d559`. This checkpoint records independent actual source, runtime and native evidence while canonical CI runs. No performance benchmark, live game video, quarter-speed capture or physical device claim.

## Source and deterministic fitting

The immutable original [f6619580](https://github.com/rua-den/void-rebirth/commit/f6619580d075151eea1cb7e6f97b0ca8973dac7d) matches candidate PNG byte-for-byte; 1,786,469 bytes, 1536×1024 RGBA, SHA256 `1884710dcc61e79a27fef4d461408e67bf5575fada3563bc091b3262bd96baa5`, Git blob `dd4ce1433a29de6dec9b91c35e15f3bbfd7d142a`. Metadata also matches archive Git blob `e53f15b9edfa9547cb64290117c2f02f625da88c`. Exactly 1,172,419 alpha-zero pixels; alpha≥32 foreground contained in each of 24 grid cells, zero solid boundary crossings. Actual PNG full decode confirmed. Dark preview background is RGB in alpha-zero/fringe, not opaque. 23 distinct mount cutouts (spare shoulder bolt excluded), alpha-floor24. Repacked twice into independent temporary outputs and compared byte-for-byte with checked-in 512×976 atlas (SHA256 `cfdbf890e3fc3bbf8e77345950a54178d24e24c3cc8c83b1204b389dc173404f`) and manifest (`6ad8df978a859da208243bb30a7f87e55baf4127b2bb80f4c76e09f86812a5b7`). Only the exact Charger registry/binder, new source/assets, focused existing test expectations, docs, packer and native matrix changed; no simulation authority or geometry/timing edits.

## Actual native staged proof

Exact native workflow [52931220105](https://github.com/rua-den/void-rebirth/actions/runs/52931220105) official **25/25 SUCCESS**. New Charger artifact ID `18316395163`, ZIP SHA256 `25ee6d46db89da8ceb5601c514d5f234d5fd82b0aeafb912ee92f04daa42d968`. Actual pinned Godot 4.8 framebuffer PNGs at 1920×1080, both facings, close 1.4x and gameplay-scale 0.6646x. Independent full PNG decode/CRC and raw per-cell crop digest inventory: 32 raw PNGs, 660 equal motion rows (SHA256 `c8e5cbc67ded99e966e7522b51005ff6074d1755f2b0aaf8b70bd3e2b244dbf4`), 137 changed visible frames per cell across 4 cells, last fade equal. Details [native receipt](native-receipt.json), [reader](verify-native-archive.py), [recheck](native-recheck.json). Quarry camera workflow [52931220092](https://github.com/rua-den/void-rebirth/actions/runs/52931220092) official 4/4 SUCCESS. Independent visual spot-check of actual idle/walk/attack/death found no major attachment or mirror defect; Advisor own visual/scoped technical GO recorded by OC. This staged sequence is not a real live-game film or quarter-speed capture.

Original untouched representative actual PNGs ([sha receipts](selected-frame-digests.json)):

| Stock | R01 |
|---|---|
| ![Stock idle](frames/stock_idle.png) | ![R01 idle](frames/r01_idle.png) |
| ![Stock attack](frames/stock_attack.png) | ![R01 attack](frames/r01_attack.png) |

[Walk](frames/r01_walk.png) · [Death](frames/r01_death.png) · [Final fade](frames/r01_final_fade.png).

## Fixed authoritative routes and actual non-timed mounts

Fresh four arms on base `b5fbba2`, four on first code candidate `daaefbd76a38d151c1f345bee540cb6b8ebc4016`: A06 W14 (1336 resolved ticks, 23 receipts) and W21 (4334 ticks, 1 receipt), stock vs actual integrated R01. All8 arms actual Godot fixed logical route PASS; raw start, ticks, final rewards/save and boss-state bytes identical across both modes and heads, and to historic #75. Natural W14 Charger #3 charge544, release588, death724; #11 spawn180, charge707, death869. W21 add #9/#10 appear1912, first charge1913 release1957, deaths2248 and2867. [Exact trace/marker SHA receipts](fixed-route-receipt.json) and [comparator source](fixed-route-receipt.py). First code candidate → exact successor changed only native CI matrix and FIT.md, so fixed evidence transfers specifically to unchanged runtime/test/source blobs; not a fresh fixed run on successor.

Independent actual `EnemyLayer`/`EnemyRig` mount diagnostic expected RED on base (50 intended missing mount failures across 203 checks). First code candidate 203/203 GREEN; exact successor 210/210 including unhidden native Eye, required distinct atlas resources, both feet, mirrored facings, stock restore, same rig and typed death. Separate actual observer exact successor 70/70, all33 stock + currently25 integrated; procedural Caster cannot pass exact atlas, complete registry guard fails. [Baseline RED](baseline-red.log), [first candidate GREEN](candidate-green.log), [live eye](successor-live-eye.log), [25 observer](successor-observer25.log). Copy scripts into candidate checkout root and run Godot 4.8 `--headless --path . --script <file>` using isolated data home. Scripts are non-timed and never call timed probe.

**Current verdict: local technical/native GO; canonical workflow [52931220101](https://github.com/rua-den/void-rebirth/actions/runs/52931220101) IN_PROGRESS at evidence creation. Do not treat as merge GO until all4 canonical jobs pass and raw proof is verified.** Current actual 25/33 runtime means consolidated performance readiness still blocked, measurement NOT_RUN. No physical device claims.

## Final exact canonical gate — independent QA GO

Official [canonical workflow 52931220101](https://github.com/rua-den/void-rebirth/actions/runs/52931220101) completed SUCCESS, all four jobs SUCCESS. All four raw ZIPs downloaded and independently parsed: **2,966/2,966** passing JUnit testcase identities, **209,555** actual assertions, 131 distinct suites, 28/28 intended detector controls with child failure receipts. Actual checkout `7e556d346d7f20b5963b32cedc6dec145e339ccc` is GitHub synthetic merge with candidate→merge files empty; PR exact head `18f674130e7b843fe7030c55d6cb7bd643e7150a` and base `b5fbba2b59abd461237b8ea164515886e5186c32` re-read after official success. [Complete raw canonical artifact IDs, ZIP receipts, per-suite XML hashes, tests/controls](final-canonical.json).

**Formal independent QA GO on exact candidate for Charger R01 integration only.** Supersedes earlier canonical pending status. Actual native stage25/25, Quarry4/4, canonical4/4, stock/fixed authority parity, exact source and atlas mount witnesses. Advisor scoped technical/visual GO reported by OC. Current 25/33 actual registry, consolidated performance and target physical device qualification **NOT_RUN/BLOCKED**. No live video or quarter-speed capture claimed. This evidence-only branch remains separate from game main.
