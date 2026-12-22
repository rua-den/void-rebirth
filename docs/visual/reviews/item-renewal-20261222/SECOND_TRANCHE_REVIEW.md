# Weak-read weapon-art follow-up

Targeted six already-existing future appearances. 4 passed visual selection and 2 stayed with their original art; all six had an original candidate put through native A/B. There are 13/33 selected revisions cumulatively (the earlier nine were not modified); 20 retained existing versions. Two missing Tier III rows and the two low-contrast Tier II rows from excluded families were not attempted or edited.

Baseline native Godot 4.8 W2 proof: 6abb61ec164973bc1cbfcf1ead94b74bfeba9acf, checksum-tested art files. Rendered to actual 1280×720 and 1920×1080 physical targets with each inventory sample exactly 32 px, same hand-markers shown in the pinned ready body twice (left/right). This is source-art and static registration review. These are not new playable items, attack, classification, reach, animation or Windows claims.

| Family | Stock → tried | Decision | Bright HD / FHD | Contrast HD / FHD | Why |
|---|---|---|---|---|---|
| T2 Curved Sword | R01 → R03 | REVISE | 28→48 / 32→48 | 54→60 / 62→59 | Smooth filled silver leaf seen immediately, plain copper join; upright scythe profile without the T3 stepped back. |
| T3 Curved Sword | R01 → R03 | RETAIN-AFTER-AB | 38→34 / 34→32 | 66→60 / 69→58 | R02 was halo-contaminated, and its counts are excluded. R03 correction removes the matte and shows a more saturated violet spine, but the R01 inventory retains the clearer pale tip and crescent at both sizes. The measured contrast and the bright-pixel counts both fell after the clean correction, so no replacement. |
| T2 Dual Blades | R02 → R03 | REVISE | 16→80 / 12→81 | 52→93 / 54→92 | Simple slate-pewter blades with an unbroken warm ivory facet each; no new hooks or ornaments. Separate paired shadow gaps. |
| T3 Dual Blades | R02 → R03 | REVISE | 36→91 / 28→89 | 78→111 / 80→115 | Violet highlights, a secondary upswept shoulder and visible asymmetric pale foil; distinct fork breaks rather than a recolored Tier II leaf. |
| T2 Rod | R03 → R05 | RETAIN-AFTER-AB | 33→35 / 32→39 | 59→51 / 54→50 | Existing silhouette width, crescent and uninterrupted upright shaft stay recognizable. Changes in surface and true-32 pixels were mixed; the focus should not be won merely by measuring a few bright pixels. |
| T3 Rod | R02 → R03 | REVISE | 18→27 / 19→26 | 39→44 / 37→42 | Hollow angular slate-silver crown and wider light plane; keeps dim violet glints below the crown, unlike T2’s solid crescent. |

Bright inventory pixels = Δ BT.709 Y ≥54 over the local inventory tile. Contrast = ΔY magnitude ≥22. Count is not a substitute for silhouette, hand fit, or tier identity. Source, grip coordinates and image hashes accompany each canonical package. The three exact pairs have distinctive shapes: Rod II solid crescent/III open cage; Curved II plain smooth leaf/III deep angular back; Dual II simple leaves/III divided upper profile. T2 Rod and Curved first drafts had a single corrective icon-angle iteration, documented in initial-icon-layout. T3 Curved Sword R02 was rejected before selection: light matte contaminated the held outline and 32px thumbnail and inflated its numerical area. The sole R03 correction fixed the halo (0 bright neutral semitransparent matte pixels in both atlas and icon, versus 1,116 atlas/220 icon in R02; old is also 0), but lost actual 32px contrast and brightness versus old, so R01 remains. Never count the matte as stronger art. No source fallback.

## Sixteen stronger/intentional future retains (no new generation)

- T3 Claws, R01: Broader light sleeve and long widely split violet shapes contrast clearly with shorter curled T2. No action or damage proof. 720p physical 32px sample: contrast 184, bright 93.
- T2 Dagger, R03: Retain broad short blade with a sharply cut shoulder. The purple grip and extended pale edge separate it from plainer T1 and open-hook T3. 720p physical 32px sample: contrast 57, bright 43.
- T3 Dagger, R02: Retain the asymmetric hook with identifiable cutout and violet spine. The darker solid plane is intentional, not a bigger reach. 720p physical 32px sample: contrast 97, bright 55.
- T2 Gloves, R02: Retain the newly audited steel knuckle face and compact bracer; it reads without copying the taller T3 cuff. 720p physical 32px sample: contrast 180, bright 69.
- T3 Gloves, R03: Retain a raised cuff and stepped purple knuckle; shoulder-free, forearm and pair registration remain. 720p physical 32px sample: contrast 170, bright 76.
- T2 Hammer, R01: Retain small pointed counterface and solid angular block across a thin handle. It reads without magic effects. 720p physical 32px sample: contrast 59, bright 32.
- T3 Hammer, R01: Retain broad paired rectangular faces separated by a central V; larger dark/bright masses differ from the narrow T2 head. 720p physical 32px sample: contrast 82, bright 44.
- T2 Saber, R01: Retain hooked basket and steep narrow crescent. One clear long sweep leaves generous dark space. 720p physical 32px sample: contrast 54, bright 32.
- T3 Saber, R01: Retain flatter, forward-swept blade with greater side projection; the prominent profile differs from the T2 upright sickle. 720p physical 32px sample: contrast 64, bright 40.
- T2 Slingshot, R02: Retain broadened wrapped yoke with angular open notch; unlike curvy wood T1, purple wrapped diagonal is not just a tint. 720p physical 32px sample: contrast 54, bright 25.
- T3 Slingshot, R01: Retain asymmetric sharply faceted and copper-inlaid opening; the gap keeps the two sides distinct. Fine details are small at HD. 720p physical 32px sample: contrast 87, bright 38.
- T2 Spellbook, R01: Retain two tall pale pages and sharp copper corners; vertical spine is prominent at 32px. 720p physical 32px sample: contrast 293, bright 257.
- T3 Spellbook, R01: Retain a low landscape page fan with upward turning leaf and purple outer corners; different profile from the taller T2 open volume. 720p physical 32px sample: contrast 230, bright 179.
- T2 Sword, R02: Retain broad tapered steel slab and darker indigo bevel; R02 is deliberately wider than the bronze needle. 720p physical 32px sample: contrast 150, bright 92.
- T3 Sword, R03: Retain deep cut-in shoulder and gold terminal face; lower blade mass differs by outline rather than just hue. 720p physical 32px sample: contrast 165, bright 147.
- T3 Wand, R03: Retain open three-prong shrine crown separated from broad base. Brighter than T2 with an interrupted outline, not a color-only variant. 720p physical 32px sample: contrast 105, bright 79.

Borderline soft reads are not promoted to passes: T2 Slingshot, T2 Hammer and T2 Saber hold visible recognizable silhouettes but their tiny bronze/silver details are dark in HD. They were not altered without an additional explicit justification to keep this a bounded pass. The prior five live candidates are unchanged. W2 product and shared W1 are unchanged.
