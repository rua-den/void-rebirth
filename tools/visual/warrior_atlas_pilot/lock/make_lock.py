"""Export isolated transparent reference sprites and numeric registration."""
from pathlib import Path
from PIL import Image, ImageDraw
import hashlib,json
here=Path(__file__).resolve().parent
d=here.parent
master=d/'gear_edge_candidate.png'
a=Image.open(master).convert('RGBA')
m=json.loads((d/'new_gear.json').read_text())
ends=m['bow']['string_tip_offsets']
s={
 'schema':1,'status':'approval candidate; lab only','atlas_size':list(a.size),
 'reference_sha256':hashlib.sha256(master.read_bytes()).hexdigest(),
 'locked_body':{'near':'#17171C','far':'#29292F','rim':'#6B6078','rim_mask_radius_texels':3},
 'items':m,
 'criteria':{'min_alpha_iou':.78,'max_bbox_delta_px':5,'alpha_silhouette_threshold':64},
 'bow_string_tip_offsets':ends,
 'bow_blank_string_corridor':[85,48,111,254],
}
(here/'templates').mkdir(exist_ok=True)
guide=Image.new('RGBA',(1360,535),'#201d31'); build=ImageDraw.Draw(guide)
build.text((25,20),'VOID REBIRTH / ATLAS LOCK CANDIDATE',fill='#e9dff3',font_size=31)
build.text((25,62),'Use the transparent item PNG for generation. This annotated sheet is a guide only.',fill='#bcb1cd',font_size=20)
for i,(key,rec) in enumerate(m.items()):
    x,y,w,h=rec['rect']
    tile=a.crop((x,y,x+w,y+h))
    tile.save(here/'templates'/f'{key}.png')
    col=i*337+12; px=col+(324-w)//2; py=142+(306-h)//2
    build.rounded_rectangle((col,112,col+322,485),8,fill='#2c2741')
    guide.alpha_composite(tile,(px,py))
    gx,gy=rec['grip']; cx,cy=px+gx,py+gy
    build.line((cx-9,cy,cx+9,cy),fill='#ffcf79',width=2)
    build.line((cx,cy-9,cx,cy+9),fill='#ffcf79',width=2)
    build.text((col+15,124),key.upper(),fill='#ffffff',font_size=21)
    build.text((col+15,458),f'{w}×{h} px   |   grip {gx},{gy}',fill='#dfd1e9',font_size=19)
build.text((24,504),'Gold cross = attachment point. Do not draw the cross or bowstring in the runtime sprite.',fill='#cabde0',font_size=18)
guide.convert('RGB').save(here/'Atlas-Lock-Guide.png')
(here/'gear_lock.json').write_text(json.dumps(s,indent=2)+'\n')
