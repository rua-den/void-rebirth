"""Candidate recolor: brighter left bevel, exact alpha and unchanged other gear."""
import json
from pathlib import Path
from PIL import Image
d = Path(__file__).resolve().parent.parent
ref = Image.open(d/'new_gear.png').convert('RGBA')
out = ref.copy()
m = json.loads((d/'new_gear.json').read_text())['sword']
x,y,w,h=m['rect']; center=x+m['grip'][0]
changed=0
for py in range(y+13,y+179):
    xs = [px for px in range(center-33,center+34) if ref.getpixel((px,py))[3]>=210]
    if len(xs)<13: continue
    edge=min(xs)
    for dx, weight in enumerate((.25,.52,.78,.82,.80,.66,.51,.27,.14)):
        px=edge+dx+1
        r,g,b,a = ref.getpixel((px,py))
        if a < 210: continue
        c=tuple(round(old*(1-weight)+hi*weight) for old,hi in zip((r,g,b),(191,166,223)))
        out.putpixel((px,py),(*c,a));changed+=1
assert changed>500
assert out.getchannel('A').tobytes()==ref.getchannel('A').tobytes()
assert all(out.getpixel((px,py))==ref.getpixel((px,py)) for py in range(out.height) for px in range(out.width) if not (x<=px<x+w and y<=py<y+h))
out.save(d/'gear_edge_candidate.png',optimize=True)
print('EDGE_OK changed_texels=',changed,'alpha_identical=1 other_regions_identical=1')
