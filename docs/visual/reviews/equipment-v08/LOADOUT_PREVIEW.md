# V0.8 — five provisional loadouts (Godot audition)
These five reels are ready to watch while the individual action audition is being recorded. Actual framebuffer capture on candidate `4b5aaa4ab3aa311731ddc94b73be51e7131bad49`; native 1920×1080 at 60 fps, 1.30× close-up and 0.32× gameplay pane. Armor proxies on/off, both facings, core locomotion and class action examples. Class labels are provisional; no gameplay or item-speed system is implemented by this lab.

| Loadout | Godot video | Fit notes |
|---|---|---|
| Warrior / Sword | [Play or download](loadouts/warrior.mp4) | Readable sword grip and carry. Heavy Slash nicks the head silhouette at about 0.24 s. |
| Mage / Staff | [Play or download](loadouts/mage.mp4) | Staff carry and grip fit. Charged Release crosses the head at 0.058–0.200 s. This is not the previously reviewed Heroic Cast. |
| Guardian / Sword + Shield | [Play or download](loadouts/guardian.mp4) | Shield leads in the bash. In the ready/recover poses some of the sword disappears behind it. |
| Ranger / Bow | [Play or download](loadouts/ranger.mp4) | Bow grip and string attach correctly; the fine string loses contrast at 0.32×. |
| Brawler / Gauntlets | [Play or download](loadouts/brawler.mp4) | Both cuffs follow the wrists. The rear cuff can merge with the body silhouette. |

[Actual Godot native-scale inspection board](sheets/matrix/targeted-native.jpg) · [Charged Release issue at exact phases](sheets/diagnostic/cast_release.jpg) · [Combo issue at exact phases](sheets/diagnostic/combo_3.jpg)

**Runtime technical PASS**, including five smoke tests, 428 canonical tests and two bootstrap tests. The lab's 101 equipment combinations were checked in both directions (19,988 samples). Visual and owner acceptance are separate; no motion library lock or merge. Windows target verification remains NOT_RUN.
