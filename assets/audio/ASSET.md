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

Downloads the music was built from (SHA-256):

- `menu`: `ChoirChordsBassMaster.wav` `3cf6f2cb4eb4c22d86da2a5fc6dbada9d9484f57f42e017f5c9b7e6096796bd6`
- `area_01`: `determined_pursuit_loop.wav` `e4f3be098b50213b56a60aefe60fffae79cd9f7c9008088f93c187ef1bbc856b`
- `area_02`: `battleThemeA.mp3` `6042399782e581d753d616bc703e66483d5eccb5fb687a20c9a552d68c49e620`
- `area_03`: `war theme ver 2_0.ogg` `1291731b7f99e58655954e5e6d1f256dc522601664bcd9c3d9d0d4618f020d3e`
- `boss`: `Juhani Junkala - Epic Boss Battle [Seamlessly Looping].wav` `35f75b4381dfbb053992876f7dfc567d9fd959d61b73954d5b1cd519753e7df1`
- `victory`: `Heavy_ConceptB.wav` `cf7aca1193530c804f41a22cfd9a2813c25d3c244fa96ad88c88c6206daa033d`
- `defeat`: `Game Over Theme II.zip` `51fcb088d326a48355d76df35d93a3871680cb68687849e435fb908923ea3eee`

## Effects (`sfx/`, 16-bit mono WAV 44.1 kHz, loudest 100 ms at -14 dBFS RMS, peak at most -3 dBFS)

Rebuild with `python3 -I assets/audio/build_sfx.py <unpacked> <out>`; its `EFFECTS` table is the exact
recipe per file (source samples, pitch, offset, gain, synthesised layers). All packs are CC0 1.0,
page `https://opengameart.org/content/<slug>`.

| Pack, author | Page slug | Download | SHA-256 of download |
|---|---|---|---|
| 20 Sword Sound Effects (Attacks), StarNinjas | `20-sword-sound-effects-attacks-and-clashes` | `sword_-_starninjas_1.zip` | `87a1fe1cfeee5f282fe06a7a9c25ab9ebf24b7674fe19171b7f2762dffb628c1` |
| Swishes Sound Pack, artisticdude | `swishes-sound-pack` | `swishes.zip` | `7980215241b739a787dcf26f660ce510bb237900968789395a86911619795693` |
| 37 hits/punches, Independent.nu (submitted by qubodup) | `37-hitspunches` | `independent_nu_ljudbank-hits_and_punches.7z` | `641c65d2e1a00002171c23e2c6fa14e925ae4c12db09d3f79d130a4538916032` |
| RPG Sound Pack, artisticdude | `rpg-sound-pack` | `rpg_sound_pack.zip` | `f80754a9c04854e30c9da89d0186540ad097309d98b41387b6e83029e2601421` |
| 80 CC0 RPG SFX, rubberduck | `80-cc0-rpg-sfx` | `80-CC0-RPG-SFX_0.zip` | `1c2f06ff4e8563b5b8b745b23cf213c1474142a69bb82bd8f5e10d9b3f7a7bbd` |
| 80 CC0 creature SFX, rubberduck | `80-cc0-creature-sfx` | `80-CC0-creature-SFX_0.zip` | `5d4002eea42f278e76543bb36e8ddd2cb978588a13271984191d8228f5d26768` |
| 80 CC0 creture SFX #2, rubberduck | `80-cc0-creture-sfx-2` | `80-CC0-creature-sfx-2.zip` | `6d251aeaaaa9c2fffed8fc2f64bab3104725ceabf9259a8441994e7a20cfe22f` |
| 100 CC0 SFX, rubberduck | `100-cc0-sfx` | `100-CC0-SFX_0.zip` | `a5c135878c132f1c59cca54e60061c296cd0ac27ad031ca2c41b8cd5cab3c706` |
| Male Grunt/Yelling sounds, HaelDB (dual OGA-BY 3.0 / CC0; used as CC0) | `male-gruntyelling-sounds` | `yelling sounds.zip` | `e9100a4e3b9dcd146993089970dc6097dcf9935fa4683b196040012bad65d67a` |

