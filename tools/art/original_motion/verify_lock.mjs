// Reproduce V0.8.1 full matrix geometry; standard Node, no package dependency.
// Original equation oracle snapshot; independent GDScript/render test required.
import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),"../../..");
const dir=path.join(root,"game/presentation/characters/production_lab/");
const read=(p)=>JSON.parse(fs.readFileSync(path.join(dir,p),"utf8"));
const data=read("../runtime/data/library.json");
const override=read("../runtime/data/lock_overrides.json");
const trials=read("equipment_v08/equipment_clips.json");
Object.assign(data.clips,override.clips,trials.clips);
const K=data.controls,C=data.clips,drills=data.drills,pi=Math.PI,rad=d=>d*pi/180,mod=(a,b)=>((a%b)+b)%b,clamp=(a,l,h)=>Math.min(h,Math.max(l,a)),sm=u=>{u=clamp(u,0,1);return u*u*(3-2*u)},lerp=(a,b,u)=>a+(b-a)*u;
function foot(t,T,g){const [s,v,front,lift]=g;const q=mod(t,T);const pitch0=-13,pitch1=32,roll=p=>-(p<0?-12:18)*(Math.cos(rad(p))-1);let pitch,x,y;
if(q<=s){pitch=q<s*.28?lerp(pitch0,0,sm(q/(s*.28))):lerp(0,pitch1,sm((q-s*.65)/(s*.35)));x=front-v*q+roll(pitch);y=0;}else{const u=(q-s)/(T-s),u2=u*u,u3=u2*u,m=-v*(T-s),off=front-v*s+roll(pitch1),touch=front+roll(pitch0),arc=Math.sin(pi*u)**2;x=(2*u3-3*u2+1)*off+(u3-2*u2+u)*m+(-2*u3+3*u2)*touch+(u3-u2)*m;y=lift*arc;pitch=lerp(pitch1,pitch0,sm(u))-24*arc;}return [x,y,pitch]}
function gait(c,t){const T=c.duration,g=c.gait,phase=2*pi*t/T,r=foot(t,T,g),l=foot(t+T/2,T,g),w=Math.cos(phase-.25);const p={h:g[4]+g[5]*Math.cos(2*phase+1),lean:g[6]+2.5*Math.cos(2*phase),head:4+1.5*Math.sin(2*phase),rx:r[0],rl:r[1],rf:r[2],lx:l[0],ll:l[1],lf:l[2],ru:-2-g[7]*w,rlow:79-g[8]*w,lu:-2+g[7]*w,llow:79+g[8]*w,sword:22,x:0,rise:0};if(c.weight_shift){const [h,x,l]=c.weight_shift;p.h+=h*(1-Math.cos(2*phase));p.x+=x*Math.sin(2*phase);p.lean+=l*Math.sin(2*phase)}return p}
function slope(a,b,dt1,dt2){if(a*b<=0)return 0;const w1=2*dt2+dt1,w2=dt2+2*dt1;return (w1+w2)/(w1/a+w2/b)}
function keys(c,t){const r=c.keys;let i=0;while(i<r.length-2&&t>=r[i+1][0])i++;const a=r[i],b=r[i+1],d=b[0]-a[0],u=clamp((t-a[0])/d,0,1),u2=u*u,u3=u2*u;const out={};for(let j=0;j<K.length;j++){const x=a[1][j],y=b[1][j],sec=(y-x)/d;let m0=0,m1=0;if(i>0){const prev=r[i-1],dt=a[0]-prev[0];m0=slope((x-prev[1][j])/dt,sec,dt,d)}else if(c.loop&&r.length>2){const prev=r[r.length-2],dt=c.duration-prev[0];m0=slope((x-prev[1][j])/dt,sec,dt,d)}if(i+2<r.length){const next=r[i+2],dt=next[0]-b[0];m1=slope(sec,(next[1][j]-y)/dt,d,dt)}else if(c.loop&&r.length>2){const next=r[1],dt=next[0];m1=slope(sec,(next[1][j]-y)/dt,d,dt)}out[K[j]]=(2*u3-3*u2+1)*x+(u3-2*u2+u)*d*m0+(-2*u3+3*u2)*y+(u3-u2)*d*m1;}return out}
function sample(id,time,gear="auto"){const c=C[id],t=c.loop?mod(time,c.duration):clamp(time,0,c.duration);const p=c.gait?gait(c,t):keys(c,t);gear=gear==="auto"?c.gear:gear;if(c.group==="Locomotion"&&gear!=="none"){if(gear==="staff")Object.assign(p,{ru:31+5*Math.sin(2*pi*t/c.duration),rlow:99,sword:5});else Object.assign(p,{ru:10+10*Math.sin(2*pi*t/c.duration),rlow:95,sword:25});}return p}
const plus=(a,b)=>[a[0]+b[0],a[1]+b[1]],minus=(a,b)=>[a[0]-b[0],a[1]-b[1]],scale=(a,s)=>[a[0]*s,a[1]*s],dist=(a,b)=>Math.hypot(...minus(a,b)),up=a=>[Math.sin(rad(a)),-Math.cos(rad(a))],down=a=>[Math.sin(rad(a)),Math.cos(rad(a))];
function solve(p){const hip=[p.x,-p.h-p.rise],neck=plus(hip,scale(up(p.lean),86)),head=plus(neck,scale(up(p.head),41)),shoulder=plus(hip,scale(minus(neck,hip),.88)),o={hip,neck,head,shoulder,sword:up(p.sword)};for(const s of ["r","l"]){const a=rad(p[s+"f"]),ax=[Math.cos(a),Math.sin(a)],ankle=[p[s+"x"],-8-Math.max(-12*ax[1],18*ax[1])-p[s+"l"]-p.rise],d=dist(hip,ankle),dir=scale(minus(ankle,hip),1/d),knee=plus(plus(hip,scale(dir,d/2)),scale([dir[1],-dir[0]],Math.sqrt(Math.max(0,76**2-d*d/4)))),elbow=plus(shoulder,scale(down(p[s+"u"]),56)),wrist=plus(elbow,scale(down(p[s+"low"]),50));Object.assign(o,{[s+"_knee"]:knee,[s+"_ankle"]:ankle,[s+"_heel"]:plus(ankle,scale(ax,-12)),[s+"_toe"]:plus(ankle,scale(ax,18)),[s+"_elbow"]:elbow,[s+"_wrist"]:wrist,[s+"_reach"]:d})}return o}
function inspect(o,gear){let reach=0,ground=-Infinity,tip=-Infinity,height=0,width=0,err=0;for(const s of ["r","l"]){reach=Math.max(reach,o[s+"_reach"]);err=Math.max(err,Math.abs(dist(o.hip,o[s+"_knee"])-76),Math.abs(dist(o[s+"_knee"],o[s+"_ankle"])-76),Math.abs(dist(o.shoulder,o[s+"_elbow"])-56),Math.abs(dist(o[s+"_elbow"],o[s+"_wrist"])-50));ground=Math.max(ground,o[s+"_heel"][1]+8,o[s+"_toe"][1]+8,o[s+"_knee"][1]+9,o[s+"_wrist"][1]+9,o[s+"_elbow"][1]+8,o[s+"_ankle"][1]+8)}ground=Math.max(ground,o.head[1]+40,o.hip[1]+10.5,o.neck[1]+10.5);for(const [k,v] of Object.entries(o)){if(!Array.isArray(v)||k==="sword")continue;const r=k==="head"?40:12;height=Math.max(height,-v[1]+r);width=Math.max(width,Math.abs(v[0])+r)}if(gear!=="none"){const len=gear==="staff"?110:124,back=gear==="staff"?-64:-15;for(const [l,r] of [[len,gear==="staff"?10:0],[back,5]]){const v=plus(o.r_wrist,scale(o.sword,l));tip=Math.max(tip,v[1]+r);height=Math.max(height,-v[1]+r);width=Math.max(width,Math.abs(v[0])+r)}}return {reach,ground,tip,height,width,err}}
function drill(id,time){const d=drills[id];let t=clamp(time,0,d.duration);for(let i=0;i<d.ids.length;i++){const id=d.ids[i],dur=C[id].duration;if(t<=dur||i===d.ids.length-1)return sample(id,t,d.gear);t-=dur;if(t<=d.bridge){const a=sample(id,dur,d.gear),b=sample(d.ids[i+1],0,d.gear),w=sm(t/d.bridge);return Object.fromEntries(K.map(k=>[k,lerp(a[k],b[k],w)]))}t-=d.bridge;}throw Error("drill")}
function verify(){const results=[];let count=0;for(const [id,c] of [...Object.entries(C),...Object.entries(drills)]){let reach=0,ground=-Infinity,tip=-Infinity,height=0,width=0,err=0;let bad=[];for(const gear of c.group==="Locomotion"?["none","sword","staff"]:[c.gear])for(let n=0;n<=Math.ceil(c.duration*1000);n++){const t=Math.min(n/1000,c.duration),o=solve(drills[id]?drill(id,t):sample(id,t,gear)),a=inspect(o,gear);count++;reach=Math.max(reach,a.reach);ground=Math.max(ground,a.ground);tip=Math.max(tip,a.tip);height=Math.max(height,a.height);width=Math.max(width,a.width);err=Math.max(err,a.err);if((a.reach>=151.95||a.ground>.03||a.tip>.03||a.err>1e-6)&&bad.length<2)bad.push({t,gear,reach:a.reach,ground:a.ground,tip:a.tip===-Infinity?null:a.tip})}results.push({id,reach:+reach.toFixed(3),ground:+ground.toFixed(3),weaponY:tip===-Infinity?null:+tip.toFixed(3),height:+height.toFixed(3),width:+width.toFixed(3),segmentError:err,bad})}return {count,results}}

