# Weapon renewal: actual W2 starters versus future designs

Exact earlier art d51c980600257b6d6018f5862975ab5f007cdfcf; canonical v3.4 reference 04761928f20d847de56c902ccd579ecd0ae5971d. Renderer: Linux Godot 4.8 stock W2 host 6abb61ec164973bc1cbfcf1ead94b74bfeba9acf, tree 65d38d924642ea62e80f5402c4a21c27ef557e0b, 860/860 tracked host files matched before measuring. No product write, W1 shared-file edit, promotion or owner approval. Two reference boards at f1e12ca informed shape, negative space and broad material; no reference pixels, borders or backgrounds are published.

**9/33 selected revisions + 24 retained baselines.** Current playable base: 5/5 selected upgrades. Future rows with an existing baseline: 4 selected upgrades, 24 retained. Two further Tier III rows explicitly absent/unattempted; nothing filled their place. These are appearances, not new gameplay items. One further R03 starter-glove source was genuinely made, tested and explicitly rejected; it does not count as a selected package.

## Five equipped starter appearances

| Family | Actual stock → review | Bright inventory pixels HD / FHD at exactly 32px | What the choice buys / tradeoff |
|---|---|---|---|
| Sword | R02 → R03 | 54→83 / 53→82 | The new Sunedge interior carries one broad light bronze face and dark opposing side while the entire stock R02 alpha remains byte-identical. Same exact legacy cell and grip; not a wider blade. |
| Slingshot | R01 → R02 | 21→30 / 21→34 | Thicker honey-wood facet under the same fork ends, wrapped grip readable. Dynamic bands/pouch unchanged; brighter elements, not a universal increase in whole-fork contrast. |
| Wand | R02 → R03 | 19→43 / 20→34 | R03 gains a clearer starter crystal and pale wood facet in the Pack, and its slimmer shaft differs from the T2 ring/T3 crown. The old held R02 has more mass (8,937 versus 6,399 alpha≥128 source pixels). Native paired release confirms unchanged stock body-side emitter, not a new tip anchor or a bigger staff. |
| Gloves | R01 → R04 | 81→163 / 80→160 | R04, not the rejected R03: a broad pale-slate back-of-hand panel with a short bronze finger row reads on the dark body. Retains exact paired R01 alpha. Qty and scale of copper/turquoise accents keep it below higher-tier armored cuffs. |
| Dagger | R01 → R03 | 34→74 / 38→73 | Original hooked guard has more character. R03 offers far clearer warm side/pewter plane against the arena at the same reach, but simpler guard; show both to owner. |

The reference swatches above count Godot-rendered pixels whose BT.709 luminance is at least 54 above the local tile. This is not item quality, and real Pack cells need not be 32 physical pixels. Actual no-argument menu/equip/Start and editor F5 are independent witnesses where named, not inferred from a screenshot. Technical fit, direction, readability, owner approval and product promotion are independent.

Gloves R03 rejection: at HD true-32 bright pixels 81→10; HD +12 held punch Y>100, 4→1 on both sides, and 7→3 on both FHD sides. Both poses/events passed and both sprite alpha masks exactly matched R01. A technically aligned visual can still be a visual regression. The final retained/selected glove is named above, not R03.

## Higher-tier original or retained

- **T2 Bow R02**: Broader, unbroken amber leaves replace orange wire; the negative C and original terminal caps remain. No separate string, draw or new action implied. Bright sample HD/FHD 13→13 / 14→16.
- **T2 Wand R02**: A single moon ring and pale stone replace a nearly black ball; held shaft, reach, registry and release remain fixed. Bright sample HD/FHD 31→50 / 26→51.
- **T2 Claws R02**: Two broad pewter-violet talon edges and a single cool cuff facet replace very thin dark ribs; openings and hand registration remain. Both held claws and a paired inventory icon, static presentation only. Bright sample HD/FHD 34→85 / 32→79.
- **T3 Bow R02**: Overlapping silver-violet tapered plates now read apart from T2 amber leaves. Their forked internal windows still soften at 32 px; outer crescent remains slim. Bright sample HD/FHD 6→30 / 7→29.

Every retained row has an individual reason, prior revision, exact chosen atlas/icon hash and per-resolution numerical measures in WEAPON_RENEWAL_33_AUDIT.csv. T2 Crossbow and T2 Knuckle Dusters remain baseline-only low-contrast reservations, not unconditional visual passes. They have no generated T3 partner. No attempt, edit, retry, alias or substitute was made for the absent T3 rows.

Bows and paired Claws are static-fit witnesses only. The stock idle puts the Bow near horizontal; no separate aim/draw/IK was authored. The trial Wand action can be used to check a future visual without implementing a tier skill. Afterimages, hitboxes, animation timing, range, gameplay and performance were not modified by this art work.

See FIVE_PLAYABLE_NATIVE_BEFORE_AFTER.png and each selected package’s style_preview.png / style_review.md. Art review only; target Windows/iGPU, fresh export and owner visual acceptance NOT RUN.

Independent QA: the normal W2 menu → Pack → compare/Stash/equip → battle route passed in all four R02/R03 runs for Sword and Wand. The T1 Slingshot also has a literal editor F5 fresh-profile witness, plus a separate no-argument in-engine video. Dagger has independent normal Pack/equip and hit/loss. Emberguard R04 has independent raw-frame remeasurement rather than a second execution: both sockets are registered but the far glove is hidden by the stock body at +12 in both old and new; a paired icon is not proof that both fists are visible at contact.

Wand specific limit: unchanged launch anchor is body-side in stock, about 18–19 HD pixels from the nearest changed wand pixel. R03 is visibly finer than R02; it is recommended for a distinct material/Pack identity, not because of greater held mass. A future tip-emitter change would be separate gameplay/presentation work.
