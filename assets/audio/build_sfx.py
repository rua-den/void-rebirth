#!/usr/bin/env python3
"""Rebuilds assets/audio/sfx/*.wav from the CC0 packs listed in ASSET.md.

Usage: python3 -I build_sfx.py <unpacked-dir> <out-dir>
<unpacked-dir> holds one folder per pack (names in PACKS), each with the pack's audio files flat.
Needs ffmpeg and numpy. Each effect layers trimmed, re-pitched pack samples with a few synthesised
layers (sub boom, chime, rise: project code), then is cut, faded and levelled: loudest 100 ms
at LOUD_DB RMS, peak at most PEAK_DB. 16-bit mono 44.1 kHz.
"""
import pathlib
import subprocess
import sys
import wave

import numpy as np

RATE = 44100
LOUD_DB = -14.0
PEAK_DB = -3.0
# folder prefix in a layer name -> pack folder
PACKS = {
    "sw": "sfx_sword", "sh": "sfx_swish", "hit": "sfx_hits", "rpg": "sfx_rpg", "r80": "sfx_rpg80",
    "cr": "sfx_crea", "cr2": "sfx_crea2", "gen": "sfx_100", "yell": "sfx_yell",
}


def S(name, at=0.0, db=0.0, pitch=1.0):
    return ("file", name, at, db, pitch)


def boom(at=0.0, db=0.0, length=0.6, f0=95.0, f1=34.0):
    return ("boom", (length, f0, f1), at, db, 1.0)


def chime(notes, at=0.0, db=0.0, step=0.07, length=0.5):
    return ("chime", (notes, step, length), at, db, 1.0)


def rise(at=0.0, db=0.0, length=0.5, f0=180.0, f1=720.0):
    return ("rise", (length, f0, f1), at, db, 1.0)


def hit(n):
    return "hit/hit%02d.mp3.flac" % n


def sw(n):
    return "sw/sword.%d.ogg" % n


def sh(n):
    return "sh/swish-%d.wav" % n