| File | SHA-256 |
|---|---|
| `boss_death_1.wav` | `502c1ead9a9de989cd3bc285273b92316ffd94dd2ca9d90301b113086817ab2f` |
| `boss_enrage_1.wav` | `83b9b32fb029c77bda11a53ad56505db01bfeb0315cfbba416d549b999fcc342` |
| `boss_enrage_2.wav` | `1055bfe2aef6292f49ea288f7bbce23b0f413ca239b54fb21bb9af0501b008ef` |
| `buff_1.wav` | `25af3a0992794413efadadd35c3bcdb26604ef737ba91042b8c601c633e1f500` |
| `claw_1.wav` | `d6eba73cf4bc4d10d5189927d20f1104e3d4c5d30c6ccda4157e48cb01bae4ba` |
| `claw_2.wav` | `bc311ebc8f648ff93f7a55b66cee0399a0801084198cc08f7a64af271068b84b` |
| `claw_3.wav` | `05484b8b98e45a1eab0fea101d77742c7823535b6b136babe429e67faeb98dec` |
| `dagger_stab_1.wav` | `8ba24bb28894b971307ae2e9aba4e263c881d154b3472670b1453d036fbff86d` |
| `dagger_stab_2.wav` | `c245f235ae83dbb748632cb7d2b076195f789e489d3bc68cf2210a54373d02ec` |
| `dagger_stab_3.wav` | `2d21036c1dbc80e3433911e23b769d5d626e712d041a1e71451f741f85be4a79` |
| `enemy_death_1.wav` | `caae8e386fb34e499bd1563da9d64e475a3eaea728f580adfb7369f204aa8f34` |
| `enemy_death_2.wav` | `b7844b122d8c18a1d3ee4cb864536a50002c98223031a59b3ce8bcae89f1f122` |
| `enemy_death_3.wav` | `aa1689a1e53fb8641f62bc603c905fa508ee81c63015c8c93891f356932f01c3` |
| `enemy_death_4.wav` | `a036545a25be9ee2e92d4b202a31bdb1424f7381525e336652a5a81e173ea5d9` |
| `exp_chime_1.wav` | `cf1542d7c45a0edaddb52b05d752a8d893061c9ed838132b7bda94d3d6388278` |
| `exp_chime_2.wav` | `114791d56a206e39eca651529a11c9045190e2e1f8a53566528b0f5becc95802` |
| `exp_chime_3.wav` | `3d543f87d3af66540479b861ff9645c18cfde694ce0003dfea09cfb310c05d05` |
| `ground_slam_1.wav` | `6cc8327c60468796bc0ed367cdbbf1c605c34f7126863d93e2827f0b69fabc49` |
| `heavy_hit_1.wav` | `53a2057a26ac4690166c1f0a349e035288fd1c803f813f1ea3c96ab569c08aed` |
| `heavy_hit_2.wav` | `61f2379e507aaf92485eaadea3a8ecb8641301a1cba5f0eb859d9691e279fd47` |
| `hit_soft_1.wav` | `2159ede190cb17e0fff7c7adaa09a036933c7f3460ff31491a267984703ef5da` |
| `hit_soft_2.wav` | `18c45e05926a7c8eb386551ddd230784ab0fbe9164718227519546e360c237f0` |
| `hit_soft_3.wav` | `03e22f1fc6a0956d1a26d0717424f4cb2798ded5d6512684b7c0db1d594a5adb` |
| `hundred_fists_1.wav` | `fdffb20e6de3bf3280d997c2949abc71c6b83c9c587aba5f10cee4c634483032` |
| `level_up_1.wav` | `1843d9958f75562a25386af1440c5d77b805dc0645e87c0423cc96640decff33` |
| `loot_chime_1.wav` | `108d3a2e91afaace4267527297931dfef05fc2ec0696725934ff2d035f7020fd` |
| `loot_chime_2.wav` | `6c9ec6916fb86732aa4d792eb9710a29116b5fa9e47406de7164506acd752031` |
| `loot_rare_1.wav` | `873b5367e27b37cd12f31eb4492c88f6ca3594d2925287d4250bfa15c9e7b82c` |
| `mage_bolt_1.wav` | `77cfa061e276bb968c10d4ea9244601ad4d3d896e629587dcbaef94c161e6151` |
| `mage_bolt_2.wav` | `9596a09240cc709dab1bd7659def261bfa04917364c45d2d74d9ce8881708bba` |
| `mage_bolt_3.wav` | `8a05adb12132f0e0596015a5ff841675607dbe43928fd9712b40662809e458fc` |
| `player_down_1.wav` | `75aad85f79fbbabf4a08b3127e9c11e6a49b9d40d8c1e6694edb71388ed43d94` |
| `player_hurt_1.wav` | `972b3f1ab48446734f3513ad6941415b588cadc630034bbd39cda98555b66ee4` |
| `player_hurt_2.wav` | `14b807fb45a05c5f940d6692f5a844f37414f537fd3287345bc0e8614195e164` |
| `player_hurt_3.wav` | `0cf69f9277cbe5444dbc95f6b2e3a60029ad183e8e95edffd0e17a921a91c7d2` |
| `punch_1.wav` | `365e3e1080efeb667451cf988db008b18dda3c3bfb59c49ce6acd0e97d6d74dd` |
| `punch_2.wav` | `a3c3c579720b4d6e7ae0fc78c9d4ecd074e449e4da33f63606919b96b108cc72` |
| `punch_3.wav` | `7ecba3c47a2059b8ab13d8a5315800398350df4792c930e3fe1ea94a6979a710` |
| `rend_1.wav` | `22ce8c506cf52827317cefac13a88acf882d9991063e64df2d328cb90196061f` |
| `rising_dragon_1.wav` | `66cadf3d904a85122d2abd4b0166e4ce9667b363200683b6ce94fdcc5c471ac6` |
| `seismic_ring_1.wav` | `4767609b242573c8fb68cd30fbd34945f50f38a7e374c00de72038564f51de23` |
| `slingshot_1.wav` | `1058a3473f1925c3116b897de7d80b4a74a794ac3e41afdcd3db01fb4657d58b` |
| `slingshot_2.wav` | `97ac6aec76454c1206dc3ec9ba553b95be96e8c220b087ce9428b85b3bb4422b` |
| `slingshot_3.wav` | `e985b1cea1e07cfd3f6401c248e767462980eea9f488497908da87ce02ef4f02` |
| `sword_slash_1.wav` | `20540be4c16a9efcb6a6302b864b50c5b5e8385e10d1ae7d23feee3aa888c4c4` |
| `sword_slash_2.wav` | `1759c2a7da9a9401ae18e14bbb4687e1aed4342fb8b5c4454a35a470b202bd40` |
| `sword_slash_3.wav` | `12e7d8d035bec89141ad68306aecd0ca00993dc925e2809f48fc1e1ca4991a85` |
| `ui_click_1.wav` | `fd7acb0cccba5aa10596041744f0516f3cb51773ee7af14d1bad9e378e8ceb60` |
| `ui_confirm_1.wav` | `31d8c1d0e05c9bd97982743d7a0653d57c890df538a4036546a7c5742dbf090a` |
| `ui_focus_1.wav` | `941dfc8606292d1e8d0643fca1fb43f5239b3110ec2552f88233c39c3a5569e0` |
| `war_cry_1.wav` | `22481e1e7ad2b08a986bc6a63da0f95fea69482d8db352cb165ea681a20c3f58` |
| `whirl_1.wav` | `48436ff40d2f91df7832f1ec766c1cce4ca00c9fea7b28469275174c97f045f4` |

