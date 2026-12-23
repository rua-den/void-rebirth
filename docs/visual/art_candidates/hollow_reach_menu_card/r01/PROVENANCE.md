# Provenance and reproducibility

One original opaque source was generated using OpenAI ImageGen for VOID REBIRTH. The game's previously existing menu was inspected only for composition and palette; no third-party pixels, gameplay captures, typography, logos or hero imagery are baked into this source. The intact ImageGen PNG is included as approved source material. See `prompt.md` for the exact generation brief.

- Source PNG: 1,592,240 bytes; CRC32 `9ee31fe2`; SHA-256 `70de68567cb51eeb94672a312fe8b11898fa1701f9fb4162f4c7e507f9343762`.
- Menu master: source top-left rectangle `[4,2,1664,936]`, uniform Lanczos resample to 1920×1080 RGB, WebP quality 94/method 6; 108,228 bytes.
- Card: decoded-master rectangle `[548,494,960,360]`, uniform 0.8× Lanczos resample, lossless RGB WebP; 105,308 bytes. No tone, geometry or art substitution.
- Preserve the exact `hollow-reach-review-manifest.json` generation contract, not just a visually similar PNG/WebP.

This is a manual non-equipment, non-icon, non-VFX background candidate under the pinned repository art style and review procedures. There is no fictitious v3.4 `validate_handoff --publish` result for this type. Independent structural checks verified RGB mode, dimensions, all SHA-256 values, source and card crop bounds/ratios, and that the decoded lossless review card is byte-identical to the specified Lanczos resize of the single decoded master region.

Run `sha256sum -c SHA256SUMS.txt` in this folder. Independent Godot import/visual fit was performed only in disposable local checkouts; see `GODOT_FIT.md`.
