# VOID REBIRTH / Equipment tier-up prompt

Attach the **single transparent equipment PNG** from `templates/` to ChatGPT image editing. Fill in the three fields below. The annotated guide is optional; don't feed it in as the image to be edited.

```text
Edit the attached VOID REBIRTH equipment sprite. Do not generate a new sprite sheet.

Item: [e.g. Warrior sword]
Upgrade: [e.g. Tier 1 → Tier 2]
Change: [e.g. Add one engraved violet channel and a brighter blade bevel. Keep graphite steel.]

LOCK: Use the attached transparent PNG as the base. Preserve the canvas, viewing angle, orientation, silhouette, scale, margins, and exact grip location. For a sword, preserve the blade tip and guard. For a bow, leave the string area transparent; the game draws the string. Change only the material and detail inside the existing silhouette.

Return one isolated transparent PNG. No hands, character, background, shadow, glow, grid, text, or registration marks.
```

Check the output with `validate_and_pack.py` and confirm the grip in Godot in both facing directions. If the tier changes the item's silhouette substantially, treat it as a separate asset: register and review it rather than overwriting the locked template.
