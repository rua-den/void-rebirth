"""Independent check of the rendered V14 WAV files (stdlib only).

Usage: python assets/audio/analyze_wavs.py <dir-with-wavs>
Exit 0 if every file passes: peak <= -3 dBFS, no clipped samples, |DC| < 0.005,
non-loop files start/end at ~0 (|sample| < 0.01), loops wrap with a step no larger than the
largest in-body step.
"""
import math
import struct
import sys
import wave
from pathlib import Path

LOOPS = {"ambient_combat", "ambient_menu"}


def analyze(path: Path) -> tuple[dict, list[str]]:
    with wave.open(str(path), "rb") as w:
        assert w.getsampwidth() == 2 and w.getnchannels() == 1
        rate = w.getframerate()
        raw = w.readframes(w.getnframes())
    s = [v / 32768.0 for v in struct.unpack("<%dh" % (len(raw) // 2), raw)]
    n = len(s)
    peak = max(abs(v) for v in s)
    dc = sum(s) / n
    clipped = sum(1 for v in s if abs(v) >= 0.999)
    max_step = max(abs(s[i] - s[i - 1]) for i in range(1, n))
    rms = math.sqrt(sum(v * v for v in s) / n)
    info = {
        "name": path.stem, "rate": rate, "dur_s": round(n / rate, 3),
        "peak_dbfs": round(20 * math.log10(peak), 2), "rms_dbfs": round(20 * math.log10(rms), 2),
        "dc": round(dc, 6), "clipped": clipped, "first": round(abs(s[0]), 5), "last": round(abs(s[-1]), 5),
        "max_step": round(max_step, 4),
    }
    problems = []
    if info["peak_dbfs"] > -3.0:
        problems.append("peak above -3 dBFS")
    if clipped:
        problems.append("clipped samples")
    if abs(dc) >= 0.005:
        problems.append("DC offset")
    if path.stem in LOOPS:
        wrap = abs(s[0] - s[-1])
        info["wrap_step"] = round(wrap, 4)
        if wrap > max_step:
            problems.append("loop seam step exceeds body max step")
    elif abs(s[0]) >= 0.01 or abs(s[-1]) >= 0.01:
        problems.append("edge click risk")
    return info, problems


def main() -> int:
    failed = 0
    for path in sorted(Path(sys.argv[1]).glob("*.wav")):
        info, problems = analyze(path)
        print(info, "PASS" if not problems else "FAIL: " + ", ".join(problems))
        failed += bool(problems)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