EFFECTS = {
    "sword_slash": [[S(sw(2))], [S(sw(4))], [S(sw(7))]],
    "punch": [[S(hit(10)), S("rpg/swing.wav", db=-8)], [S(hit(28)), S("rpg/swing2.wav", db=-8)],
              [S(hit(37)), S("rpg/swing3.wav", db=-8)]],
    "dagger_stab": [[S("r80/blade_01.ogg"), S(hit(15), 0.03, -9)], [S("r80/blade_03.ogg"), S(hit(16), 0.03, -9)],
                    [S(sw(5), pitch=1.35), S(hit(14), 0.04, -9)]],
    "slingshot": [[S(sh(3), pitch=1.3), S(hit(11), 0.02)], [S(sh(7), pitch=1.4), S(hit(18), 0.02)],
                  [S(sh(9), pitch=1.3), S(hit(12), 0.02)]],
    "mage_bolt": [[S("rpg/magic1.wav")], [S("r80/spell_01.ogg")], [S("r80/spell_02.ogg")]],
    "claw": [[S(hit(13)), S(sh(4), db=-4, pitch=0.8)], [S(hit(14), pitch=0.85), S(sh(6), db=-4, pitch=0.8)],
             [S("r80/blade_02.ogg", pitch=0.7, db=-3), S(hit(16), pitch=0.8)]],
    "hit_soft": [[S(hit(6))], [S(hit(15))], [S(hit(17))]],
    "heavy_hit": [[S(hit(20)), boom(db=-5, length=0.4)], [S(hit(34)), S(hit(23), db=-6), boom(db=-6, length=0.35)]],
    "enemy_death": [[S("cr2/die_01.ogg")], [S("cr2/die_03.ogg")],
                    [S("r80/creature_hurt_01.ogg"), S(hit(7), 0.08, -3)], [S("cr/monster_06.ogg", pitch=1.15)]],
    "boss_enrage": [[S("r80/creature_roar_03.ogg", pitch=0.65), S("cr2/roar_05.ogg", 0.1, -1, 0.75),
                     boom(db=-7, length=1.3, f0=70, f1=40)],
                    [S("cr2/roar_04.ogg", pitch=0.6), S("r80/creature_roar_02.ogg", 0.12, -2, 0.7),
                     boom(db=-7, length=1.2, f0=75, f1=38)]],
    "boss_death": [[S("cr/roar_02.ogg", pitch=0.55), S("r80/creature_roar_02.ogg", 0.2, -3, 0.55),
                    S("gen/slam_02.ogg", 0.9, 0, 0.6), boom(0.9, -1, 1.6, 80, 26),
                    S("r80/stones_02.ogg", 1.0, -5, 0.7), S("r80/stones_03.ogg", 1.35, -8, 0.6),
                    S("gen/gong_02.ogg", 0.9, -7, 0.45)]],
    "player_hurt": [[S("yell/3grunt1.wav"), S(hit(26), db=-6)], [S("yell/3grunt4.wav"), S(hit(27), db=-6)],
                    [S("yell/1yell9.wav"), S(hit(29), db=-6)]],
    "player_down": [[S("yell/2yell4.wav", pitch=0.85), S(hit(33), 0.45, -2, 0.8), boom(0.45, -6, 0.8)]],
    "exp_chime": [[S("r80/item_gem_01.ogg")], [S("r80/item_gem_01.ogg", pitch=1.122)],
                  [S("r80/item_gem_01.ogg", pitch=1.26)]],
    "loot_chime": [[S("r80/item_coins_02.ogg")], [S("r80/item_coins_01.ogg"), S("rpg/coin3.wav", 0.09, -3)]],
    "loot_rare": [[chime([587.33, 739.99, 880.0, 1174.66, 1479.98], db=-2, step=0.09, length=0.9),
                   S("gen/bell_01.ogg", 0.36, -9), S("r80/item_coins_04.ogg", 0.05, -8)]],
    "level_up": [[rise(db=-10, length=0.35), chime([392.0, 493.88, 587.33, 783.99], 0.3, 0, 0.09, 1.1),
                  S("gen/gong_01.ogg", 0.3, -10, 0.8), boom(0.3, -8, 0.7, 98, 55)]],
    "ui_click": [[S("rpg/interface1.wav")]],
    "ui_focus": [[S("rpg/interface6.wav", pitch=1.3)]],
    "ui_confirm": [[S("rpg/interface4.wav")]],
    "war_cry": [[S("yell/yell11.wav", pitch=0.8), S("yell/3yell2.wav", 0.05, -4, 0.7), boom(0.0, -8, 0.8)]],
    "whirl": [[S(sh(3), 0.0, -3, 0.55), S(sh(7), 0.16, -1, 0.6), S(sh(9), 0.32, 0, 0.65),
               S(sw(9), 0.1, -7, 0.8), S(sw(1), 0.34, -8, 0.8)]],
    # Impact lands at the skill's impact tick (18 and 24 of 60 per second).
    "ground_slam": [[S(sh(8), 0.08, -8, 0.45), S("cr2/stomp_01.ogg", 0.3, 0, 0.8), S("gen/slam_02.ogg", 0.3, -2),
                     boom(0.3, -1, 0.8, 90, 30), S("r80/stones_03.ogg", 0.34, -6, 0.8)]],
    "seismic_ring": [[rise(0.0, -12, 0.4, 60, 160), S("gen/slam_03.ogg", 0.4, 0, 0.65),
                      S("cr2/stomp_01.ogg", 0.4, -1, 0.7), boom(0.4, 0, 1.2, 80, 26),
                      S("gen/gong_02.ogg", 0.4, -9, 0.45), S("r80/stones_02.ogg", 0.47, -6, 0.75)]],
    "rising_dragon": [[S(sh(3), 0.0, -4, 0.7), S(sh(5), 0.09, -3, 0.9), S(hit(21), 0.17, 0), S(sh(9), 0.22, -3, 1.25),
                       S(hit(24), 0.33, 0, 1.1), boom(0.33, -8, 0.4)]],
    "hundred_fists": [[S("yell/3grunt5.wav", db=-3)] + [S(sh(2 + i % 7), 0.1 * i + 0.04, -3 - (i % 3), 1.2 + 0.06 * (i % 4))
                                                         for i in range(12)]],
    "rend": [[S(sw(3), 0.13, -2, 0.75), S(sw(8), 0.23, -3, 0.7), S(sw(3), 0.33, 0, 0.6),
              S("rpg/cloth-heavy.wav", 0.33, -8, 1.3), S(hit(19), 0.33, -5)]],
    "buff": [[S("yell/2yell7.wav", pitch=0.85), rise(0.0, -9, 0.6, 140, 560),
              chime([293.66, 440.0], 0.45, -8, 0.04, 0.6), boom(0.0, -10, 0.5)]],
}


