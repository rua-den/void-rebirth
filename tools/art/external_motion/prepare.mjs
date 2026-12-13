// VOID REBIRTH V0.6: explicit, narrow Adobe Animate motion adapter.
// No asset data is included. Node.js >=18; no npm packages.
import fs from "node:fs";
import path from "node:path";
import crypto from "node:crypto";
import { fileURLToPath } from "node:url";
const roles={"r_forearm":0,"r_upper":1,"head":2,"r_thigh":3,"r_shin":4,"r_foot":5,"hip":6,"upper_body":7,"l_thigh":8,"l_shin":9,"l_foot":10,"l_forearm":11,"l_upper":12};
const types={"r_forearm":"arm","r_upper":"arm","head":"head","r_thigh":"leg","r_shin":"leg","r_foot":"foot","hip":"body","upper_body":"body","l_thigh":"leg","l_shin":"leg","l_foot":"foot","l_forearm":"arm","l_upper":"arm"};
function requireOk(ok,msg){if(!ok)throw Error(msg)}

function normalize(v){if(Array.isArray(v))return v.map(normalize);if(v&&typeof v==="object"){const aliases={ANIMATION:"AN",SYMBOL_DICTIONARY:"SD",Symbols:"S",SYMBOL_name:"SN",TIMELINE:"TL",LAYERS:"L",Layer_name:"LN",Frames:"FR",index:"I",duration:"DU",elements:"E",SYMBOL_Instance:"SI",ATLAS_SPRITE_instance:"ASI",firstFrame:"FF",Matrix3D:"M3D",metadata:"MD",framerate:"FRT"};return Object.fromEntries(Object.entries(v).map(([k,x])=>[aliases[k]||k,normalize(x)]))}return v}

function clipsOf(input){const j=normalize(input);requireOk(j.AN&&Array.isArray(j.AN.TL?.L),"Missing Adobe Animate AN/TL/L");const sd=j.SD?.S||[];const master=sd.filter(s=>s.SN&&Array.isArray(s.TL?.L)&&s.TL.L.length>=5&&s.TL.L.some(l=>l.FR?.some(f=>f.E?.some(e=>e.SI))));const entries=master.length?master:[j.AN];return entries.map(a=>({name:a.SN||a.N||"animation",timeline:a.TL,symbols:sd,fps:Number(a.MD?.FRT??j.MD?.FRT??j.AN.MD?.FRT),root:j.AN.N||"character"}))}

function matrix(m){if(m&&!Array.isArray(m)){if("a" in m||"tx" in m||"ty" in m)m=[m.a??1,m.b??0,m.c??0,m.d??1,m.tx??0,m.ty??0];else m=[m.m00??1,m.m01??0,m.m10??0,m.m11??1,m.m30??0,m.m31??0]}requireOk(Array.isArray(m)&&[6,16].includes(m.length)&&m.every(x=>typeof x==="number"&&Number.isFinite(x)),"Unsupported/nonfinite matrix");if(m.length===16){requireOk(Math.abs(m[3])+Math.abs(m[7])+Math.abs(m[11])+Math.abs(m[14])+Math.abs(m[15]-1)<1e-4,"Perspective or non-2D matrix unsupported");return [m[0],m[1],m[4],m[5],m[12],m[13]]}return m}

function point(m){return [m[4],m[5]]}

function sub(a,b){return [a[0]-b[0],a[1]-b[1]]}

function add(a,b){return [a[0]+b[0],a[1]+b[1]]}

function mul(a,s){return [a[0]*s,a[1]*s]}

function length(a){return Math.hypot(...a)}

function angle(a){requireOk(length(a)>1e-6,"Degenerate direction");return Math.atan2(a[1],a[0])}

function axis(m){return [-m[2],-m[3]]}

function unit(a){return [Math.cos(a),Math.sin(a)]}

function median(v){const a=v.slice().sort((a,b)=>a-b);return (a[Math.floor((a.length-1)/2)]+a[Math.ceil((a.length-1)/2)])/2}

function angularDelta(a,b){return Math.atan2(Math.sin(b-a),Math.cos(b-a))}

