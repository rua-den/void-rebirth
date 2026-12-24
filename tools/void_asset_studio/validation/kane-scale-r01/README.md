# Kane and R01 monster scale audition · review only

[Actual 1920×1080 native Godot render](scale_lineup.png) · [Numeric receipt](scale_lineup.json) · [ImageGen brief / blocked result](IMAGEGEN_BRIEF.md)

**Kane appearance generation: BLOCKED** (ImageGen 429 quota). No pixels were generated, and the authentic existing live outlined equipment rig is unchanged (approximately 96 px visible height at this bench's 0.32× authoring scale). The branding has purple eyes; the actual live bare rig in this capture does not visibly show eyes or a chest rune. The requested eye/rune treatment remains a proposed style-only upgrade. Use void-production-art with the current asset-lock before eventually normalizing a returned sprite. No code-art fallback.

**Monster scale audition: PASS, static render only.** The same-ground lineup uses original stock enemies (row 1), the previous R01 encounter cell sizes (row 2), new proposed per-role visible alpha bounds (row 3). No pixels of the original atlas changed. All 8 use the original scene region and cell-local feet pivot; no per-role stretching. The total visible bounds include weapons, claws/crest where present, not just skeletal body. Floor aligns to declared pivot, not automatically to the lowest alpha pixel.

|Enemy|Suggested visible height at this 1080p review (px)|Previous staging height (approx. px)|Rationale|
|---|---:|---:|---|
|Swarmer|58|48|Small, dangerous hooks read without dwarfing the Grunt.|
|Grunt|78|54|Larger melee footprint; eye/blade read clearly.|
|Brute|132|90|Heavy silhouette restores weight while avoiding stock tall-and-slim proportions.|
|Spitter|85|69|Sac/muzzle readable; below Kane's standing silhouette.|
|Shieldbearer|112|96|Shield reads taller than ordinary foes.|
|Hollow Warden|175|128|Crown/blade silhouette visibly boss-sized.|
|Mire Matron|135|142|Wide-legged profile, intentionally lower than Warden; retains readable green sac.|
|Quarry Colossus|210|153|Largest and heaviest target, strong amber crest. |

These heights are proposed visual settings in a single isolated 1080p viewport, **not** approval of collision sizes, stats, animation, production camera scale or encounter logic. Use `target_visible_height / atlas_alpha_bounds_height` as the uniform scale factor; preserve the current feet pivot. The official asset contract and original 15 bones/17 mounts are untouched.

## Reproducibility

Base `33f854082b6c11200a455274bca974eaf4688468`. From `tools/void_asset_studio/validation`, in Python/Pillow environment run `python kane-scale-r01/run_scale.py --out <fresh-evidence-dir>` with a graphical Godot 4.8 Standard device. Existing staging helper copies only the reviewed pack, real live Kane renderer and stock visual reference resources into an isolated project. Actual result: Godot `4.8.stable.official.6b1d9928d`, Linux X11 Mesa llvmpipe, 1920×1080 screenshot and native receipt, zero script/engine errors, 8/8 valid scene registrations and 1 shared texture RID. No live W2, save, physics, attacks, or hardware acceptance. Owner scale/appearance and actual native production motion remain HOLD.
