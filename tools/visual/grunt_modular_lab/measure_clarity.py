"""Read-only analysis of native seed11 T1217 PNGs and 30 Hz rig captures.

Requires Pillow and NumPy. The windows below are specific to this camera and
include the background visible through the silhouette. No screenshot writes.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

root = Path(sys.argv[1])
centers = [(607,421), (1047,465), (829,566), (1230,629), (762,670), (1148,709), (958,760)]
weights = np.array([.2126, .7152, .0722])


def luma(image):
    assert image.size == (1920, 1080)
    return (np.asarray(image)[:, :, :3] * weights).sum(axis=2)


def still(name):
    with Image.open(root / ("capture-" + name) / "dense-gameplay.png") as image:
        frame = luma(image)
    samples = []
    for x, y in centers:
        crop = frame[y-16:y+16, x-14:x+14]
        gradient = np.hypot(*np.gradient(crop))
        samples.append([float(crop.mean()), float(np.percentile(gradient, 90))])
    return {"mean_and_gradient_p90": samples, "medians": np.median(samples, axis=0).tolist()}


def walk(name):
    # Track horizontal translation of both bottom-row actors. Leave gait
    # and subpixel resampling intact. This proxy cannot isolate shimmer.
    series = [[], []]
    for tick in range(15, 60):
        with Image.open(root / ("rig-" + name) / f"{tick:05d}.png") as image:
            assert image.size == (1920, 1080)
            for index, (origin, sign) in enumerate(((630, 1), (1290, -1))):
                x = origin + sign * (tick - 15)
                patch = image.crop((x-32, 894, x+32, 951))
                y = (np.asarray(patch)[:, :, :3] * weights).sum(axis=2)
                series[index].append(y)
    data = np.array(series)
    delta = np.diff(data, axis=1)
    return {"rms_delta": float(np.sqrt(np.mean(delta**2))),
            "rms_over_std": float(np.sqrt(np.mean(delta**2)) / data.std())}


if not __debug__:
    sys.exit("Use Python with assertions enabled")
result = {"centers": centers, "native": {v: still(v) for v in "ade"}}
# Full RGB comparisons around the three non-Grunts and player at T1217.
boxes = {"swarmer_left": (810,685,860,738), "swarmer_right": (1175,770,1228,825),
         "brute": (645,747,733,839), "player": (922,647,997,725)}
with Image.open(root / "capture-d/dense-gameplay.png") as d, Image.open(root / "capture-e/dense-gameplay.png") as e:
    result["changed_pixels"] = {
        actor: int(np.any(np.asarray(d.crop(box)) != np.asarray(e.crop(box)), axis=2).sum())
        for actor, box in boxes.items()
    }
if (root / "rig-e").exists():
    rig = [root / ("rig-" + v) for v in "ade"]
    assert len({(r / "trace.json").read_bytes() for r in rig}) == 1
    assert (rig[1] / "mounted-trace.json").read_bytes() == (rig[2] / "mounted-trace.json").read_bytes()
    mounted = json.loads((rig[2] / "mounted-trace.json").read_text())
    assert len(mounted) == 810
    assert all(row["parts"] == 17 and row["stock_hidden"] and row["anchor_error"] < .001
               for _, _, row in mounted)
    assert min(row["alpha"] for _, _, row in mounted) == 0
    assert max(row["flash"] for _, _, row in mounted) > .5
    result["walk"] = {v: walk(v) for v in "ade"}
print(json.dumps(result, indent=2))
