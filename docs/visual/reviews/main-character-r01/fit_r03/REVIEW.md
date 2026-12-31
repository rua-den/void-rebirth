# Main Character R03 — compact proportion art audition

**GO to show owner the visual direction. Native / runtime / gameplay parity HOLD.** Owner asked that the main not look tall or disproportionate. Keep the original smooth near-black stickman treatment (no volumetric capsule joints), but compare a genuinely compact visual proportion proposal with current proportions. R02 source-only armor preserved at `a563657a41e69c35f1a17f982be5f7ada75e5f84`. No ImageGen, actual gameplay, rig code, animation library, hitbox, contact authority, item, save, stats, or permanent default changed.

## Review the same-ground comparison

- [Idle A/B, both facings and 0.32×](comparison-idle.png)
- [Run A/B](comparison-run.png)
- [Slash_1 pose sample A/B](comparison-slash_1.png)
- [Compact steel material atlas](armor_r03_compact_material.png) · [proposed registration/mount data](fit_manifest.json)

![R03 compact audition](comparison-idle.png)

**A** = current stock proportions + R02 source-fit armor, using exact real headless Godot pose/mount data. **B** = new artist-space compact mannequin derived from those poses, not the same authoritative skeletal dimensions. The board is deterministic compositing from actual source art/pose data, **not native framebuffer** and not an integrated equip. Both use identical original sword image, basis, region, pose orientation and scale; the weapon moves only by the projected wrist/arm-chain translation. Same floor, same enlargement and same 0.32×. The pre-existing neutral old body masks, near/far colors and muted rim remain exact; no highlighted individual joints.

## Results: neutral targets met in projected preview

Measurements are offline alpha32 projected pixels and coordinate-derived approximations, not native engine rendering/benchmarks.

| Idle at actual 0.32× preview | A | B | Target |
|---|---:|---:|---:|
| Character+armor drawable height (weapon excluded) | 103 | **90** | 85–90 |
| Visible head fill width (same logical head) | 25 | **26** | 24–26 |
| Approx. vertical neck gap | 3.62 | **1.29** | 1–2 |
| Hip-to-ground height | 45.76 | **37.12** | 35–39 |
| Chest+shoulder bounding width | 16 | **19** | 17–22 |
| Waist bounding width | 16 | **12** | 9–12 |

Same values both facings; head pixel width differs only due raster position, not enlarged logical head. Run height 100→87, slash_1 pose height 96→84 (neutral target applies idle, not dynamic pose). Character + armor lower bound includes unchanged old body rim. Six sampled B states (three poses × both facings): both shoulder/head and shoulder/helmet alpha32 overlap = 0 after bounded pivot tuning; bracer alpha at both projected wrist centers 0; grounded boots maximum y idle/slash -2 logical px above reference floor, run planted foot 0; raised run boot -37. Actual body floor contact remains the same review ground line/old rim; real native boot fit and full temporal ground contact not established. No claim of movement parity.

Rigid sword proof: identical source pixels/registration offset, basis, region, scale and grip orientation; B sprite origin exactly projected main hand (delta 0) for all six states; B visual tip translated exactly with projected wrist. **This deliberately changes visual reach/height relative to authoritative contact coordinates**, even though the prop is not warped. Any native adoption requires explicit owner-approved visual/geometry design and independent hit/contact/cue alignment verification. Do not scale hitboxes or combat to a preview.

## Artist-space compact form

[artist_space_projection.json](artist_space_projection.json) explicitly stores projected joints/mounts, separate from real R01 headless pose evidence; there is no new Godot skeleton or actual equipped slot state. Artists' projection parameters: leg y relative to ankle ground anchor -8 ×0.8; torso vector ×0.93; neck-head vector ×0.84 (head diameter unchanged); arm vectors exact relative to translated shoulder. Feet keep original foot orientation and relative ankle/heel/toe/sole relation. Thigh attachment bases and along-bone offsets are recomputed for B's projected leg vectors. Main/offhand and corresponding bracers travel with the entire arm-chain translation, not independent fake grip offset. Original [R01 pose evidence](../fit_r01/pose_probe.json) and actual [R02 visual proposals](../fit_r02/fit_manifest.json) remain intact.

Old smooth silhouette is preserved, with stock overlap-style rendering and no seam shading; **B changes artist-space proportions by remapping positions**, not stock gameplay geometry. Proposed visible armor: wider cohesive 56×67 chest, narrower 39×33 waist/fauld, shortened thigh plates and taller ankle/boot wraps, coordinated shoulder pivots. Source helmet opening retains no baked face. Matte charcoal/steel material reduces high-frequency texture through restrained RGB smoothing (preserve structural edges, not add ornament); entire R03 atlas alpha byte-for-byte equals R02 candidate atlas. All 11 pieces use real existing named mounts in the visual proposal; the current T2 registry only renders nine, no production T2 shoulder binding invented. Original source sheets unchanged.

## Visual verdict and native handoff

B is materially more compact, with shorter neck, less dominant shin length, and stronger compact waist/torso armor relationship. Recommend B as a visual concept, but remaining standards need native review: thin bare lower-leg segments still visible above the taller boots; front circular face outline remains the shared stickman identity; steel texture legibility under actual camera lighting, all animation frames, and weapon/armor overlap under every family differs from an isolated offline sample. Enlarging/changing greave geometry, suppressing the original body outline or changing a real rig must be an explicit subsequent design decision. No new weapon/armor source generated here.

Current game has 15 existing weapon families (35 legal family×tier visual combinations identified by QA), five visible wearable slots across allowed T1–T3 plus necklace/ring icon-only. Separate Dev/QA actual equip harness must validate legal authoritative gear rows, correct source art/grip or pair bindings, both facings, partial/full/mixed/unequip/reload, idle/run/contact/recovery/terminal and native 720p/1080p visual/authority parity. This R03 art proposal is only the Warrior T2 example, not an approval of all families or actual runtime art. Native framebuffer and performance NOT_RUN.

Reproduce via `python fit_r03.py.txt <isolated_repo> <R01_review_dir> <R02_review_dir> <output_dir>` with Pillow, NumPy, SciPy. Review paths excluded from Godot import by .gdignore. Do not use as shipping runtime input without a separate approval.
