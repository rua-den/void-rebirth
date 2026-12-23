# The Hollow Reach · Menu and World card R01

**REVIEW_ONLY** on the art intake branch. The owner approved the appearance shown in the two-resolution Godot review and authorized this art-branch publication at 10:04 ICT on 22 December 2026. This does not authorize or carry out runtime integration, export, release or a merge.

| File | Purpose |
| --- | --- |
| `hollow-reach-imagegen-source.png` | Immutable original opaque 1672×941 ImageGen pixels. |
| `hollow-reach-menu-1920x1080.webp` | One opaque menu-only composition; wordmark, labels, buttons and hero remain ordinary game layers. |
| `hollow-reach-area01-768x288.webp` | Review thumbnail of the exact same master region `[548,494,960,360]`, not a second environment. In the fit harness the existing card samples the master directly and does not import this separate derivative. |
| `hollow-reach-review-manifest.json` | Exact pre-fit sealed metadata, source crop, format budgets and SHA-256. It is retained unchanged; its pending Fit/Owner gate fields describe seal time. |
| `GODOT_FIT.md` | Independent post-seal test fixture, at 1920×1080 and 1280×720, including actual stock menu interactions and unchanged combat backdrop. The artifact approval above followed the fit run. |
| `PROVENANCE.md`, `prompt.md`, `SHA256SUMS.txt` | Source origin and instructions for byte checks. |

Target game tree: dev `2c60371d8a960e60fdf294a39571361044039f90` / main `04761928f20d847de56c902ccd579ecd0ae5971d` (same source tree). Scope is the menu backdrop and already-playable Area01 card only. The original Area02 lock/coming-soon surface, arena, combat backdrop, controls, rig and gameplay stay unchanged. This directory is excluded from Godot import and export by `docs/.gdignore` and the `docs/*` export preset filter.

Dated owner appearance decision covers visual R01 discussed here; it is not Windows/iGPU qualification or performance sign-off.
