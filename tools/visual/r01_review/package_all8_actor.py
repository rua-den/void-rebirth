"""DRAFT: verify native pixel receipts; lossless actual 30Hz capture packaging; no interpolation.
Decode PNG batches through image2pipe to avoid thousands of ffmpeg process launches.
"""
from pathlib import Path
import hashlib,json,subprocess,sys,re,collections,struct,zipfile
from fractions import Fraction
P=Path(sys.argv[1]);MAX=27*1024*1024
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
sha_bytes=lambda b:hashlib.sha256(b).hexdigest()
def ff(*a,stdin=None):
 return subprocess.run(['ffmpeg','-nostdin','-hide_banner','-loglevel','error',*map(str,a)],input=stdin,stdout=subprocess.PIPE,check=True).stdout
def decode_batch(items,w,h):
 # image2pipe PNG parser decodes each actual lossless source, with no scale
 # or fps resampling; batch bounded to small bytes and <=16 raw images.
 for i in range(0,len(items),16):
  chunk=items[i:i+16]
  raw=ff('-f','image2pipe','-framerate','30','-c:v','png','-i','pipe:0','-fps_mode','passthrough','-f','rawvideo','-pix_fmt','rgba','pipe:1',stdin=b''.join(p.read_bytes() for p in chunk))
  size=w*h*4
  assert len(raw)==size*len(chunk),(len(raw),len(chunk),w,h)
  for j,p in enumerate(chunk):yield p,raw[j*size:(j+1)*size]
def stream(p):
 x=json.loads(subprocess.check_output(['ffprobe','-v','error','-select_streams','v:0','-show_entries','stream=width,height,avg_frame_rate,nb_frames','-of','json',str(p)]))['streams']
 assert len(x)==1
 return x[0]
def png_size(p):
 with p.open('rb') as f:b=f.read(24)
 assert b[:8]==b'\x89PNG\r\n\x1a\n' and b[12:16]==b'IHDR'
 return struct.unpack('>II',b[16:24])
def rgb_hash(b):
 n=len(b)//4;out=bytearray(n*3)
 out[0::3]=b[0::4];out[1::3]=b[1::4];out[2::3]=b[2::4]
 return sha_bytes(out)
rows=[json.loads(l) for l in (P/'captures.jsonl').read_text().splitlines()]
assert rows and len({r['name'] for r in rows})==len(rows)
group=collections.defaultdict(list);by_path={};full_groups=collections.defaultdict(list);full_by_path={};crop_raw_for_rep={};rgb_by_name={}
for r in rows:
 f=P/r['name'];x,y,w,h=r['crop_rect'];W,H=r['framebuffer_dimensions']
 assert (W,H) in [(1920,1080),(1280,720)]
 assert 0<=x and 0<=y and x+w<=W and y+h<=H and png_size(f)==(w,h)
 assert sha(f)==r['saved_png_sha256']
 assert re.fullmatch(r'[0-9a-f]{64}',r['full_rgba_sha256'])
 if (x,y,w,h)==(0,0,W,H):assert r['crop_rgba_sha256']==r['full_rgba_sha256']
 group[w,h].append(f);by_path[f]=r
 if r['representative_full']:
  full=P/r['representative_full'];assert sha(full)==r['representative_full_png_sha256'] and png_size(full)==(W,H)
  full_groups[W,H].append(full);full_by_path[full]=r
for (w,h),files in group.items():
 for f,raw in decode_batch(files,w,h):
  r=by_path[f]
  assert sha_bytes(raw)==r['crop_rgba_sha256'],f
  if r['representative_full']:crop_raw_for_rep[r['representative_full']]=raw
  if '-play-' in f.name or f.name.startswith('route-clip-'):rgb_by_name[f.name]=rgb_hash(raw)
for (W,H),files in full_groups.items():
 for full,fb in decode_batch(files,W,H):
  r=full_by_path[full];x,y,w,h=r['crop_rect']
  assert sha_bytes(fb)==r['full_rgba_sha256'],full
  assert crop_raw_for_rep[full.name]==b''.join(fb[((y+i)*W+x)*4:((y+i)*W+x+w)*4] for i in range(h))
report=[]
for prefix in ['left-idle-play','right-idle-play','left-walk-play','right-walk-play','route-clip']:
 seq=sorted(P.glob(prefix+'-*.png'))
 if not seq:continue
 assert [p.name for p in seq]==[f'{prefix}-{i:03}.png' for i in range(len(seq))]
 orig=[rgb_by_name[p.name] for p in seq]
 vid=P/(prefix+'.mp4')
 subprocess.run(['ffmpeg','-nostdin','-hide_banner','-loglevel','error','-framerate','30','-start_number','0','-i',str(P/(prefix+'-%03d.png')),'-c:v','libx264rgb','-crf','0','-preset','fast','-pix_fmt','rgb24','-an',str(vid)],check=True)
 s=stream(vid);assert Fraction(s['avg_frame_rate'])==30 and int(s['nb_frames'])==len(seq)
 size=int(s['width'])*int(s['height'])*3
 decoded=ff('-i',vid,'-f','rawvideo','-pix_fmt','rgb24','-');assert len(decoded)==len(seq)*size
 assert [sha_bytes(decoded[i:i+size]) for i in range(0,len(decoded),size)]==orig,'lossless video differs from actual captured pixel frames'
 report.append({'video':vid.name,'sha256':sha(vid),'width':s['width'],'height':s['height'],'frames':len(seq),'rate':30,'seconds':len(seq)/30,'source_pngs':[p.name for p in seq],'decoded_rgb_sha256_by_frame':orig,'source_crop_video':prefix!='route-clip','pixel_exact_rgb':True})
 for p in seq:p.unlink()
(P/'packaging.json').write_text(json.dumps({'capture_count':len(rows),'pixel_receipts_verified':True,'synthetic_test_only':any(r.get('metadata',{}).get('kind')=='SYNTHETIC_PACKAGING_UNIT_TEST_ONLY' for r in rows),'videos':report},indent=2)+'\n')
# Bounds apply to archives as well as individual files; never silently drop.
files=sorted(p for p in P.iterdir() if p.is_file() and p.suffix!='.zip')
groups=[[]];size=0
for f in files:
 n=f.stat().st_size
 assert n<MAX,('single evidence file oversized',f)
 if size+n>MAX:groups.append([]);size=0
 groups[-1].append(f);size+=n
assert len(groups)<=2,'more than two bounded parts; report and adjust, never silently drop'
dest=P/'bundles';dest.mkdir()
for i,g in enumerate(groups):
 path=dest/f'part-{i}.zip'
 with zipfile.ZipFile(path,'w',zipfile.ZIP_DEFLATED,compresslevel=4) as z:
  for f in g:z.write(f,f.name)
 assert path.stat().st_size<32*1024*1024
print('R01_PACKAGING PASS',P,len(rows),len(groups))
