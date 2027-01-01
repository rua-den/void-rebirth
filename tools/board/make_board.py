"""Build docs/board/index.html from data.json, screens.json and status.js.

Inputs come from dump_board_data.gd and capture_screens.gd. The page is static and opens from disk:
data is embedded, images are linked by relative path, status.js is loaded as a script so it can be
edited by hand without rebuilding.

Usage: python tools/board/make_board.py
"""

import json
from pathlib import Path

BOARD = Path(__file__).resolve().parents[2] / "docs" / "board"

SCREEN_GROUPS = [
    ("Menu và popup", ["away-summary", "menu", "rank-up", "bounties", "codex", "tactics", "settings"]),
    ("Túi đồ", ["pack", "pack-compare", "battle-pack"]),
    ("Skill tree / Skill build", ["skill-build", "pack-skills"]),
    ("HUD trong trận (farm)", ["battle-start", "battle-03", "battle-08", "battle-14", "battle-22", "battle-29"]),
    ("HUD đánh boss", ["boss-start", "boss-03", "boss-06", "boss-09", "boss-12", "boss-15"]),
    ("Chế độ mô phỏng", ["simulation"]),
]


def main() -> None:
    data = json.loads((BOARD / "data.json").read_text(encoding="utf-8"))
    screens = json.loads((BOARD / "img" / "screens" / "screens.json").read_text(encoding="utf-8"))
    groups = []
    for title, keys in SCREEN_GROUPS:
        items = [
            {"key": k, "title": screens[k]["title"], "src": f"img/screens/{k}.webp"}
            for k in keys
            if k in screens and (BOARD / "img" / "screens" / f"{k}.webp").exists()
        ]
        if items:
            groups.append({"title": title, "items": items})
    skill_icons = {
        s["id"]
        for s in data["skills"]
        if (BOARD.parents[1] / "assets" / "ui" / "skills" / f"{s['id']}.png").exists()
    }
    payload = {"screens": groups, "skill_icons": sorted(skill_icons), **data}
    embedded = json.dumps(payload, ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/")
    html = TEMPLATE.replace("__DATA__", embedded)
    (BOARD / "index.html").write_text(html, encoding="utf-8", newline="\n")
    print(f"BOARD wrote {BOARD / 'index.html'} ({len(html) // 1024} KiB)")


TEMPLATE = r"""<!doctype html>
<html lang="vi">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>VOID REBIRTH board</title>
<style>
:root{--bg:#14161b;--panel:#1c1f27;--line:#2c313d;--ink:#e6e8ee;--dim:#8d94a5;--gold:#e8bd63;--card:#222633}
*{box-sizing:border-box}
body{margin:0;height:100vh;overflow:hidden;background:var(--bg);color:var(--ink);font:13px/1.45 system-ui,Segoe UI,sans-serif;display:grid;grid-template:44px 1fr/220px 1fr 340px}
header{grid-column:1/4;display:flex;align-items:center;gap:12px;padding:0 14px;border-bottom:1px solid var(--line);background:var(--panel)}
header b{color:var(--gold);letter-spacing:.14em}
header .sp{flex:1}
button,select,textarea,input{font:inherit;color:var(--ink);background:var(--card);border:1px solid var(--line);border-radius:6px;padding:4px 10px}
button{cursor:pointer}button:hover{border-color:var(--gold)}
nav,aside{background:var(--panel);overflow:auto;padding:10px}
nav{border-right:1px solid var(--line)}aside{border-left:1px solid var(--line)}
nav button{display:flex;justify-content:space-between;width:100%;margin-bottom:4px;background:none;border-color:transparent;text-align:left}
nav button.on{background:var(--card);border-color:var(--gold)}
nav span{color:var(--dim)}
main{position:relative;overflow:hidden;cursor:grab;touch-action:none;background-image:radial-gradient(#262a35 1px,transparent 1px);background-size:24px 24px}
main.drag{cursor:grabbing}
#world{position:absolute;left:0;top:0;transform-origin:0 0;width:max-content;max-width:3400px}
.group{margin-bottom:70px}
.group>h2{margin:0 0 18px;font-size:34px;color:var(--gold);font-weight:600}
.row{display:flex;flex-wrap:wrap;gap:34px;align-items:flex-start}
.frame{position:relative;cursor:pointer}
.frame>.name{color:var(--dim);font-size:15px;margin-bottom:5px;display:flex;gap:8px;align-items:center}
.frame>.box{background:var(--card);border:2px solid var(--line);border-radius:8px;overflow:hidden}
.frame:hover>.box{border-color:#4a5266}.frame.sel>.box{border-color:var(--gold);box-shadow:0 0 0 3px #e8bd6340}
.screen{width:800px}.screen img{display:block;width:800px;height:450px;object-fit:contain;background:#000}
.monster{width:520px}.monster .box{padding:12px}
.forms{display:flex;gap:8px;margin-bottom:10px}
.form{flex:1;background:#2b3040;border-radius:6px;text-align:center;padding:6px;min-height:180px;display:flex;flex-direction:column;justify-content:flex-end}
.form img{max-width:100%;max-height:150px;object-fit:contain;margin:auto}
.form small{color:var(--dim)}.form.none{opacity:.35;justify-content:center}
.form.live{outline:2px solid #58b887}
table{border-collapse:collapse;width:100%;font-size:12px}
th,td{border-bottom:1px solid var(--line);padding:2px 6px;text-align:right;white-space:nowrap}
th:first-child,td:first-child{text-align:left}th{color:var(--dim);font-weight:500}
.area{width:820px}.area .box{padding:14px}.area h3,.monster h3{margin:0 0 6px}
.tag{display:inline-block;padding:0 7px;border-radius:99px;border:1px solid var(--line);font-size:11px;color:var(--dim)}
.tag.boss{color:#ff9d7a;border-color:#ff9d7a}.tag.miniboss{color:#d7a6ff;border-color:#d7a6ff}
.branch{width:400px}.branch .box{padding:10px}
.skill{display:flex;gap:10px;padding:8px 0;border-bottom:1px solid var(--line)}
.skill img{width:52px;height:52px;flex:none;border-radius:6px;background:#0004}
.skill p{margin:2px 0;color:var(--dim);font-size:12px}
.hero{width:260px}.hero img{display:block;width:260px;height:260px;object-fit:contain;padding:10px}
.issue{width:560px}.issue .box{padding:14px}.group:has(.issue){max-width:1180px}.issue img{display:block;max-width:100%;margin-top:10px}
.st{font-size:11px;border-radius:99px;padding:0 8px;border:1px solid}
.st.ok{color:#6fd39b}.st.fix{color:#ff9d7a}.st.doing{color:var(--gold)}.st.plan{color:#8fb8ff}
aside h3{margin:4px 0 8px}aside img{width:100%;border-radius:6px;background:#000;cursor:zoom-in}
aside textarea{width:100%;min-height:110px;resize:vertical}
aside .dim,.dim{color:var(--dim)}
.claude{background:var(--card);border-left:3px solid #8fb8ff;padding:8px 10px;border-radius:4px;white-space:pre-wrap}
dialog{max-width:96vw;max-height:94vh;background:#000;border:1px solid var(--line);padding:0;color:var(--ink)}
dialog img{display:block;max-width:94vw;max-height:90vh}
dialog textarea{width:70vw;height:60vh;margin:10px}
</style>
</head>
<body>
<header><b>VOID REBIRTH</b><span class="dim">board theo dõi hình ảnh · UI · quái</span><span class="sp"></span>
<input id="q" placeholder="Tìm frame…" size="22">
<button id="out">−</button><span id="pct" class="dim"></span><button id="in">+</button><button id="fit">Vừa khung</button>
<button id="export">Xuất ghi chú</button></header>
<nav id="pages"></nav><main id="view"><div id="world"></div></main><aside id="insp"></aside>
<dialog id="dlg"></dialog>
<script src="status.js"></script>
<script>
const D=__DATA__;
const S=window.BOARD_STATUS||{frames:{},issues:[]};
const $=s=>document.querySelector(s);
const el=(tag,cls,html)=>{const e=document.createElement(tag);if(cls)e.className=cls;if(html!==undefined)e.innerHTML=html;return e};
const esc=s=>String(s??'').replace(/[&<>"]/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c]));
const title=id=>id.split('_').map(w=>w[0].toUpperCase()+w.slice(1)).join(' ');
const LABEL={ok:'OK',fix:'Cần sửa',doing:'Đang sửa',plan:'Trong plan'};
const KEY='void-board-notes';
let notes={};try{notes=JSON.parse(localStorage.getItem(KEY))||{}}catch(e){}
const save=()=>{try{localStorage.setItem(KEY,JSON.stringify(notes))}catch(e){}};
const statusOf=id=>(notes[id]&&notes[id].status)||(S.frames[id]&&S.frames[id].status)||'';

/* ---------- frames ---------- */
function frame(id,name,cls,body,info){
  const f=el('div','frame '+cls);f.dataset.id=id;f.dataset.search=(id+' '+name).toLowerCase();
  const n=el('div','name',esc(name));f.appendChild(n);
  const box=el('div','box');box.innerHTML=body;f.appendChild(box);
  f._meta={id,name,info};badge(f);return f;
}
function badge(f){
  const n=f.querySelector('.name');n.querySelector('.st')?.remove();n.querySelector('.note')?.remove();
  const s=statusOf(f.dataset.id);if(s)n.appendChild(el('span','st '+s,LABEL[s]));
  if(notes[f.dataset.id]?.text)n.appendChild(el('span','note','✎'));
}
function group(titleText,frames){
  const g=el('div','group');g.appendChild(el('h2','',esc(titleText)));
  const r=el('div','row');frames.forEach(f=>r.appendChild(f));g.appendChild(r);return g;
}

/* ---------- pages ---------- */
function screensPage(){
  return D.screens.map(g=>group(g.title,g.items.map(s=>frame('screen:'+s.key,s.title,'screen',
    `<img loading="lazy" src="${s.src}" alt="">`,{img:s.src}))));
}
function appearances(id){
  const out=[];
  for(const a of D.areas){
    const ws=a.waves.filter(w=>w.counts[id]);if(!ws.length)continue;
    const n=ws.map(w=>w.counts[id]);
    out.push({area:a,first:ws[0].wave,last:ws[ws.length-1].wave,min:Math.min(...n),max:Math.max(...n)});
  }
  return out;
}
function monster(id){
  const e=D.enemies[id],ap=appearances(id);
  const forms=[['stock','Bản vector cũ (chỉ QA)'],['clarity',e.forms.includes('r01')?(e.role==='boss'?'Dạng 1 (trên 50% máu)':'Dạng 1 (đợt 1–10)'):'Đang dùng'],['r01',e.role==='boss'?'Dạng 2 (từ 50% máu)':'Dạng 2 (từ đợt 11)']].map(([k,l])=>
    e.forms.includes(k)?`<div class="form ${k==='clarity'?'live':''}"><img loading="lazy" src="img/enemies/${id}_${k}.png"><small>${l}</small></div>`
    :`<div class="form none"><small>chưa có ${l}</small></div>`).join('');
  const where=ap.length?ap.map(p=>`A${p.area.order} đợt ${p.first}${p.last>p.first?'–'+p.last:''} ×${p.min===p.max?p.max:p.min+'–'+p.max}`).join(' · ')
    :'Chỉ được triệu hồi / tách ra trong trận';
  const rows=Object.entries(e.stats).map(([a,s])=>{const ar=D.areas.find(x=>x.id===a);
    return `<tr><td>A${ar.order} ${esc(ar.name)}</td><td>${s.hp}</td><td>${s.atk}</td><td>${s.matk}</td><td>${s.def}/${s.mdef}</td><td>${s.speed}</td><td>${Math.round(s.range)}</td><td>${(s.interval_ticks/60).toFixed(2)}s</td></tr>`}).join('');
  const body=`<h3>${title(id)} <span class="tag ${e.role}">${e.role}</span></h3><div class="forms">${forms}</div>
    <div class="dim">${where}</div><table><tr><th>Khu (cấp 1, đợt 1)</th><th>HP</th><th>ATK</th><th>MATK</th><th>DEF/M</th><th>Tốc</th><th>Tầm</th><th>Nhịp</th></tr>${rows}</table>`;
  let atlas=e.forms.includes('r01')?`../../assets/review/r01/motion/${id}/atlas.png`:'';
  return frame('enemy:'+id,title(id),'monster',body,{img:atlas,caption:'Toàn bộ khung hình R01',body:where});
}
function monstersPage(){
  const by=r=>Object.keys(D.enemies).filter(i=>D.enemies[i].role===r).sort().map(monster);
  return [group('Boss',by('boss')),group('Miniboss',by('miniboss')),group('Quái thường và vật triệu hồi',by('enemy'))];
}
function areasPage(){
  return [group('Khu vực · đợt nào ra con gì',D.areas.map(a=>{
    const ids=[...new Set(a.waves.flatMap(w=>Object.keys(w.counts).filter(k=>w.counts[k])))];
    const head=ids.map(i=>`<th>${title(i)}</th>`).join('');
    const rows=a.waves.map(w=>`<tr><td>Đợt ${w.wave}${w.wave===a.boss_wave?' ★':''}</td>${ids.map(i=>`<td>${w.counts[i]||''}</td>`).join('')}</tr>`).join('');
    const body=`<h3>A${a.order} · ${esc(a.name)}</h3><div class="dim">Rank ${a.rank} · cấp ${a.level_min}–${a.level_max} · boss ${esc(a.boss_name)} (đợt ${a.boss_wave}) · farm đợt ${a.farm_wave} · tối đa ${a.enemy_cap} quái trên sân<br>
      HP ×${a.hp_mult_bps/10000} · ATK ×${a.atk_mult_bps/10000} · DEF +${a.def_add} · XP ×${a.xp_mult_bps/10000}</div><table><tr><th>Đợt</th>${head}</tr>${rows}</table>`;
    return frame('area:'+a.id,'A'+a.order+' '+a.name,'area',body,{});
  }))];
}
function skillsPage(){
  const classes=[...new Set(D.skills.map(s=>s.class))];
  const card=s=>`<div class="skill">${D.skill_icons.includes(s.id)?`<img loading="lazy" src="../../assets/ui/skills/${s.id}.png">`:'<img alt="">'}
    <div><b>${esc(s.name)}</b> <span class="tag">${s.kind}</span>
    <p>${s.cost?'Tốn '+s.cost+' · ':''}${s.cooldown_ticks?'Hồi '+(s.cooldown_ticks/60)+'s':''}</p>
    <p>${esc(s.rank1).replace(/\n/g,'<br>')}</p>${s.rank5&&s.rank5!==s.rank1?`<p>${esc(s.rank5).replace(/\n/g,'<br>')}</p>`:''}</div></div>`;
  return classes.map(c=>{
    const mine=D.skills.filter(s=>s.class===c),branches=[...new Set(mine.map(s=>s.branch))];
    return group(title(c),branches.map(b=>{
      const list=mine.filter(s=>s.branch===b),fam=list.find(s=>s.family)?.family;
      const name=b?title(b)+(fam?' · '+title(fam):''):'Lõi';
      return frame('skill:'+c+':'+(b||'core'),title(c)+' · '+name,'branch',list.map(card).join(''),{});
    }));
  });
}
function heroesPage(){
  const classes=[...new Set(D.weapons.map(w=>w.class))];
  return classes.map(c=>group(title(c),D.weapons.filter(w=>w.class===c).map(w=>
    frame('weapon:'+w.family,title(w.family),'hero',`<img loading="lazy" src="img/heroes/${w.family}.png">`,{img:`img/heroes/${w.family}.png`}))));
}
function issuesPage(){
  const order={fix:0,doing:1,plan:2,ok:3};
  const cards=[...S.issues].sort((a,b)=>order[statusOf('issue:'+a.id)||a.status]-order[statusOf('issue:'+b.id)||b.status]).map(i=>{
    S.frames['issue:'+i.id]={status:i.status,note:i.detail};
    return frame('issue:'+i.id,i.id,'issue',`<h3>${esc(i.title)}</h3><div>${esc(i.detail)}</div>${i.img?`<img src="${i.img}" alt="">`:''}`,i.img?{img:i.img}:{});
  });
  return [group('Việc đang theo dõi',cards)];
}
const PAGES=[['issues','Việc cần theo dõi',issuesPage],['screens','Màn hình & HUD',screensPage],['monsters','Quái & boss',monstersPage],
  ['areas','Khu vực & đợt',areasPage],['skills','Skill',skillsPage],['heroes','Nhân vật & vũ khí',heroesPage]];

/* ---------- canvas ---------- */
const view=$('#view'),world=$('#world');
let cam={x:40,y:40,z:.4},page='issues',selected=null;
const cams={};
function apply(){world.style.transform=`translate(${cam.x}px,${cam.y}px) scale(${cam.z})`;$('#pct').textContent=Math.round(cam.z*100)+'%';
  view.style.backgroundPosition=`${cam.x}px ${cam.y}px`}
function zoomAt(px,py,z){z=Math.min(3,Math.max(.05,z));cam.x=px-(px-cam.x)*z/cam.z;cam.y=py-(py-cam.y)*z/cam.z;cam.z=z;apply()}
function fit(){const w=world.scrollWidth;cam.z=Math.min(1,(view.clientWidth-60)/w);cam.x=30;cam.y=30;apply()}
function centerOn(f){const a=f.getBoundingClientRect(),v=view.getBoundingClientRect();
  cam.x+=v.left+v.width/2-(a.left+a.width/2);cam.y+=v.top+v.height/2-(a.top+a.height/2);apply()}
view.addEventListener('wheel',e=>{e.preventDefault();const r=view.getBoundingClientRect();
  if(e.shiftKey){cam.x-=e.deltaY;apply();return}
  zoomAt(e.clientX-r.left,e.clientY-r.top,cam.z*Math.exp(-e.deltaY*.0015))},{passive:false});
let drag=null;
view.addEventListener('pointerdown',e=>{drag={x:e.clientX,y:e.clientY,cx:cam.x,cy:cam.y,moved:false,frame:e.target.closest('.frame')};view.setPointerCapture(e.pointerId)});
view.addEventListener('pointermove',e=>{if(!drag)return;const dx=e.clientX-drag.x,dy=e.clientY-drag.y;
  if(Math.abs(dx)+Math.abs(dy)>4){drag.moved=true;view.classList.add('drag')}cam.x=drag.cx+dx;cam.y=drag.cy+dy;apply()});
view.addEventListener('pointerup',()=>{if(drag&&!drag.moved&&drag.frame)select(drag.frame);drag=null;view.classList.remove('drag')});
view.addEventListener('pointercancel',()=>{drag=null;view.classList.remove('drag')});
$('#in').onclick=()=>zoomAt(view.clientWidth/2,view.clientHeight/2,cam.z*1.25);
$('#out').onclick=()=>zoomAt(view.clientWidth/2,view.clientHeight/2,cam.z/1.25);
$('#fit').onclick=fit;

/* ---------- inspector ---------- */
function select(f){
  selected?.classList.remove('sel');selected=f;f.classList.add('sel');
  const {id,name,info}=f._meta,box=$('#insp'),mine=notes[id]||{},theirs=S.frames[id];
  box.innerHTML=`<h3>${esc(name)}</h3><div class="dim">${esc(id)}</div>`;
  if(info?.img){const i=el('img');i.src=info.img;i.onclick=()=>{const d=$('#dlg');d.innerHTML=`<img src="${info.img}">`;d.showModal()};box.appendChild(i);
    if(info.caption)box.appendChild(el('div','dim',esc(info.caption)))}
  if(info?.body)box.appendChild(el('p','',esc(info.body)));
  if(theirs?.note){box.appendChild(el('h4','','Ghi chú của Claude'));box.appendChild(el('div','claude',esc(theirs.note)))}
  box.appendChild(el('h4','','Trạng thái'));
  const sel=el('select');sel.innerHTML=['','ok','fix','doing','plan'].map(v=>`<option value="${v}">${v?LABEL[v]:'(theo Claude)'}</option>`).join('');
  sel.value=mine.status||'';box.appendChild(sel);
  box.appendChild(el('h4','','Ghi chú của bạn'));
  const t=el('textarea');t.value=mine.text||'';t.placeholder='Muốn sửa gì ở đây?';box.appendChild(t);
  const put=()=>{notes[id]={status:sel.value,text:t.value};if(!sel.value&&!t.value)delete notes[id];save();badge(f)};
  sel.onchange=put;t.oninput=put;
}
$('#export').onclick=()=>{
  const md=Object.entries(notes).map(([id,n])=>`- ${id}${n.status?' ['+LABEL[n.status]+']':''}: ${n.text||''}`).join('\n')||'(chưa có ghi chú)';
  const d=$('#dlg');d.innerHTML='<form method="dialog"><textarea readonly></textarea><br><button>Đóng</button></form>';
  d.querySelector('textarea').value=md;d.showModal();d.querySelector('textarea').select();navigator.clipboard?.writeText(md).catch(()=>{});
};
$('#dlg').addEventListener('click',e=>{if(e.target.tagName==='DIALOG'||e.target.tagName==='IMG')$('#dlg').close()});

/* ---------- navigation ---------- */
function show(key){
  cams[page]={...cam};page=key;selected=null;
  world.replaceChildren(...PAGES.find(p=>p[0]===key)[2]());
  $('#insp').innerHTML='<p class="dim">Kéo để di chuyển, lăn chuột để zoom (Shift + lăn: cuộn ngang). Bấm vào một frame để xem chi tiết và ghi chú. Ghi chú lưu trong trình duyệt này; bấm “Xuất ghi chú” rồi dán cho Claude.</p>';
  [...$('#pages').children].forEach(b=>b.classList.toggle('on',b.dataset.k===key));
  if(cams[key]){cam=cams[key];apply()}else fit();
  try{history.replaceState(null,'','#'+key)}catch(e){}
}
PAGES.forEach(([k,l,fn])=>{const b=el('button','',`${l}<span>${fn().reduce((n,g)=>n+g.querySelectorAll('.frame').length,0)}</span>`);
  b.dataset.k=k;b.onclick=()=>show(k);$('#pages').appendChild(b)});
$('#q').addEventListener('keydown',e=>{if(e.key!=='Enter')return;const q=e.target.value.trim().toLowerCase();if(!q)return;
  const all=[...world.querySelectorAll('.frame')],i=all.indexOf(selected);
  const hit=[...all.slice(i+1),...all.slice(0,i+1)].find(f=>f.dataset.search.includes(q));
  if(hit){if(cam.z<.4){cam.z=.5;apply()}select(hit);centerOn(hit)}});
const start=location.hash.slice(1);show(PAGES.some(p=>p[0]===start)?start:'issues');
</script>
</body>
</html>
"""

if __name__ == "__main__":
    main()