## Measure the fallback synthesiser

    godot --headless --path . -s res://game/presentation/audio/audio_render.gd -- --out=<dir>
    python assets/audio/analyze_wavs.py <dir>

Nothing here has been listened to by its integrator: tracks and samples were chosen from page
descriptions, tags, durations, spectra and loudness curves. The owner must judge them by ear.

## Wave 5 cue edits (CC0)

Each edit retimes an existing SFX master listed above. No external audio is required. Use FFmpeg with the indicated rate multiplier, then resample to 22050 Hz mono PCM16.

| Cue file | Source | Rate | SHA-256 |
|---|---|---|---|
| `arcane_barrage_1.wav` | `mage_bolt_2.wav` | 1.22 | `ef274012ce47cad223b701c5f6af04c181480d3b4174c67ffd799f6c1803a87f` |
| `fireball_1.wav` | `ground_slam_1.wav` | 1.23 | `eceace1717e5ee00325202e937057d58bb219a4c256257774a6b839af899c672` |
| `glyph_1.wav` | `buff_1.wav` | 0.77 | `c93e2a2a6d7fe919e45f993dfd8b7dafeea2d1e65928a64dba9218a6311272c2` |
| `arcane_nova_1.wav` | `seismic_ring_1.wav` | 1.31 | `46821c73fac42210efb5a1dbd26f72797d2bff9039e776ab216687abc2b9a2c8` |
| `frost_nova_1.wav` | `loot_rare_1.wav` | 0.81 | `df6d08abe8977cddf59559b498ad07fd9b3b54aee100e0cab0091599f426f996` |
| `tome_storm_1.wav` | `whirl_1.wav` | 1.28 | `be9f09eee9f60ef52ff29861f71c85229b7c3615c9f44414ccf23b61297a1c53` |
| `volley_1.wav` | `hundred_fists_1.wav` | 1.27 | `991ea785835bda8eadcf545ce00c1e6416e3339ca242773c005c74c32cd2f79f` |
| `piercing_shot_1.wav` | `slingshot_2.wav` | 1.38 | `ceb14f6e68b04653f1e44b8222129e3687d2244b06882199fb21d5abaa24a568` |
| `heavy_bolt_1.wav` | `slingshot_3.wav` | 0.69 | `713cd20d0aab65ea1d2fb4bf7195ae0ab7d86ade733af7e7564fcf524920d0b2` |
| `trap_1.wav` | `heavy_hit_2.wav` | 1.26 | `6f8eaade409b6d50dfc195f3e7aa36994ad799c22f95986dff952df90cc6ff9e` |
| `arrow_rain_1.wav` | `rising_dragon_1.wav` | 1.21 | `6104cd35b4a238ea2bc3a44fee7fb61f51d66d7e6506101532e38944df179f28` |
| `crescent_1.wav` | `rend_1.wav` | 1.28 | `287e7e3d823a66b6f5ea1ae68e6084ada548b1b4641a5e0bd7bc3eeecee30a6a` |
| `knife_fan_1.wav` | `sword_slash_3.wav` | 1.35 | `ab00c148a3565ae4066c89e3713bdc0c5b0a30b6b3d4885d9079e72217728af8` |
| `death_lotus_1.wav` | `whirl_1.wav` | 0.82 | `a6a7b8c217aee61db2aa17c31b2da792b7876ae40b1094d6b323fceabf93103d` |
| `crit_1.wav` | `dagger_stab_2.wav` | 1.37 | `ed1800a837d24163cf01bd3fc3070ba9db4d5830300de2b9a03a86c9020d9c0b` |
| `streak_1.wav` | `loot_chime_2.wav` | 1.16 | `4c9dad491c08ceaf2302ed6a9be7a5ef3e318c41cf272768850b743a86cc16cc` |

## W10 Scatter Bolts (CC0)

The cast combines the three existing slingshot masters into one staggered volley. One event plays the whole fan. Rebuild from this directory with FFmpeg.

```sh
cd sfx
ffmpeg -v error -y -i slingshot_1.wav -i slingshot_2.wav -i slingshot_3.wav -filter_complex "[0]asetrate=44100*1.16,aresample=22050[a];[1]asetrate=44100*1.32,aresample=22050,adelay=26[b];[2]asetrate=44100*1.46,aresample=22050,adelay=54[c];[a][b][c]amix=inputs=3:duration=longest:normalize=0,volume=0.47,alimiter=limit=0.68:level=false:latency=true" -ar 22050 -ac 1 -c:a pcm_s16le scatter_bolts_1.wav
```

SHA-256 of the committed PCM file is `cd9a5974ffbc53136825598e71efb9f36073ec3a11afa2d33de29c3f23fb360f`.
