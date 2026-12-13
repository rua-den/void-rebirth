# VOID REBIRTH V0.8.1 — independent base-lock review

**Technical PASS. Visual PASS with nits for this base-lock review; five fits usable for audition.** All 41 action recordings, five loadout reels and 101 case sheets checked. Visual counts: 26 PASS, 15 PASS with nit, zero blocking FAIL. Owner final acceptance PENDING; not V1.0 or a main merge. Tested exact implementation `f512b98549ed7dfe36be6e94c669aa3e7d45a7dc`. Dispatch `0fc95d2` changes only `docs/visual/MILO_HANDOFF.md`. Comparative baseline is the frozen V0.8 review `a7fe1c2fe7f0f95a55b2f8828350fb937258f1ba`. V0.8 evidence remains intact.

## Executed verification

| Criterion | Verdict | Evidence |
|---|---|---|
| Pinned engine/import/normal startup | PASS | Godot 4.7.2.stable.official.ed1daf0bf, clean isolated import and exact default MVP startup. Compatibility / Linux X11 / Mesa llvmpipe. No parsing errors. |
| Four original smokes | PASS | Original 12,346; polish 2,484; Heroic Slash zero failures; Cast 1,442, zero failures. |
| Equipment and character base | PASS | Equipment 101 combinations × both facings, 19,988 samples; base lock 18,744 samples; all passed. 15 bones, 8 legacy markers and 17 total mounts; armor off by default, armor/body-only, swap, socket and mirrored-phase checks. No positive armor-floor envelope. |
| Existing gameplay and bootstrap | PASS | 428/428 canonical and 2/2 F00; six negative controls correctly rejected; normal gameplay entry remains unchanged. |
| Pure JS offline author oracle | PASS (reproduced) | Actual Node CLI on exact candidate returned 82,172 samples, 101 rows, no failures. This does not substitute for framebuffer review. |
| Motion and rate scope | PASS | 36/41 original entry poses unchanged. Only three direct motion overlays plus two derived drills differ; original files, all IDs, authored timing/metadata, ready/dead endpoints, item and combat rules unchanged. Neutral 1.0, 9 attack, 2 cast, 3 gait, 27 fixed. Branch implements a presentation-phase seam, not gameplay item modifiers, damage, cooldown, balance or movement authority. |
| Target Windows and gameplay item rates | NOT_RUN | Linux software output is not validation on the owner's GPU. Gameplay speed integration is out of scope. |

[Exact execution and test output](EXECUTION.txt) · [Owner clip ledger](OWNER_REVIEW.md) · [Portable gallery](index.html) · [Hashes and rendered segments](manifest.json).

## Body, palette and fitting

