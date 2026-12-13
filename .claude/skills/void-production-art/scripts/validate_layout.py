#!/usr/bin/env python3
"""Check prototype/production atlas geometry and alpha; pip install Pillow."""
import argparse, json
from pathlib import Path
from PIL import Image

p = argparse.ArgumentParser()
p.add_argument('layout', type=Path)
p.add_argument('atlas', type=Path)
a = p.parse_args()
data = json.loads(a.layout.read_text(encoding='utf-8'))
parts = data.get('parts', data)
im = Image.open(a.atlas).convert('RGBA')
logical = data.get('atlas_size', list(im.size))
scale = im.width / logical[0]
assert abs(im.height / logical[1] - scale) < 0.01, 'Atlas aspect ratio differs'
assert parts, 'No parts'
for name, part in parts.items():
    x, y, w, h = part['rect']; px, py = part['pivot']
    assert x >= 0 and y >= 0 and w > 0 and h > 0 and x+w <= logical[0] and y+h <= logical[1], name
    assert 0 <= px <= w and 0 <= py <= h, f'{name}: pivot outside'
    crop = im.crop((round(x*scale), round(y*scale), round((x+w)*scale), round((y+h)*scale)))
    lo, hi = crop.getchannel('A').getextrema()
    assert lo == 0 and hi > 0, f'{name}: missing transparent/visible pixels'
    assert len(part['joint']) == 2, f'{name}: joint'
print(f'STRUCTURAL PASS: {len(parts)} parts; atlas {im.width}x{im.height}; no engine/visual verdict')