def decode(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-ac", "1", "-ar", str(RATE),
                          "-f", "f32le", "-"], check=True, capture_output=True).stdout
    x = np.frombuffer(raw, np.float32).astype(np.float64)
    loud = np.nonzero(np.abs(x) > 0.05 * np.abs(x).max())[0]
    x = x[max(0, loud[0] - RATE // 300):]
    return x / np.abs(x).max()


def synth(kind, spec):
    if kind == "boom":
        length, f0, f1 = spec
        t = np.arange(int(length * RATE)) / RATE
        phase = 2 * np.pi * np.cumsum(f1 + (f0 - f1) * np.exp(-t * 8)) / RATE
        return np.tanh(1.6 * np.sin(phase)) * np.exp(-t * 4 / length) * np.minimum(1, t / 0.004)
    if kind == "rise":
        length, f0, f1 = spec
        t = np.arange(int(length * RATE)) / RATE
        phase = 2 * np.pi * np.cumsum(f0 * (f1 / f0) ** (t / length)) / RATE
        return (np.sin(phase) + 0.4 * np.sin(2 * phase) + 0.2 * np.sin(3 * phase)) / 1.6 * np.sin(np.pi * t / length) ** 2
    notes, step, length = spec
    out = np.zeros(int((step * (len(notes) - 1) + length) * RATE))
    t = np.arange(int(length * RATE)) / RATE
    env = np.exp(-t * 6 / length) * np.minimum(1, t / 0.003)
    for i, f in enumerate(notes):
        tone = sum(a * np.sin(2 * np.pi * f * k * t) for k, a in ((1, 1.0), (2, 0.35), (3.01, 0.15)))
        a = int(i * step * RATE)
        out[a:a + len(t)] += tone * env
    return out / np.abs(out).max()


def render(layers, src):
    parts = []
    for kind, what, at, db, pitch in layers:
        if kind == "file":
            pack, name = what.split("/", 1)
            x = decode(src / PACKS[pack] / name)
            if pitch != 1.0:
                x = np.interp(np.arange(0, len(x) - 1, pitch), np.arange(len(x)), x)
        else:
            x = synth(kind, what)
        parts.append((int(at * RATE), x * 10 ** (db / 20)))
    out = np.zeros(max(a + len(x) for a, x in parts))
    for a, x in parts:
        out[a:a + len(x)] += x
    out -= out.mean()
    loud = np.nonzero(np.abs(out) > 0.006 * np.abs(out).max())[0]
    out = out[:loud[-1] + 1]
    fade_in, fade_out = min(len(out), 88), min(len(out), RATE // 40)
    out[:fade_in] *= np.linspace(0, 1, fade_in)
    out[-fade_out:] *= np.linspace(1, 0, fade_out)
    ceiling = 10 ** (PEAK_DB / 20)
    window = RATE // 10
    for _ in range(4):
        power = np.convolve(out ** 2, np.ones(window) / window)
        gain = 10 ** (LOUD_DB / 20) / np.sqrt(power.max())
        # soft clip above 70 % of the ceiling keeps transients from capping the loudness
        y = out * gain
        knee = 0.7 * ceiling
        over = np.abs(y) > knee
        y[over] = np.sign(y[over]) * (knee + (ceiling - knee) * np.tanh((np.abs(y[over]) - knee) / (ceiling - knee)))
        out = y
    return out


def main(src_dir, out_dir):
    src, out = pathlib.Path(src_dir), pathlib.Path(out_dir)
    out.mkdir(parents=True, exist_ok=True)
    for name, variants in EFFECTS.items():
        for index, layers in enumerate(variants, 1):
            x = render(layers, src)
            path = out / ("%s_%d.wav" % (name, index))
            with wave.open(str(path), "wb") as f:
                f.setnchannels(1)
                f.setsampwidth(2)
                f.setframerate(RATE)
                f.writeframes(np.round(x * 32767).astype("<i2").tobytes())
            window = RATE // 10
            loud = 10 * np.log10(np.convolve(x ** 2, np.ones(window) / window).max())
            print(f"{path.name:22s} {len(x) / RATE:5.2f}s loud100ms={loud:6.1f}dB peak={20 * np.log10(np.abs(x).max()):5.1f}dB {path.stat().st_size}B")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
