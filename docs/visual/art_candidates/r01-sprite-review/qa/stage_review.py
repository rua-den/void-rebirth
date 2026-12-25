"""Copy only replay assets into a NEW unused Godot folder, leaving runtime code untouched."""
import pathlib,shutil,subprocess
p=pathlib.Path(__file__).resolve().parents[1]
repo=pathlib.Path(subprocess.check_output(['git','-C',str(p),'rev-parse','--show-toplevel'],text=True).strip())
dest=repo/'_r01_sprite_review_local'
if dest.exists():raise SystemExit(f'Refusing to overwrite {dest}. Use the existing staged folder or move it aside yourself.')
assets=[pathlib.Path(f) for f in ('review_gallery.gd','review_gallery.tscn','r01_attached_props.gd','kane/atlas.png','kane/core.png','kane/kane_review_body.gd','kane/candidate_body.tscn')]
for id in ('swarmer','grunt','brute','spitter','shieldbearer','hollow_warden','mire_matron','quarry_colossus'):
 assets.extend(pathlib.Path(id)/f for f in ('atlas.png','candidate.tscn','candidate_frames.tres'))
 if (p/id/'gear.json').exists():assets.append(pathlib.Path(id)/'gear.json')
assets.extend(rel.relative_to(p) for rel in (p/'equipment').glob('*.png'))
assert all((p/rel).is_file() for rel in assets)
dest.mkdir()
for rel in assets:
 (dest/rel).parent.mkdir(exist_ok=True,parents=True)
 shutil.copyfile(p/rel,dest/rel)
print(f'Staged {len(assets)} files in {dest.name}. Do not add this local review folder to Git.')
print('godot --headless --path . --import')
print('godot --path . res://_r01_sprite_review_local/review_gallery.tscn')
