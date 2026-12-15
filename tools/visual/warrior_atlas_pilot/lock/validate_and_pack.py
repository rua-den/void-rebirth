"""Validate replacement RGBA cells against the master registration; then pack them."""
import argparse,json
from pathlib import Path
from PIL import Image, ImageChops
ap=argparse.ArgumentParser(description=__doc__)
default=Path(__file__).resolve().parent
ap.add_argument("candidate", type=Path, help="folder with name.png for each locked slot")
ap.add_argument("--contract", type=Path, default=default/"gear_lock.json")
ap.add_argument("--out", type=Path, help="write assembled RGBA PNG only if all checks pass")
a=ap.parse_args()
lock=json.loads(a.contract.read_text())
sheet=Image.new("RGBA", tuple(lock["atlas_size"]))
errors=[]
limits=lock["criteria"]
threshold=limits["alpha_silhouette_threshold"]
for name, spec in lock["items"].items():
    try:
        ref=Image.open(a.contract.parent/'templates'/f'{name}.png').convert('RGBA')
        im=Image.open(a.candidate/f'{name}.png')
        x,y,w,h=spec['rect']; size=(w,h)
        if im.mode!='RGBA' or im.size!=size: raise ValueError(f'expected RGBA {size}, got {im.mode} {im.size}')
        ma=im.getchannel('A').point(lambda r:255 if r>=threshold else 0)
        mr=ref.getchannel('A').point(lambda r:255 if r>=threshold else 0)
        bb,rr=ma.getbbox(),mr.getbbox()
        if not bb: raise ValueError('empty sprite')
        if not (bb[0]>=2 and bb[1]>=2 and bb[2]<=w-2 and bb[3]<=h-2): raise ValueError(f'not enough transparent margin: {bb}')
        if any(abs(a-b)>limits["max_bbox_delta_px"] for a,b in zip(bb,rr)): raise ValueError(f'outline moved/rescaled: {bb} vs {rr}')
        intersection=ImageChops.multiply(ma,mr).histogram()[255]
        union=ImageChops.lighter(ma,mr).histogram()[255]
        overlap=intersection/union
        if overlap<limits["min_alpha_iou"]: raise ValueError(f'outline/viewpoint drift: {overlap:.3f}')
        gx,gy=[int(q) for q in spec['grip']]
        if not ma.crop((gx-2,gy-2,gx+3,gy+3)).getbbox(): raise ValueError('declared grip no longer touches art')
        if name=="bow" and ma.crop(tuple(lock["bow_blank_string_corridor"])).getbbox(): raise ValueError("remove baked bowstring: reserved transparent corridor")
        sheet.paste(im,(x,y))
        print(f'PASS {name}: {im.size}, overlap {overlap:.3f}, grip present')
    except (ValueError,OSError) as e: errors.append(f'FAIL {name}: {e}')
if errors:
    raise SystemExit('\n'.join(errors))
if a.out: sheet.save(a.out)
print('Geometry pass only. Check the painted grip/orientation and both facing directions in Godot.')