- **Framebuffer palette PASS.** The interior of the head is exactly **#17171C**, and the primary and far-limb **#17171C / #29292F** both appear in interior pixels of the bare-body panes in right and left facings. Sampled the whole native 1920×1080 views, excluding antialiased edge claims. [Same-phase native board](sheets/palette-and-bare-feet.jpg) · [R bare PNG](sheets/idle-right-bare-0.000.png) · [L bare PNG](sheets/idle-left-bare-0.000.png) · [R armor PNG](sheets/idle-right-armor-0.000.png).
- **Bare sole PASS with a small stance nit.** Rounded shin ends replace the horizontal bar. Neither pane shows an exact interior body pixel below the preview floor in 60 bare frames across idle, walk, run, jump, land, dodge and death, both facings. Grounded frames read as touching rather than floating; separated jump frames are expected. Independent 1 ms pose sampling verifies the old sole envelope, but ankle-X makes the visible contact center drift about **1.0–1.04 native px** in the strongest sampled grounded gait intervals relative to the moving preview belt. The legacy planted heel/toe point stayed within about 0.15 logical px within the corresponding piece of support. This is a small visual pivot change, not a movement regression or reason to change the hidden solver. [Native contact frames](sheets/foot-contact-native.jpg) · [decoded consecutive Run seam frames](sheets/run-loop-native.jpg). No conspicuous new skate in the recorded game-sized panes.
- Armor is optional in the current renderer; muted boots remain separate mount art (exact #35313F interior observed in right and left armor-on frames), not permanent purple feet. Weapon and shoulder fit is still prototype art. Shield can mask the sword on gather/recovery; the rear cuff can still merge with the torso/thigh during guard or landing. These are presentation nits, not detachments, hand-swap leaks or floor penetrations.

## Revised actions, exact replay windows

Independent transformed-prop polygon clearance against the actual 40 px head circle sampled at 1 ms. This is geometry on the exact runtime rig, checked against native frames—not a gameplay hitbox test.

| Previously flagged source | V0.8 window | V0.8.1 actual result |
|---|---|---|
| Charged Release | 0.058–0.200 s | Shaft no longer crosses head. Minimum clearance −39.11 → +15.92 logical px. Free arm crowds the staff during 0.030–0.096 s of gathering (wrist-center proxy touches the shaft at the closest sample); at 0.20–0.28 s the free gesture separates clearly. This is an overlap nit, not a new head strike. [Godot poses](sheets/diagnostic/cast_release.jpg) · [full A/B](comparisons/cast_release-AB.mp4). |
| Mage Drill | 2.878–3.020 s | Same inherited repair; body pose and all drill timing retained, +15.92 px min clearance. [Godot poses](sheets/diagnostic/mage_drill.jpg) · [full A/B](comparisons/mage_drill-AB.mp4). |
| Combo 3 | 0.040–0.051 / 0.180–0.185 s | Both old blade crossovers removed; min −9.34 → +2.56 px. Narrow clearance about 0.801 s; third sweep around 0.86 s still fast (actual 120 Hz tip finite-difference peak ~5,540 logical px/s vs ~9,545 in V0.8). Speed is not a discontinuity by itself. [Original problem windows](sheets/diagnostic/combo_3.jpg) · [decoded third-sweep check](sheets/matrix/combo-third-sweep-native.jpg) · [full A/B](comparisons/combo_3-AB.mp4). |
| Warrior Drill | 0.860–0.871 / 1.000–1.005 s | Same repaired combo with intact run/attack/run structure; +2.56 px min measured. [Godot poses](sheets/diagnostic/warrior_drill.jpg) · [full A/B](comparisons/warrior_drill-AB.mp4). |
| Heavy Slash | 0.208–0.257 s | Old shallow tangent clears, −3.30 → +11.09 px. [Godot poses](sheets/diagnostic/heavy_slash.jpg) · [full A/B](comparisons/heavy_slash-AB.mp4). |

Heroic Cast is not Charged Release and was not reauthored. Run and Heroic Slash I pose data are unchanged; new feet and colors are presentation applied on top. The darker, thicker bow string improves contrast in the native drawn beat; the nock stays exactly with the draw hand in 0.28–0.36 s, with no arrow or projectile gameplay introduced.

## Owner audition evidence
- Each of the **41** individual 1920×1080 H.264 Godot videos includes 1× and 0.25×, both directions, sampled every frame of each segment: three complete loops for ordinary looped clips and **ten per condition for Run**. One-shots include terminal recovery and a 24-frame hold. Equipment attacks have additional body-only material where the prop hides the body silhouette. Both panes are rendered by the engine; the gameplay pane stays native 0.32×.
- Five loadout reels and a **101-case ledger** link 606 actual armor-on matrix crops (three poses per direction). [Same-phase armor off/on on both facings](sheets/matrix/armor-same-phase.jpg). [Prior/current key poses](sheets/matrix/prior-current-key-poses.jpg).
- Each of the five synchronized A/B videos preserves all four normal/quarter direction segments. The A/B layout crops the original framebuffer panels without rescaling the character. In every direction the preceding head crossover is gone; the residual spacing and carry nits are documented per clip. See the [owner ledger](OWNER_REVIEW.md) and [source-time/gear/facing manifest](manifest.json).
- Full error-checked decode completed for all 46 native reels and all five A/B outputs. Offline HTML was validated for search/filter and relative clip playback selection; Windows rendering/performance was not run.

## Next decision

Keep the verified palette and basic bare-foot design as the audition base. If the remaining gather/third-sweep nits bother the owner, change those two visual arcs only, preserving key times, sockets and endpoints. Don't create class mechanics, item rates, retime the old drills, or redesign the body in this review. Owner visual acceptance remains pending.