function layerMatrices(layer,type){requireOk(layer&&Array.isArray(layer.FR)&&layer.FR.length>0,"Missing "+type+" frames");const frames=[];let symbol=null;for(const f of layer.FR){requireOk(Number.isInteger(f.I)&&Number.isInteger(f.DU)&&f.DU>0&&f.I===frames.length&&f.I+f.DU<=36000,"Noncontiguous/invalid frame timeline");requireOk(Array.isArray(f.E)&&f.E.length===1&&f.E[0].SI,"Expected one visible symbol per mapped layer");const si=f.E[0].SI;requireOk(typeof si.SN==="string"&&si.SN.split("/").at(-1).toLowerCase()===type,"Wrong mapped symbol type: "+String(si.SN)+" expected "+type);requireOk(symbol===null||symbol===si.SN,"Part symbol changed within clip");symbol=si.SN;const m=matrix(si.M3D);requireOk(Math.abs(m[0]*m[3]-m[1]*m[2])>1e-7,"Singular part transform");for(let i=0;i<f.DU;i++)frames.push(m)}return {frames,symbol}}

function solveFrame(root,a){const hip=root,neck=add(hip,mul(unit(a[0]),86)),head=add(neck,mul(unit(a[1]),41)),shoulder=add(hip,mul(sub(neck,hip),.88));const out={hip,neck,head,shoulder};for(const [s,i] of [["r",2],["l",7]]){const knee=add(hip,mul(unit(a[i]),76)),ankle=add(knee,mul(unit(a[i+1]),76)),foot=unit(a[i+2]),elbow=add(shoulder,mul(unit(a[i+3]),56)),wrist=add(elbow,mul(unit(a[i+4]),50));Object.assign(out,{[s+"_knee"]:knee,[s+"_ankle"]:ankle,[s+"_heel"]:add(ankle,mul(foot,-12)),[s+"_toe"]:add(ankle,mul(foot,18)),[s+"_elbow"]:elbow,[s+"_wrist"]:wrist})}return out}

