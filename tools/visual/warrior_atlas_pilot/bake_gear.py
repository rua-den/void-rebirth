"""Pack the four game gear regions from the supplied artwork, omitting dividers."""
from PIL import Image
from pathlib import Path
import sys, json
root=Path(__file__).resolve().parent
src=Image.open(sys.argv[1]).convert("RGBA")
assert src.size==(1254,1254), src.size
# Crops are strictly inside the sheet grid. Original bowstring is removed; the
# existing rig draws the animated line using the visual attachment endpoints.
data=[
("glove_r",(305,962,470,1175),(371,1020),(-90,0.16,0.17)),
("glove_l",(540,962,705,1175),(632,1020),(-90,0.16,0.17)),
("sword",(810,909,935,1214),(875,1146),(90,0.32,0.523)),
("bow",(1043,914,1154,1214),(1073,1068),(0,-0.40,0.47))]
packed=Image.new("RGBA",(1024,384))
rows={}
for i,(key,box,grip,transform) in enumerate(data):
 x,y,w,h=box; im=src.crop(box)
 im.putdata([((r,g,b,a) if a>8 and not (b>r+65 and b>g+65 and a<96) else (0,0,0,0))
             for r,g,b,a in im.get_flattened_data()])
 if key=="bow":
  im.paste((0,0,0,0),(1128-x,962-y,im.width,1168-y))
 px=i*256+8; py=8
 packed.paste(im,(px,py))
 rows[key]={"rect":[px,py,w-x,h-y],"grip":[grip[0]-x,grip[1]-y],
             "rotation":transform[0],"scale":transform[1:]}
rows["bow"]["string_tip_offsets"]=[[-25.2,-54.5],[-25.2,47.0]]
packed.save(root/"new_gear.png",optimize=True)
(root/"new_gear.json").write_text(json.dumps(rows,indent=2)+"\n")
