# VOID REBIRTH V0.9 | Independent integration review

**Exercised Linux runtime and matched combat: PASS. Windows target and performance: NOT_RUN. Owner approval: pending. No reverse merge or V1.0 release.**

- Exact tested candidate: e23571efee8c96d283bf4a2c2f76344e4cef7627.
- Exact tested main: 029915647a2eb513ce675f76816e5087f088eeca.
- Dispatch c83d8b43dccbe56f9313eaff2df08e55683d1eba differs from the candidate only in the handoff Markdown.
- Godot 4.7.2.stable.official.ed1daf0bf and verified GUT 9.7.1. Linux x86_64; X11 OpenGL Compatibility/Mesa llvmpipe for rendered work. Separate checkouts, saves, XDG dirs and caches. The bootstrap copy only changes its designated isolated user-data directory. No implementation/content changes, balance tuning, main merge or tag.

| Criterion | Result | Evidence |
|---|---|---|
| Clean import, F00, manifest, F14, normal entry | **PASS** | 29 suites / 77 scripts each: main 696/696 and candidate 700/700. Separate F00 2/2 on both; all six deliberate faults rejected per ref; F14 launch smoke and real default menu. No error markers in canonical engine receipts. |
| V03 actor binding, batched reversal, stale death | **PASS** | Exact candidate tests overlaid on unmodified main in isolated test copy: five pass, three expected failures. All three pass on candidate; full V03 34/34 (main 31/31). |
| F03 clock and matched combat | **PASS** | F03 candidate 64/64 vs 63/63. New 300-tick actual combat fixture matches 1×/2×/4× with pause against direct fixed steps. Independent facade harness, seed 1: six baseline/candidate trace pairs matched byte-for-byte across both classes and speeds. Both 4× cases also matched with the live ArenaView and frame callbacks attached. |
| Lifecycle, pause/hitch/minimize, loot/equip/reload | **PASS within coverage** | Adapter minimize/restore without catch-up; matched earned loot, equip, leave/save/reload, class switch and restart. Death/retry and stale refs covered in DEMO1/V03 and naturally in Warrior bot. No native Windows minimize test. |
| 30 waves, Warden, farm | **PASS within coverage** | F07 canonical 30-wave/farm fixture uses a strengthened test player; F07 enrage and four-add fixture passes. Separate seed-1 runs under ordinary rules, with earned drops only, beat wave 30 in both classes on both SHAs. Real default menu reopened the earned Warrior profile into Farm Cycle 1. Boss footage uses a wave-30 test save, not a filmed 30-wave climb. Rendered enrage and extended farm not visually checked. |
| Production labs | **PASS within coverage** | Four motion_v07 and two equipment_v08 smokes; both inherited labs open and run. Native spot-checks: 702 weapon and 228 gauntlet transform samples; bow draw, scythe carry, and gauntlet impact PNG samples match V0.8.1 byte-for-byte. No need to repeat the full gallery. The new audition rig/weapons are not equipped in the default arena, which intentionally retains main's live PlayerRig. |
| Windows RTX A1000 4 GB / performance | **NOT_RUN** | Linux software-rendered output is visual evidence only, not a target FPS measurement. |

The 182 tracked paths under game/domain, game/application, game/controllers, and game/content are byte/mode-identical to main. After the mechanical merge the runtime delta is ArenaView presentation only. The baseline overlay loses the first same-tick cast and still accepts the old actor before frame presentation; a 0 → 2.5 → 0 reversal accumulates no gait instead of ~0.04107 turns; stale death moves the replacement from (12, 18) to (120, 180). Candidate passes the exact expectations, including display-only interpolation not advancing gait again.

### Ordinary seed-1 progression

| Class | Identical results on main and V0.9 |
|---|---|
| Warrior | Clears wave 30, 52,632 steps, nine attempts (four failed at wave 30), level 24 with 724 XP in level. |
| Mage | Clears wave 30, 52,902 steps, one attempt, level 23 with 286 XP in level. |

Both end with earned Iron Falchion, Ironbound Mail, and Ember Sigil. This supersedes the prior seed-1 gap for these SHAs, not a guarantee of balance across seeds. The independent facade harness matches commands within each speed pair; F03 is separate rate-to-rate evidence. The 4× batched checks may end at 2,401 instead of 2,400 ticks, the same on both refs.

## Rendered judgment and developer handoff

**No new must-fix regression found in the exercised Linux scope.** Warrior pursuit and close swings read distinctly from Mage's planted cast and staff-to-target electrical cue. That is feedback on the live rig, not approval of the audition gallery.

- **P2 inherited presentation: Warden's head and upper torso are hidden by the top HUD at the wave-30 reveal.** Both refs show it at 1920×1080. Repro: isolated test profile at wave 30, Warrior, start from the default menu and inspect the first seconds. See [main above, V0.9 below](evidence/warden-hud-main-vs-v09.jpg). Give the reveal screen space with a presentation-only viewport/HUD safe area or temporarily compact boss strip. Do not change authoritative spawn position, hitboxes or combat timing. Recheck the full silhouette and first visible swing at native laptop size.
- The V0.8.1 bow/scythe/gauntlet visual nits remain inherited lab work. No domain or composition change requested by this review.

[Godot gameplay highlights](evidence/VOID-V09-Godot-Gameplay.mp4), muted 960×540 excerpt of 1920×1080 desktop capture: 0:00–0:09 Warrior including pause; 0:09–0:20 Mage; 0:20–0:33 Warden from the **wave-30 test save**; 0:33–0:38 **earned** Farm Cycle 1. Decoded to the end without errors. See [verification receipt](evidence/verification.json) and [commands/logs/traces archive](evidence/verification-logs-and-traces.zip).

**Next:** Finish the Windows target check and owner review, re-pin main immediately before any owner-approved reverse merge, then test the final merge SHA. Do not start V1.0 on this branch.
