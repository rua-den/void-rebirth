# V14 audio assets: provenance

The owner approved third-party free audio for V1.0.1, replacing the earlier "procedural only"
rule. Only **CC0 1.0** material is used, so no in-game credit is required. Each licence was read
on the file's own OpenGameArt page on **2026-12-24**. No NC, ND, SA, GPL-only or unclear files.

The synthesiser (`game/presentation/audio/audio_synth.gd`, original project code) remains as the
fallback for a missing file. The cue-to-file table is `game/presentation/audio/audio_catalog.gd`.

## Music (`music/`, stereo OGG Vorbis 112 kbps, -17 LUFS integrated, true peak below -1 dBTP)

Rebuild with `python3 -I assets/audio/build_music.py <downloads> <out>` (lists the processing).
Page URLs are `https://opengameart.org/content/<slug>`.

| File | Title, author | Page slug | Licence | Changes | SHA-256 |
|---|---|---|---|---|---|
| `menu.ogg` | Epic Endgame Cinematic, cynicmusic | `epic-endgame-cinematic` | CC0 | quiet edges cut, 0.5 s loop crossfade; gain to -17 LUFS, limiter, re-encoded | `4edcd74e52407899dcf313ac8e8e3a166d0fc131da10a68cfa96f5aa10ba9afa` |
| `area_01.ogg` | Determined Pursuit (epic orchestra loop), Emma_MA | `determined-pursuit-epic-orchestra-loop` | CC0 | author's loop; gain to -17 LUFS, limiter, re-encoded | `e65cf79b2885a386a669cdd700ee0ad33c6b38bd62fb60f4afaf7acf2366ce63` |
| `area_02.ogg` | Battle Theme A, cynicmusic | `battle-theme-a` | CC0 | quiet edges cut, 1.6 s loop crossfade; gain to -17 LUFS, limiter, re-encoded | `78ff9f0f71c72400bbcf225b7ed6643d266ebd41f54f19a1b2d37e9fc79b7a74` |
| `area_03.ogg` | War Theme, Spring Spring | `war-theme` | CC0 | quiet edges cut, 1.2 s loop crossfade; gain to -17 LUFS, limiter, re-encoded | `7049ab24f59da37f0127f57cd36cd4cea76207ccd47197e2aff44e8868244777` |
| `boss.ogg` | Epic Boss Battle (Seamlessly Looping), Juhani Junkala (SubspaceAudio) | `boss-battle-music` | CC0 | author's loop; gain to -17 LUFS, limiter, re-encoded | `ff40b8b5428e7eec95f148c827bbb570e76a5170d36dcf79a14a1362c71c4a6c` |
| `victory.ogg` | Victory Fanfare Short, cynicmusic | `victory-fanfare-short` | CC0 | silence trimmed, fade-out; gain to -17 LUFS, limiter, re-encoded | `cb3201c7bd79c4fa18adfd0bd88b9825bc38d0f4cad42732ad5b3f6aa2ab37e4` |
| `defeat.ogg` | Game Over Theme II (v1), Cleyton Kauffman | `game-over-theme-ii` | CC0 | silence trimmed, fade-out; gain to -17 LUFS, limiter, re-encoded | `ab9ec75dcaf914dac0f0a67b9f5e362aa5908e8cae0fd428281843f503622800` |
