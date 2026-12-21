# Main Stickman Core — repository reference pack V1

Use these actual images directly from this checkout; no chat attachment is required for the independent prototype trial. This folder contains references only, not runtime sprites, a finished atlas, or a rig.

| File | Intended use |
|---|---|
| [front.webp](front.webp) | Primary segmentation source; full original crop dimensions, 210 x 360. Includes background and ground shadow: remove them independently. |
| [action-poses.webp](action-poses.webp) | Supporting pose silhouettes for idle, run, attack windup, dash and hit. |
| [concept-overview.webp](concept-overview.webp) | Complete sheet thumbnail for layout and front/side/back context; not suitable for reading fine print. |
| [manifest.json](manifest.json) | Source and derived SHA-256 hashes, dimensions and provenance. |
| [SHA256SUMS](SHA256SUMS) | Check all three repository reference files. |

The owner chat reference is the 1536 x 1152 design sheet named 1000002886.png (actual WebP encoding). These are checksum-verified compressed derivatives. The original binary and the separate eleven concept-v1 PNGs are not in this pack. The front crop retains source sampling dimensions, but color/edge pixels may differ through recompression. Use the crop directly; do not try to crop the thumbnail or recreate tiny labels. This repository-only trial is an explicitly limited derived-source test, not a byte-identical replication of the earlier original-input prototype.

## Art observations transcribed from the owner sheet

- Dark round head, charcoal/graphite body with violet reflected highlights, angular bright purple/white eyes, small violet V mark on chest, broad fists and boots. Front neutral stance has slightly spread legs and arms; side/back drawings are supporting references only. Back has a diamond mark.
- Palette labels: Void Black, Graphite Gray, Accent Gray, Void Purple, Energy Purple, Glow (VFX). Sample primary colors from front.webp; do not infer exact hexadecimal values from the thumbnail.
- Guide annotation says approximately 4.5 heads tall, but actual front silhouette has substantially fewer head heights. Measure the front silhouette rather than imposing the inconsistent diagram; document this proposed choice.
- Pose strip: idle, running stride, attack windup with purple slash, forward dash with trailing purple streaks, hit recoil. Death is a required trial clip, not depicted in this strip.
- Joints named in sheet: Head (Root), Shoulder L/R, Elbow L/R, Wrist L/R, Hip (Root/L/R), Knee L/R, Ankle L/R. For this trial, a shared pelvis root and separate head bone make a practical hierarchy.
- Attachments: head (helmet/headgear/aura), shoulders L/R (pauldrons/cloak/effects), weapon hand (main), off-hand, back (cape/wings), VFX body and VFX feet. Stable marker IDs are specified in the flow.
- Preserve common body modularity and class-independent rig; no new gameplay/hitbox or timing changes are authorized. Use original art as review source, not the complete board as a game sprite.