function compileClip(clip,loop,mapping=roles){requireOk(Number.isFinite(clip.fps)&&clip.fps>0&&clip.fps<=240,"Source FPS absent or invalid");const layers=clip.timeline.L;requireOk(Object.keys(mapping).length===13&&Object.keys(roles).every(k=>Number.isInteger(mapping[k])&&mapping[k]>=0&&mapping[k]<layers.length)&&new Set(Object.values(mapping)).size===13,"Mapping must bind 13 distinct source layer indices");const bound=Object.fromEntries(Object.keys(roles).map(k=>[k,layerMatrices(layers[mapping[k]],types[k])]));const n=bound.head.frames.length;requireOk(n>=2&&Object.values(bound).every(b=>b.frames.length===n),"Mapped layers have unequal frame spans");let lengths=[],adj=[],source=[];
for(let i=0;i<n;i++){const m=Object.fromEntries(Object.entries(bound).map(([k,b])=>[k,b.frames[i]]));const p=Object.fromEntries(Object.entries(m).map(([k,v])=>[k,point(v)]));const a=[angle(sub(p.head,p.hip)),angle(axis(m.head))];for(const side of ["r","l"]){const th=sub(p[side+"_shin"],p[side+"_thigh"]),sh=sub(p[side+"_foot"],p[side+"_shin"]),arm=sub(p[side+"_forearm"],p[side+"_upper"]);lengths.push(length(th),length(sh));for(const [delta,role] of [[th,side+"_thigh"],[sh,side+"_shin"],[arm,side+"_upper"]]){const d=axis(m[role]);adj.push(Math.abs(angularDelta(angle(d),angle(delta))))}a.push(angle(th),angle(sh),angle(axis(m[side+"_foot"])),angle(arm),angle(axis(m[side+"_forearm"])))}
source.push({root:p.hip,angles:a,sourceAnkles:[p.r_foot,p.l_foot]})}
const scale=76/median(lengths);requireOk(Number.isFinite(scale)&&scale>0&&scale<100,"Invalid source leg scale");const maxAxis=adj.reduce((a,b)=>Math.max(a,b),0);requireOk(maxAxis<0.65,"Layer topology mismatch: linked part axes do not agree with adjacent origins; explicit mapping required");requireOk(lengths.reduce((a,b)=>Math.max(a,b),0)/lengths.reduce((a,b)=>Math.min(a,b),Infinity)<1.5,"Unexpected segment-length variation: source topology or squashed pose requires manual review");
const x0=median(source.map(f=>f.root[0]));const frames=source.map(f=>({root:[(f.root[0]-x0)*scale,f.root[1]*scale],angles:f.angles}));let floor=-Infinity,sourceFloor=-Infinity;for(let i=0;i<n;i++){const f=frames[i],p=solveFrame(f.root,f.angles);floor=Math.max(floor,p.r_heel[1]+8,p.r_toe[1]+8,p.l_heel[1]+8,p.l_toe[1]+8);sourceFloor=Math.max(sourceFloor,...source[i].sourceAnkles.map(a=>a[1]+8))}
for(const f of frames)f.root[1]-=floor;
let error=0,maxJump=0,clearanceMin=Infinity,clearanceMax=0;for(let i=0;i<n;i++){const p=solveFrame(frames[i].root,frames[i].angles);for(const s of ["r","l"]){error=Math.max(error,Math.abs(length(sub(p[s+"_knee"],p.hip))-76),Math.abs(length(sub(p[s+"_ankle"],p[s+"_knee"]))-76),Math.abs(length(sub(p[s+"_elbow"],p.shoulder))-56),Math.abs(length(sub(p[s+"_wrist"],p[s+"_elbow"]))-50))}const clearance=-Math.max(p.r_heel[1]+8,p.r_toe[1]+8,p.l_heel[1]+8,p.l_toe[1]+8);clearanceMin=Math.min(clearanceMin,clearance);clearanceMax=Math.max(clearanceMax,clearance);if(i>0)maxJump=Math.max(maxJump,...frames[i].angles.map((a,k)=>Math.abs(angularDelta(frames[i-1].angles[k],a))))}
const first=frames[0],last=frames.at(-1);const seamAngle=Math.max(...first.angles.map((a,k)=>Math.abs(angularDelta(last.angles[k],a))));const seamRoot=length(sub(first.root,last.root));
const wanted=new Set(Object.values(bound).map(b=>b.symbol));const native={AN:{N:clip.root,SN:clip.name,TL:clip.timeline},SD:{S:clip.symbols.filter(s=>wanted.has(s.SN))},MD:{FRT:clip.fps}};
return {motion:{schema_version:1,clip:clip.name,fps:clip.fps,duration:n/clip.fps,loop:!!loop,frames,source_scale:scale,source_floor_estimate:sourceFloor,source_center_x:x0,diagnostics:{source_frames:n,source_layers:layers.length,max_axis_mismatch_rad:maxAxis,max_segment_error:error,max_adjacent_angle_rad:maxJump,loop_seam_angle_rad:seamAngle,loop_seam_root_px:seamRoot,min_ground_clearance_px:clearanceMin,max_ground_clearance_px:clearanceMax}},native}}
const ROOT=path.resolve(path.dirname(fileURLToPath(import.meta.url)),"../../..");
const LOCAL=path.join(ROOT,"game/presentation/characters/production_lab/motion_v06/local");
const PIN="f51542e76e5f5442ac66c7ec7a3863eecb1fb24d";
const BASE="https://raw.githubusercontent.com/boneboxid/AATTAAI/"+PIN+"/";
const SAMPLE="addons/AATTAAI/assets example satuan/";
const SAMPLE_FILES={
 "animations/walk.json":"625ac812078db3bcfca740b43cae9dbf99a4b60c",
 "animations/punch.json":"143e62ec02a69ce375da70db853add0eb7cd8bab",
 "animations/kick.json":"a4d0a75e463d9b7220cf826951de76388effcc12",
 "spritemap1.json":"575f895950b05141da70e0f611bdf25dde7c3c64",
 "spritemap1.png":"31e11bd86f82230397d32ae260459eb22799c265",
 "asset LICENSE.txt":"715ff739563b325b3544735278c7887d1ecbf49c"
};
const parse=p=>JSON.parse(fs.readFileSync(p,"utf8").replace(/^\uFEFF/,""));
const sha=b=>crypto.createHash("sha256").update(b).digest("hex");
const blob=b=>crypto.createHash("sha1").update(Buffer.from("blob "+b.length+"\0")).update(b).digest("hex");
async function sample(which){
 requireOk(["walk","punch","kick"].includes(which),"Sample must be walk, punch or kick");
 const folder=path.join(LOCAL,"upstream_sample");
 for(const [name,expected] of Object.entries(SAMPLE_FILES)){
  const target=path.join(folder,name);
  if(fs.existsSync(target)&&blob(fs.readFileSync(target))===expected)continue;
  const url=BASE+(SAMPLE+name).split("/").map(encodeURIComponent).join("/");
  const response=await fetch(url,{signal:AbortSignal.timeout(30000)});
  requireOk(response.ok,"Sample download failed: "+response.status+" "+name);
  const bytes=Buffer.from(await response.arrayBuffer());
  requireOk(blob(bytes)===expected,"Git blob hash mismatch: "+name);
  fs.mkdirSync(path.dirname(target),{recursive:true});fs.writeFileSync(target,bytes);
 }
 return {file:path.join(folder,"animations",which+".json"),atlas:folder};
}
function prepare(file,name,loop,atlasFolder,mapping,provenance){
 const clips=clipsOf(parse(file));const matches=name?clips.filter(x=>x.name===name):clips;const clip=matches.length===1?matches[0]:null;
 requireOk(clip,"Select exact clip name with --clip; inspect --list first");
 const built=compileClip(clip,loop,mapping);
 built.motion.source_sha256=sha(fs.readFileSync(file));built.motion.provenance=provenance;built.motion.mapping=mapping;
 const atlas=atlasFolder||path.dirname(file);
 const jsonPath=path.join(atlas,"spritemap1.json"),pngPath=path.join(atlas,"spritemap1.png");
 const hasAtlas=fs.existsSync(jsonPath)&&fs.existsSync(pngPath);
 if(hasAtlas){const info=parse(jsonPath);requireOk(Array.isArray(info.ATLAS?.SPRITES||info.sprites),"Unrecognized atlas structure");const bytes=fs.readFileSync(pngPath);requireOk(bytes.length>24&&bytes.subarray(0,8).equals(Buffer.from([137,80,78,71,13,10,26,10])),"Invalid PNG");built.motion.native_atlas={json_sha256:sha(fs.readFileSync(jsonPath)),png_sha256:sha(bytes),animation_sha256:sha(Buffer.from(JSON.stringify(built.native)))}}
 fs.mkdirSync(LOCAL,{recursive:true});
 // Validate first, then promote JSON last. Native is optional, never silently reused.
 const temp=fs.mkdtempSync(path.join(LOCAL,"stage-"));
 try {
  if(hasAtlas){fs.copyFileSync(jsonPath,path.join(temp,"spritemap1.json"));fs.copyFileSync(pngPath,path.join(temp,"spritemap1.png"));fs.writeFileSync(path.join(temp,"native_animation.json"),JSON.stringify(built.native));}
  fs.writeFileSync(path.join(temp,"motion.json"),JSON.stringify(built.motion));
  for(const name of ["spritemap1.json","spritemap1.png","native_animation.json","motion.json"]){const dest=path.join(LOCAL,name),src=path.join(temp,name);if(fs.existsSync(dest))fs.rmSync(dest);if(fs.existsSync(src))fs.renameSync(src,dest)}
 }finally{fs.rmSync(temp,{recursive:true,force:true})}
 console.log(JSON.stringify({clip:built.motion.clip,fps:built.motion.fps,duration:built.motion.duration,loop,native:hasAtlas,diagnostics:built.motion.diagnostics,output:LOCAL},null,2));
 if(loop&&(built.motion.diagnostics.loop_seam_angle_rad>0.35||built.motion.diagnostics.loop_seam_root_px>12))console.warn("WARNING: source loop seam needs visual review; no forced correction.");
}
async function main(){
 const args=process.argv.slice(2);
 if(args[0]==="--list"){requireOk(args[1],"Provide Animation.json");console.log(JSON.stringify(clipsOf(parse(args[1])).map(c=>({name:c.name,fps:c.fps,layers:c.timeline.L.map((l,i)=>({index:i,name:l.LN,symbol:l.FR?.find(f=>f.E?.[0]?.SI)?.E[0].SI.SN}))})),null,2));return}
 if(args[0]==="--sample"){const which=args[1]||"walk";const s=await sample(which);prepare(s.file,null,which==="walk",s.atlas,roles,"AATTAAI upstream example, not Stableimage demo; pinned "+PIN);return}
 if(args[0]==="--prepare"){
  const opt=k=>{const i=args.indexOf(k);return i<0?null:args[i+1]};
  requireOk(args[1]&&!args[1].startsWith("--"),"Provide local Animation.json");
  requireOk(args.includes("--loop")!==args.includes("--once"),"Choose exactly one of --loop or --once");
  prepare(path.resolve(args[1]),opt("--clip"),args.includes("--loop"),opt("--atlas-dir"),opt("--map")?parse(opt("--map")):roles,"Owner-supplied local source; license must be verified");return
 }
 throw Error("Usage: node tools/art/external_motion/prepare.mjs --list FILE | --prepare FILE [--clip EXACT_NAME] (--loop|--once) [--atlas-dir DIR] [--map FILE] | --sample walk|punch|kick");
}
if(process.argv[1]&&path.resolve(process.argv[1])===fileURLToPath(import.meta.url))main().catch(e=>{console.error(e.message);process.exitCode=1});
export {clipsOf,compileClip,solveFrame,roles};
