"""Rebake supplied grayscale/violet part raster into separate fill and silhouette coverage."""
import json
from pathlib import Path
from PIL import Image, ImageFilter
root = Path(__file__).resolve().parent
meta = json.loads((root / "stickman_parts.json").read_text())
source = Image.open(root / "stickman_parts.png").convert("RGBA")
assert source.size == tuple(meta["size"])
packed = Image.new("RGBA", (512, 1024), (255, 255, 255, 0))
for item in meta["parts"]:
    x, y, w, h = item["rect"]
    far = item["id"].endswith("_l")
    fill_channel = 41 if far else 23
    part = source.crop((x, y, x+w, y+h))
    values = []
    for red, green, blue, alpha in part.getdata():
        # Invert the lighter baked underpainting toward the locked graphite fill.
        # Suppress the archive's low-alpha ringing on otherwise transparent pixels.
        fill = min(1, max(0, (107-red)/(107-fill_channel)))
        coverage = min(1, max(0, (alpha-140)/100))
        values.append(round(255*fill*coverage))
    a = Image.new("L", (w, h))
    a.putdata(values)
    for yy, mask in ((y, a), (y+512, a.filter(ImageFilter.MaxFilter(7)))):
        rgba = Image.new("RGBA", (w, h), "white")
        rgba.putalpha(mask)
        packed.paste(rgba, (x, yy))
packed.save(root / "warrior_fill_and_rim.png", optimize=True)
