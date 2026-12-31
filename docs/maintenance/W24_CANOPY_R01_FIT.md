# W24 Canopy exact runtime fit candidate

Base `51b0c5a590e4f8f003464e0db10768e561a4e17b` (PR77 Charger, 25/33). This batch selects Caster **R02** material revision, Briar Hart R01, Weeping Stag R01; the candidate has 28 exact atlas profiles. The immutable Caster R01 is preserved under `r01` with HOLD_MATERIAL. Caster R02 source provision was approved by W24 OC/Advisor and QA, and uses the same authored mounts, without claiming pixel-exact silhouette. No source substitution or repaint.

Original source SHA256:
- Caster R02 `bca4d7d113332429da89149404e0df76ee76155718f60de5e1b18e949661b074` (archive `70af609c12dec97e8c8a02366da880629cf5b18a`): 17 isolated components, 14 exact mounted pieces; three redundant quills excluded because the Gland already includes them.
- Briar Hart R01 `9a1e6260bbb3b70b1d22bbf56de56b3f7e83127909a69713b0a9c327586ab841`: 20 isolated and mounted pieces.
- Weeping Stag R01 `02c0bd6013e52bdf1c88345b7201e93204589a92ce4e157abc3dfbee4eac0964`: 23 isolated and mounted pieces.

The reviewed source layouts, proposed node-local registrations, mask alpha receipts and preview bytes are retained. Reproduce using Python with Pillow, NumPy and SciPy:

```sh
python tools/visual/pack_canopy_r01_candidates.py caster briar_hart weeping_stag --caster-revision r02
python tools/visual/publish_canopy_r01_parts.py
```

Two full repacks produced identical assets/manifests. Exact atlas SHA256: Caster `9768fd66ef298b725abf16ebf83454212a9ca2d1b39a46441a690101b69ff560`, Briar Hart `75c11fd69eddf960b8fb9d4b30ca8d3e2fa466d8aa246605c12346856bd409cb`, Weeping Stag `b9f889690185ca8d4da2bedfcf027b035affb4a09d148b1cfa293abad235609d`. These bytes match the isolated review atlas, not a replacement full-body screenshot.

Runtime binding uses one existing PartAtlas per exact ID. Preserves stock fallback, scene hierarchy, bones, anchor transforms, facing, foot contact, motion clocks, combat and save authority. Caster runes remain separate; MouthGlow/Eye remain native. Briar antlers and all five sacs remain separately mounted; MawGlow and eyes remain native. Stag antlers preserve existing negative-scale half mirror, spectral prop uses approved Warden-style Steel registration, BladeFire/CoreGlow and phase effects remain native. Only duplicated static paint is suppressed while the matching atlas is active.

Dev verification: pre-registration RED on three existing exact-host tests, including missing new atlas/runes. Pinned Godot 4.8 GUT V04 74/74, 7,818 assertions PASS. Actual legal cold-start fixed Area07 W10 (1,035 ticks, 16 rewards) and W21 (1,186 ticks, 1 reward) passed stock and integrated arms, with identical raw start/ticks/final; W21 boss-state bytes also identical. These are explicit fixed authority replays, not performance sampling.

Canonical native proof matrix includes all three exact IDs (28). Independent QA/Advisor visual, real native framebuffer, exact historical route comparison, canonical CI and merge gates remain pending. Consolidated timed performance NOT_RUN until 33/33 accepted main.
