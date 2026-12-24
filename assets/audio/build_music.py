#!/usr/bin/env python3
"""Rebuilds assets/audio/music/*.ogg from the CC0 downloads listed in ASSET.md.

Usage: python3 -I build_music.py <download-dir> <out-dir>
<download-dir> holds the original files under their download names (searched recursively).
Needs ffmpeg and numpy. Each track is trimmed, seamless-looped where noted, gain-matched to
TARGET_LUFS and limited below -1 dBTP, then encoded as stereo OGG Vorbis (112 kbps).
"""
import pathlib
import re
import subprocess
import sys

import numpy as np

RATE = 44100
TARGET_LUFS = -17.0
# name: (source file, loop mode, crossfade seconds). "asis": the author made it loop.
# "xfade": the tail is equal-power crossfaded into the head. "once": stinger, faded out.
TRACKS = {
    "menu": ("ChoirChordsBassMaster.wav", "xfade", 0.5),
    "area_01": ("determined_pursuit_loop.wav", "asis", 0.0),
    "area_02": ("battleThemeA.mp3", "xfade", 1.6),
    "area_03": ("war theme ver 2_0.ogg", "xfade", 1.2),
    "boss": ("Juhani Junkala - Epic Boss Battle [Seamlessly Looping].wav", "asis", 0.0),
    "victory": ("Heavy_ConceptB.wav", "once", 0.0),
    "defeat": ("Game_Over_II_~_v1.wav", "once", 0.0),
}


def decode(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-ac", "2", "-ar", str(RATE),
                          "-f", "f32le", "-"], check=True, capture_output=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, 2).astype(np.float64)


def measure(path):
    log = subprocess.run(["ffmpeg", "-nostats", "-i", str(path), "-af", "ebur128=peak=true",
                          "-f", "null", "-"], capture_output=True, text=True).stderr
    tail = log[log.rfind("Summary:"):]
    value = lambda key: float(re.search(key + r":\s+(-?[\d.]+)", tail).group(1))
    return value("I"), value("Peak")


def trim_quiet_edges(x):
    """Cuts an intro/outro quieter than 8 dB under the median, so a loop does not dip."""
    block = RATE // 10
    rms = np.array([np.sqrt((x[i:i + block] ** 2).mean()) for i in range(0, len(x) - block, block)])
    loud = np.nonzero(rms > np.median(rms) * 10 ** (-8 / 20))[0]
    return x[loud[0] * block:(loud[-1] + 1) * block]


def limit(x, ceiling):
    """Look-ahead gain limiter; circular, so a loop stays seamless."""
    need = np.minimum(1.0, ceiling / np.maximum(np.abs(x).max(axis=1), 1e-9))
    block = RATE // 200  # 5 ms
    n = len(x) // block + 1
    low = np.ones(n)
    np.minimum.at(low, np.arange(len(x)) // block, need)
    held = np.minimum.reduce([np.roll(low, k) for k in range(-2, 3)])
    gain = np.interp(np.arange(len(x)), np.arange(n) * block + block / 2, held, period=n * block)
    return x * np.minimum(gain, need)[:, None]


def encode(x, path):
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ac", "2", "-ar", str(RATE),
                    "-i", "-", "-c:a", "libvorbis", "-b:a", "112k", "-map_metadata", "-1",
                    "-fflags", "+bitexact", "-flags:a", "+bitexact", str(path)],
                   input=x.astype(np.float32).tobytes(), check=True)


def main(src_dir, out_dir):
    src, out = pathlib.Path(src_dir), pathlib.Path(out_dir)
    out.mkdir(parents=True, exist_ok=True)
    for name, (source, mode, fade) in TRACKS.items():
        path = next(p for p in src.rglob("*") if p.name in (source, source.replace(" ", "_")))
        x = decode(path)
        if mode == "once":
            loud = np.nonzero(np.abs(x).max(axis=1) > 0.004)[0]
            x = x[loud[0]:loud[-1] + 1]
        elif mode == "xfade":
            x = trim_quiet_edges(x)
        if mode == "xfade":
            n = int(fade * RATE)
            t = np.linspace(0.0, np.pi / 2, n)[:, None]
            head = x[:n] * np.sin(t) + x[-n:] * np.cos(t)
            x = np.concatenate([head, x[n:-n]])
        elif mode == "once":
            n = int(0.25 * RATE)
            x[-n:] *= np.linspace(1.0, 0.0, n)[:, None]
        target = out / (name + ".ogg")
        encode(x, target)
        gain = TARGET_LUFS - measure(target)[0]
        ceiling = 10 ** (-2.0 / 20)
        for _ in range(3):
            y = limit(x * 10 ** (gain / 20), ceiling)
            encode(y, target)
            lufs, peak = measure(target)
            if abs(TARGET_LUFS - lufs) < 0.3 and peak <= -1.0:
                break
            gain += TARGET_LUFS - lufs
            if peak > -1.0:
                ceiling *= 10 ** ((-1.2 - peak) / 20)
        y = decode(target)
        step = np.abs(np.diff(y, axis=0)).max(axis=1)
        print(f"{name:8s} {len(y) / RATE:7.2f}s {target.stat().st_size:8d}B I={lufs:6.1f} TP={peak:5.1f} "
              f"seam_step={np.abs(y[0] - y[-1]).max():.3f} p999_step={np.quantile(step, 0.999):.3f} "
              f"edge_rms={20 * np.log10(np.sqrt((y[:4410] ** 2).mean()) + 1e-9):.0f}/"
              f"{20 * np.log10(np.sqrt((y[-4410:] ** 2).mean()) + 1e-9):.0f}dB")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
