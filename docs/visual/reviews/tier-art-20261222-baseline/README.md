# Tier I–III art review · verified baseline
**79 of 81 requested review units**, verified at [1417627](https://github.com/rua-den/void-rebirth/commit/14176270c917f4e0bf3da18a931e29d1c0965f6b). Art only: this does not add equipment, unlocks, attacks or GPU-qualified playback to the game.

| Shared wearables | T2/T3 weapon items | T2/T3 active FX | Owner-approved / promoted |
|---:|---:|---:|---:|
| 21/21 | 28/30 | 30/30 | 0 / 0 |

**Browse:** Select a board below; GitHub displays WebP directly. To filter all 81 slots and inspect each FX frame and its packaged time, open [gallery.html](gallery.html), choose **Download raw file**, then open the downloaded file in a browser. The HTML is self-contained and does not contact a server; the optional GitHub links open only when selected. For exact family, revision and commit, use [INDEX.csv](INDEX.csv). The two unavailable T3 held-weapon slots are empty rather than filled with guesses. [Integrity list](SHA256SUMS.txt).

## Shared wearables · all three tiers
[Inventory contact sheet](boards/wardrobe-icons.webp) · [Godot full-outfit A/B](boards/wardrobe-native.webp) · [final T3 chest correction](boards/wardrobe-chest-correction.webp). The full-outfit board was captured before the T3 chest R02 contrast adjustment; the separate correction board documents the exact final revision.
  
Five visible slots per tier produce 27 registered parts across 15 atlases; the necklace and ring are icon-only in every tier. All 21 icons are standalone. Full outfits and individual mounted pieces were checked at 720p/1080p, both facings, on the real Brawler rig and stock gauntlets. No independent W2 wearable equipment path was added.

## Weapons · genuine art, no live T2/T3 drops
[Five existing families, T1/T2/T3 icons](boards/trial-weapons.webp) · [Sword at actual contact](boards/sword-native.webp) · [Wand in both facings](boards/wand-native.webp). The five sealed T1 trial weapons are references, not new deliveries.
  
[All 18 available extra-family weapons, with the two holds visible](boards/planned-weapons.webp) · [native static hand/32px audition](boards/planned-weapons-native.webp). The five trial families have unchanged native action timing/attachment auditions. The ten additional named families received static visualization only; new aim, string control, secondary-hand IK, attacks, skills, range and character eligibility remain unimplemented/unverified. T3 Crossbow and T3 Knuckle Dusters held models have no accepted source, no candidate folder and no substitute.

## Active VFX · every family, both tiers
[Live-family contact evidence](boards/fx-native.webp) · [20 future-family FX packs](boards/planned-fx.webp) · [offline phase flipbook](boards/planned-fx-animation.webp). No art defines a hitbox or changes combat outcomes.
  
30 packs contain **126 preferred cells: 102 source-origin, 24 explicitly derived decay frames**. For the five families with real W2 events, 10 higher-tier packs comprise 54 genuine frames tested against actual release/flight/contact or target-loss conditions in isolated Godot. For the ten future families, 20 packs comprise 48 original frame images plus 24 derived frames across 24 roles. The future-family static phase deck checks alignment, visibility and exact atlas cells only; it cannot certify timing, targeting, collision or cancel behavior. The two unavailable held models did not block independent, abstract concept FX.

## Verification boundary
The 79 candidates comprise **88 individually appended revisions, 1,319 remote file observations and 8,435,198 bytes re-read and matched**; those figures include superseded published revisions, not just the preferred selections. Published art intake and native fit are different from owner approval, production equipment, physical Windows/iGPU benchmarking and release. These review assets are outside the Godot export. The separately tested runtime integration remained at `6abb61ec`; this pass does not merge or deploy it.