const result=(()=>{
const trialGears={shield_ready:"sword_shield",shield_bash:"sword_shield",bow_ready:"bow",bow_shot:"bow",fists_ready:"gauntlets",fist_punch:"gauntlets"};
const sword=[[[-15,-5],[18,-5],[18,5],[-15,5]],[[12,-14],[19,-14],[23,0],[19,14],[12,14]],[[19,-9],[102,-9],[124,0],[102,9],[19,9]],[[22,-2],[118,0],[22,4]],[[-6,-5],[7,-5],[7,5],[-6,5]]];
const staff=[[[-64,-4],[98,-4],[104,0],[98,4],[-64,4]],[[-62,-1],[99,-1],[99,1],[-62,1]],[[92,-9],[110,-10],[120,0],[110,10],[92,9],[99,0]],[[100,0],[110,-8],[118,0],[110,8]],[[-9,-6],[9,-6],[9,6],[-9,6]]];
const shield=[[-23,-34],[18,-34],[29,-12],[21,23],[0,39],[-22,23],[-29,-12]];
const bow=[[-24,-61],[-3,-47],[10,-25],[0,0],[10,25],[-3,47],[-24,61]];
const glove=[[-18,-9],[5,-13],[13,-7],[13,7],[5,13],[-18,9]];
const boot=[[-10,-5],[8,-6],[16,-3],[16,5],[-10,5]];
const unit=v=>scale(v,1/Math.hypot(...v));
function polygon(v,origin,axis){const n=[-axis[1],axis[0]];return v.map(([x,y])=>plus(origin,plus(scale(axis,x),scale(n,y))))}
function maxY(v){return Math.max(...v.map(p=>p[1]))}
function weight(t){return t<.12||t>.44?0:t<.28?sm((t-.12)/.16):t<=.36?1:1-sm((t-.36)/.08)}
const rows=[];let count=0;
for(const [id,c] of [...Object.entries(C),...Object.entries(drills)]){
 const gears=c.group==="Locomotion"?["none","sword","staff","sword_shield","bow","gauntlets"]:[trialGears[id]||c.gear];
 for(const gear of gears){
 let maxBody=-Infinity,maxBare=-Infinity,maxBoot=-Infinity,maxProp=-Infinity,maxReach=0,first=null;
 for(let i=0;i<=Math.ceil(c.duration*1000);i++){
  const t=Math.min(c.duration,i/1000);let p=drills[id]?drill(id,t):sample(id,t,trialGears[id]?"none":gear==="sword_shield"?"sword":gear==="bow"||gear==="gauntlets"?"none":gear);
  if(c.group==="Locomotion"&&gear==="sword_shield"){p.lu=20;p.llow=84}
  if(c.group==="Locomotion"&&gear==="bow"){p.lu=43;p.llow=82;p.ru=-15;p.rlow=55}
  const o=solve(p),b=inspect(o,"none");maxBody=Math.max(maxBody,b.ground);maxReach=Math.max(maxReach,b.reach);
  let footY=-Infinity,bootY=-Infinity,propY=-Infinity;
  for(const s of ["r","l"]){footY=Math.max(footY,Math.max(o[s+"_ankle"][1],o[s+"_heel"][1],o[s+"_toe"][1])+8);bootY=Math.max(bootY,maxY(polygon(boot,o[s+"_ankle"],unit(minus(o[s+"_toe"],o[s+"_ankle"])))))}
  if(gear==="sword"||gear==="sword_shield")propY=Math.max(...sword.map(poly=>maxY(polygon(poly,o.r_wrist,o.sword))));
  if(gear==="staff")propY=Math.max(...staff.map(poly=>maxY(polygon(poly,o.r_wrist,o.sword))));
  if(gear==="sword_shield")propY=Math.max(propY,maxY(polygon(shield,o.l_wrist,[1,0])));
  if(gear==="bow"){const w=id==="bow_shot"?weight(t):0;const nock=plus(scale(plus(o.l_wrist,[-24,0]),1-w),scale(o.r_wrist,w));propY=Math.max(maxY(polygon(bow,o.l_wrist,[1,0]))+4,nock[1]+1.75,o.l_wrist[1]+61+1.75)}
  if(gear==="gauntlets")for(const s of ["r","l"])propY=Math.max(propY,maxY(polygon(glove,o[s+"_wrist"],unit(minus(o[s+"_wrist"],o[s+"_elbow"])))));
  maxBare=Math.max(maxBare,footY);maxBoot=Math.max(maxBoot,bootY);maxProp=Math.max(maxProp,propY);
  if(!first&&(b.ground>.03||footY>.03||bootY>.03||propY>.03||b.reach>=151.95))first={t,body:b.ground,bare:footY,boot:bootY,prop:propY,reach:b.reach};
  count++;
 }
 rows.push({id,gear,maxBody,maxBare,maxBoot,maxProp:Number.isFinite(maxProp)?maxProp:null,maxReach,first})
 }
}
return {count,rows};})();
console.log(JSON.stringify(result,null,2));
if(result.rows.some(r=>r.first)||result.rows.length!==101)process.exitCode=1;
