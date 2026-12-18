"""Normalize three malformed manifest attributes emitted by 4.8 prebuilt APK exporter."""
import struct as s
from pathlib import Path
from zipfile import ZipFile
import copy
import sys

def read16(data,p): return s.unpack_from('<H',data,p)[0]
def read32(data,p): return s.unpack_from('<I',data,p)[0]
def write32(data,p,val): s.pack_into('<I',data,p,val)
def pieces(doc):
 p=read16(doc,2)
 while p<len(doc):
  t,h,n=s.unpack_from('<HHI',doc,p)
  assert h>=8 and n>=h and p+n<=len(doc)
  yield t,h,bytearray(doc[p:p+n])
  p+=n
 assert p==len(doc)

def normalize(doc):
 chunks=list(pieces(doc))
 pool_idx=next(i for i,(t,_,_) in enumerate(chunks) if t==1)
 t,h,pool=chunks[pool_idx]
 count,styles,flags,start,style_start=s.unpack_from('<IIIII',pool,8)
 assert styles==0 and style_start==0 and flags&256==0, (styles,flags)
 old=[]
 for i in range(count):
  pos=start+read32(pool,h+4*i)
  length=read16(pool,pos)
  assert length<32768
  old.append(bytes(pool[pos+2:pos+2+2*length]).decode("utf-16-le"))
 def find_attr(tag,name):
  return next((q for q in attrs(tag) if old[read32(tag,q+4)]==name),None)
 def attrs(tag):
  off=16+read16(tag,24); size=read16(tag,26)
  assert size==20
  return range(off,off+size*read16(tag,28),size)
 codes={}
 providers=0; booleans=0; versions=0
 for t,_,tag in chunks:
  if t!=0x102: continue
  suffix=old[read32(tag,20)]
  q=find_attr(tag,"name")
  elem=old[read32(tag,q+16)] if q is not None and tag[q+15]==3 else ""
  if suffix=="provider" and elem=="androidx.startup.InitializationProvider":
   k=find_attr(tag,"authorities")
   idx=read32(tag,k+16)
   assert old[idx]=="com.ruaden.voidrebirth.playtest.fileprovider"
   codes[idx]="com.ruaden.voidrebirth.playtest.androidx-startup"
   providers+=1
  if suffix=="uses-feature" and elem.startswith("android.hardware.vulkan."):
   k=find_attr(tag,"required")
   v=old[read32(tag,k+16)]
   assert v in ("true","false") and tag[k+15]==3
   write32(tag,k+8,0xffffffff);tag[k+15]=0x12;write32(tag,k+16,0xffffffff if v=="true" else 0)
   booleans+=1
   k=find_attr(tag,"version")
   assert k is not None and tag[k+15]==3
   v=old[read32(tag,k+16)]
   write32(tag,k+8,0xffffffff);tag[k+15]=0x11 if v.startswith("0x") else 0x10;write32(tag,k+16,int(v,0))
   versions+=1
 assert providers==1 and booleans==versions and booleans in (0,2), (providers,booleans,versions)
 pool_new=bytearray(pool[:h])
 base=h+count*4
 write32(pool_new,20,base)
 table=bytearray(); body=bytearray()
 for i,value in enumerate(old):
  value=codes.get(i,value).encode('utf-16-le')
  table+=s.pack('<I',len(body))
  body+=s.pack('<H',len(value)//2)+value+b'\0\0'
 pool_new+=table+body
 pool_new+=bytes((-len(pool_new))%4)
 write32(pool_new,4,len(pool_new))
 chunks[pool_idx]=(1,h,pool_new)
 doc_new=bytearray(doc[:read16(doc,2)])+b''.join(c for _,_,c in chunks)
 write32(doc_new,4,len(doc_new))
 return doc_new

src,template,out=map(Path,sys.argv[1:])
with ZipFile(src) as a,ZipFile(template) as t,ZipFile(out,'w') as dst:
 manifest=normalize(a.read('AndroidManifest.xml'))
 for info in a.infolist():
  nm=info.filename
  if nm.startswith('META-INF/') and nm.upper().endswith(('.MF','.SF','.RSA','.DSA','.EC')):
   continue
  dst.writestr(copy.copy(info),manifest if nm=='AndroidManifest.xml' else a.read(info))
 icon='res/mipmap-anydpi-v26/themed_icon.xml'
 if icon not in a.namelist():
  dst.writestr(copy.copy(t.getinfo(icon)),t.read(icon))
