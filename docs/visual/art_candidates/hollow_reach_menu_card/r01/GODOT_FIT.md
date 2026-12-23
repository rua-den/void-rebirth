# VOID REBIRTH P2: Hollow Reach menu + featured World card
## Scope and reproducibility
- Independent local review, exact dev `2c60371d8a960e60fdf294a39571361044039f90`, same tree `5ec5cc6088f097aa393d7e65f9516e4f5fc5f286` as main `04761928f20d847de56c902ccd579ecd0ae5971d`.
- Godot 4.8.stable.official.6b1d9928d, project-stock GL Compatibility, X11 Debian 13 Mesa llvmpipe. Windows export, physical Windows/iGPU, frame timing, VRAM residency and owner acceptance are not established.
- Literal no-script project entry capture: `godot --path project --display-driver x11 --audio-driver Dummy --resolution WIDTHxHEIGHT --position 0,0`, clean isolated profile for each window. Instrumented witness separately mounts the unchanged production main scene with no game-mode args; actual GUI key/pointer edges via Viewport.push_input and native-sized viewport captures. Playback clips use actual rendered samples at 20 presentation fps plus captioned holds/cuts; not render speed.
- Native actual outputs 1920×1080 and 1280×720, both from unchanged logical 1920×1080 viewport and stock canvas-items stretch.
- The experimental copy changes only the decorative paints: one menu-mode TextureRect, procedural menu layers suppressed only while that texture is valid; original procedural combat path retained. Isolated Area01 painting binds the same resource region, after passing the existing available/not-locked rule, preserving its original draw order and scrim; no changes to card button, area state, labels, hero or picker/controller logic. Area02 hatching remains its locked branch.
- Fresh default base, selected playable Area01, disabled Area02, actual selection/click, Tab focus owner, Pack and Sword #1 equip, and Start transition tested. All save writes occurred only inside disposable test user directories; no owner profile/branch/CI writes.
## Measured geometry and stock baseline
- 3 menu columns: left x143–613, middle x685–1185, right x1257–1777, logical y201–978. Stock wordmark label y28–143, title ornament to y171; champion preview rect x1397–1637,y193–366.
- Featured art: (695,259) 480×180 logical / 320×120 at 720p, last 40px include Hollow Reach label. Conquest chip rect (1001,269) 181×26. Separate locked art (695,541) 480×60.
- Stock fresh menu canvas draw calls 207 at 1080/206 at 720; combat 253 both. Single-sample count, not FPS.

## Exact sealed pilot R01
- Master `8eeec8c26355db368b1cc0406fddc4c45789b26a8f479b6870ffa84e31bf8e4f`, 108,228 B WebP, opaque RGB 1920×1080.
- Manifest `aad971b8c88fa524686602ba2d37be23dbfc48b66eeab7cd147883f4c04a6641`; exact backup in this directory.
- Review thumbnail `e5548268afc9acc7a252ebdae26306395e20056e595f7a13390252c526ed5af6` is an exact independent verification of a lossless 768×288 uniform Lanczos resample from [548,494,960,360] in the decoded master. Godot samples the actual 960×360 region with UV clipping; thumbnail not loaded by game.
- Engine texture bytes verified by independent decoded SHA256 `06d5d4305e104b17611c2b1b2cc95a62b1507e6ea1640b2e8188131a5c58e54d` before visual testing and at engine render time. Area01 and menu backdrop share the same imported texture RID within each process. RGB8 decoded base image 6,220,800 bytes, no mipmaps; no second candidate card allocation. Combat hides the candidate raster but keeps it cached; driver padding, total device VRAM, upload latency and physical device performance not measured.

## Result: Godot fit PASS for review only (both outputs)
- Actual pointer and key route intact on both; 46/46 stock vs R01 geometry records identical per resolution. The only candidate image in World is the available Hollow Reach card. The disabled Area02 pointer edge cannot change the complete profile. Tab reached MenuInventory as before. Test profile equips Sword #1 in Pack and actual START enters W2.
- R01 improves scene identity: top-corner Gothic arch, left/right tungsten lanterns, floor-edge violet crystals. These fit the frame strips while the plain logo backdrop avoids competition. The card shows a separately visible same-hall composition and exposes its lamp/depth without moving its title/chip. The hero silhouette and violet blade remain distinct; existing three columns and familiar panel hierarchy unchanged.
- Minimum contrast of masked solid glyph-core pixels with fixed stock backing sample positions, stock → R01:
  - 720p wordmark 8.036→8.097, Area01 label 11.843→9.876, Conquest chip 7.631→7.631.
  - 1080p wordmark 8.053→8.226, Area01 label 14.191→11.676, Conquest chip 11.402→11.402.
  - Every sampled R01 core pixel above conservative 4.5:1 target. Not an accessibility certification or anti-alias audit. Brighter card art slightly reduces title separation numerically but remains strongly legible with unchanged stock scrim.
- Locked Area02 uses the original procedural hatch + lock, not candidate texture. Actual screenshot ROI mean delta ~0.03 levels (8-bit channel) as whole-menu paint changes behind translucent card.
- Actual combat candidate texture invisible; sky/vignette nodes unchanged, floor/crystals hidden, pillars 0.55 and light 0.45. Sampled combat ambient max absolute delta 3 8-bit levels; mean per protected ROI 0.044–0.384, below same stock-vs-stock repeat means 0.080–0.514, max3. This is not full-frame identity of live simulation.
- Menu canvas calls 206→140 at 720p and 207→141 at 1080p (+1 decorative node). Combat 253→253 at both. Counts are selected Linux GL Compatibility frames, not FPS/iGPU proof or a condition to ship.
