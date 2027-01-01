'use strict';
const DATA=StudioModel.deepFreeze(JSON.parse(document.getElementById('studio-data').textContent));
const M=StudioModel,$=id=>document.getElementById(id),E=(tag,cls,text)=>{const n=document.createElement(tag);if(cls)n.className=cls;if(text!=null)n.textContent=text;return n};
const option=(value,text)=>{const el=E('option','',text);el.value=value;return el};
const pill=(text,cls='')=>E('span','pill '+cls,text);
const setText=(id,text)=>$(id).textContent=text;
const screens=new Map(DATA.screens.map(s=>[s.key,s])), rows=new Map(DATA.rows.map(r=>[r.i,r]));
let route=DATA.rows[0],state=null,selected=null,zoom=false,outline=false,currentView='ui';
const drafts=new Map();let savedLocal=true;
const stats=DATA.manifest;
const ctx={};let activeProfile=null,activeClip=null,frameIndex=0;
const csscolor=h=>typeof h==='string'&&/^([a-f0-9]{6}|[a-f0-9]{8})$/i.test(h)?'#'+h:'transparent';
const clamp=(x,a,b)=>Math.min(b,Math.max(a,x));
const textCase=s=>String(s||'').toLocaleLowerCase('vi');
const sourceHref=r=>typeof r==='string'&&r.startsWith('https://github.com/rua-den/void-rebirth/')?r:'#';
const fontStack=f=>({'Open Sans SemiBold':'StudioOpen,"Open Sans",sans-serif','Noto Sans':'StudioNoto,"Noto Sans",sans-serif',Inter:'Inter,StudioOpen,sans-serif','System UI':'system-ui,sans-serif'}[f]||'StudioOpen,StudioNoto,system-ui,sans-serif');
const weight=f=>f==='Noto Sans'||f==='System UI'?400:600;
function initFonts(){let style=E('style');style.textContent=DATA.fonts.map(f=>'@font-face{font-family:'+f.name+';src:url('+f.src+') format("truetype");font-weight:'+f.weight+';font-display:swap}').join('\n');document.head.append(style)}
function status(msg,bad=false){const el=$('status');el.textContent=msg;el.style.color=bad?'var(--red)':'var(--teal)'}
function key(s){return 'void-studio:'+DATA.manifest.version+':'+s.key+':'+s.digest}
function getDraft(s){if(!s)return null;if(drafts.has(s.key))return drafts.get(s.key);let d=M.newDraft(s);try{const old=localStorage.getItem(key(s));if(old){const parsed=JSON.parse(old);M.assertDraft(s,parsed);d=parsed}}catch{savedLocal=false}drafts.set(s.key,d);return d}
function save(s,d){M.assertDraft(s,d);drafts.set(s.key,d);try{if(!d.changes.length&&!d.annotations.length)localStorage.removeItem(key(s));else localStorage.setItem(key(s),JSON.stringify(d));savedLocal=true}catch{savedLocal=false}updateDraftBadge()}
function updateDraftBadge(){let d=getDraft(state);setText('draftBadge',d?d.changes.length+' layer edit / '+d.annotations.length+' note':'No editable layout');setText('draftStorage',savedLocal?'Draft giữ trong trình duyệt nếu localStorage được phép; export JSON để lưu chắc chắn.':'Draft trong phiên này; browser không cấp localStorage. Export JSON trước khi đóng.');for(let id of ['exportDraft','resetDraft','importDraft','addIssue','issueSeverity','issueNote'])$(id).disabled=!state}
function statusCls(s){return s&&s.lane==='stable'?'ok':'archive'}
function showView(tab){
 if(!['ui','evidence','art','review','versions'].includes(tab))return;currentView=tab;
 for(const el of document.querySelectorAll('.view'))el.hidden=el.id!=='view-'+tab;
 for(const b of document.querySelectorAll('[data-tab]'))b.setAttribute('aria-selected',String(b.dataset.tab===tab));
 if(tab==='ui')resizeStage();if(tab==='review')renderReview();
}
function renderRoutes(){
 let q=textCase($('routeSearch').value),scope=$('scopeFilter').value,list=DATA.rows.filter(r=>(!scope||r.scope===scope)&&textCase(r.name+' '+r.i+' '+r.review+' '+r.src).includes(q));$('routeList').replaceChildren();setText('routeCount',list.length+' / '+DATA.rows.length);
 for(const r of list){const li=E('li'),b=E('button');b.type='button';b.setAttribute('aria-pressed',String(route?.i===r.i));b.dataset.routeId=r.i;b.append(E('span','rowid',r.i),document.createTextNode(r.name),E('small','',r.scope+' · '+r.sev));b.onclick=()=>chooseRoute(r.i);li.append(b);$('routeList').append(li)}
}
function stateForRoute(preserve){
 const lang=$('localePick').value,choices=route.states.map(k=>screens.get(k)).filter(s=>s&&s.lang===lang);$('statePick').replaceChildren();
 if(!choices.length){$('statePick').append(option('','Không có layout '+lang.toUpperCase()+' đã chứng minh'));$('statePick').disabled=true;state=null}else{for(const s of choices)$('statePick').append(option(s.key,s.name));$('statePick').disabled=false;const target=choices.find(s=>preserve&&s.key===state?.key)||choices[0];$('statePick').value=target.key;state=target}
 selected=null;$('layerSearch').value='';renderStage();renderInspector();renderRouteRefs();updateDraftBadge();renderAnnotations();
}
function chooseRoute(i){if(!rows.has(i))return;route=rows.get(i);showView('ui');renderRoutes();stateForRoute(false)}
function rect(p,x,y,w,h,cls='paint'){const el=E('div',cls);p.append(el);Object.assign(el.style,{left:x+'px',top:y+'px',width:Math.max(.01,w)+'px',height:Math.max(.01,h)+'px'});return el}
function image(p,id,x,y,w,h,fit='cover'){
 let a=DATA.assets[id];if(!a||!a.src.startsWith('data:image/'))return;let n=rect(p,x,y,w,h);Object.assign(n.style,{backgroundImage:'url("'+a.src+'")',backgroundSize:fit,backgroundRepeat:'no-repeat',backgroundPosition:'center'});return n
}
function style(p,s,w,h){
 if(!s)return;if(s.kind==='flat'){if(s.draw)p.style.background=csscolor(s.bg);if(s.w&&Math.max(...s.w)>0){p.style.borderStyle='solid';p.style.borderColor=csscolor(s.border);p.style.borderWidth=[s.w[1],s.w[2],s.w[3],s.w[0]].map(v=>v+'px').join(' ')}if(s.r)p.style.borderRadius=s.r.map(v=>v+'px').join(' ')}
 if(s.kind==='nine'){const [l,t,r,b]=s.m,rx=Math.min(1,w/(l+r||1)),ry=Math.min(1,h/(t+b||1)),X=[0,l*rx,w-r*rx,w],Y=[0,t*ry,h-b*ry,h];for(const [i,j,id] of s.tiles)image(p,id,X[i],Y[j],X[i+1]-X[i],Y[j+1]-Y[j],'100% 100%')}
}
function drawText(p,str,x,y,w,h,size,ink,align,valign,family,wrap){
 if(!str)return;const e=rect(p,x,y,w,h,'scene-text'),span=E('span','',str);e.append(span);Object.assign(e.style,{fontFamily:fontStack(family),fontWeight:String(weight(family)),fontSize:(size||16)+'px',color:csscolor(ink||'ece7ddff'),justifyContent:['flex-start','center','flex-end','flex-start'][align]||'flex-start',alignItems:['flex-start','center','flex-end'][valign]||'center',whiteSpace:wrap?'pre-wrap':'pre-line'});span.style.textAlign=['left','center','right','justify'][align]||'left';if(!wrap){span.style.whiteSpace='pre';span.style.overflowWrap='normal'}return e
}
function renderStage(){
 setText('routeId',route.i+' / '+route.scope);setText('screenTitle',route.name);
 setText('routeReview',(DATA.manifest.native_release?'Review lịch sử v1.1 · ':'')+route.sev+' · '+route.review);$('scene').replaceChildren();
 if(!state){$('stageSize').hidden=true;$('stageEmpty').hidden=false;setText('stageEmpty','Không có layout '+$('localePick').value.toUpperCase()+' xác thực cho luồng này. Ảnh thật nếu có vẫn ở dưới hoặc tab Ảnh thực tế.');setText('screenBadge','REFERENCE / NOT_EXTRACTED');$('screenBadge').className='pill warn';setText('layoutStatus','Không dựng chữ hoặc màn hình giả từ trạng thái chưa được quan sát.');renderLayerTree();updateDraftBadge();return}
 $('stageSize').hidden=false;$('stageEmpty').hidden=true;setText('screenBadge',state.status);$('screenBadge').className='pill '+statusCls(state);
 const nodes=M.layout(state,getDraft(state)),made=new Map(),raw=new Map(state.nodes.map(n=>[n.id,n]));for(const r of nodes){
  const [x,y,w,h]=r.r,pnode=made.get(r.p),pr=pnode?.r,par=pnode?.el||$('scene'),n=rect(par,x-(pr?pr[0]:0),y-(pr?pr[1]:0),w,h,'scene-node');made.set(r.id,{el:n,r:r.r});n.dataset.nodeId=String(r.id);n.title=r.n+' · '+r.type;n.style.overflow=r.clip?'hidden':'visible';let orig=raw.get(r.p);n.style.opacity=String(clamp((r.opacity??1)/Math.max(.0001,orig?.opacity??1),0,1));n.classList.toggle('outline',outline);
  n.onclick=e=>{e.stopPropagation();selectLayer(r.id)};
  if(r.fill)n.style.background=csscolor(r.fill);if(r.surface){const [bx,by]=r.bleed;style(rect(n,-bx,-by,w+2*bx,h+2*by),r.surface,w+2*bx,h+2*by)}
  style(n,r.panel,w,h);image(n,r.texture,0,0,w,h,[4,5].includes(r.stretch)?'contain':'cover');image(n,r.area_art,0,0,w,h,'cover');image(n,r.gear,w*.06,h*.06,w*.88,h*.88,'contain');
  if(r.gear_edge){n.style.border='1px solid '+csscolor(r.gear_edge);n.style.borderRadius='5px'}if(r.gear_marker&&!r.gear)drawText(n,r.gear_marker,0,0,w,h,h*.3,'dce4efff',1,1,r.family,false);
  if(r.range&&r.type==='ProgressBar'){let a=rect(n,0,0,w*clamp(r.range[3],0,1),h);style(a,r.bar,w*r.range[3],h)}
  if(r.range&&r.type==='HSlider'){rect(n,0,h*.45,w,Math.max(2,h*.1)).style.background='#88909d';let a=rect(n,Math.max(0,(w-15)*r.range[3]),Math.max(0,h/2-7.5),15,15);a.style.borderRadius='100%';a.style.background='#eee7db'}
  if(r.separator)rect(n,0,h/2,w,1).style.background='#3a4450';
  const pad=r.padding||[0,0,0,0];let [l,t,rr,b]=pad,tx=l,ty=t,tw=Math.max(1,w-l-rr),th=Math.max(1,h-t-b);
  if(r.icon&&DATA.assets[r.icon]){let m=Math.min(w,h,r.iconmax||DATA.assets[r.icon].width);image(n,r.icon,r.text?l:(w-m)/2,(h-m)/2,m,m,'contain');if(r.text){tx+=m+6;tw=Math.max(1,tw-m-6)}}
  if(r.text){if(r.type==='Label'){tx=0;ty=0;tw=w;th=h}drawText(n,r.text,tx,ty,tw,th,r.font,r.ink,r.align,r.valign,r.family,r.wrap)}
  if(r.items)for(const it of r.items){let [ix,iy,iw,ih]=it.r;if(it.sel)rect(n,ix,iy,iw,ih).style.background='#34465e';drawText(n,it.t,ix+4,iy,Math.max(1,iw-4),ih,r.font,r.ink,0,1,r.family,false)}
  if(r.focused){const a=rect(n,0,0,w,h);a.style.outline='2px solid white';a.style.borderRadius='4px'}
 }
 renderLayerTree();paintSelection();resizeStage();updateDraftBadge();setStageStatus();
}
function setStageStatus(){if(!state)return;setText('layoutStatus',state.lang.toUpperCase()+' · source '+state.head+' · '+state.nodes.length+' Controls · '+state.method+($('resolutionPick').value==='1280'?' · 720p normalized preview; native 720p screenshots separate.':' · Full HD logical master.'))}
function resizeStage(){if(!state||currentView!=='ui')return;const goal=Number($('resolutionPick').value)/1920,scale=zoom?goal:Math.min(goal,Math.max(0.01,$('stageWindow').clientWidth/1920));$('scene').style.transform='scale('+scale+')';$('stageSize').style.width=1920*scale+'px';$('stageSize').style.height=1080*scale+'px';$('zoomToggle').textContent=zoom?'1:1 target':'Vừa màn';setStageStatus()}
function renderLayerTree(){
 $('layerList').replaceChildren();if(!state){setText('layerCount','0');setText('sourceNodeSummary','No layout');return}
 const q=textCase($('layerSearch').value),list=M.layout(state,getDraft(state)),depth=new Map(),edited=new Set(getDraft(state).changes.map(c=>c.nodeId));let shown=0;for(const n of list){depth.set(n.id,(depth.get(n.p)??-1)+1);if(q&&!textCase(n.n+' '+n.type+' '+(n.text||'')).includes(q))continue;shown++;
  const b=E('button','',(edited.has(n.id)?'✎ ':'')+(n.text?String(n.text).replace(/\s+/g,' ').slice(0,48):n.n)+' · '+n.type);b.title='#'+n.id+' '+n.n+' '+(n.text||'');b.type='button';b.dataset.layerId=String(n.id);b.setAttribute('aria-pressed',String(selected===n.id));b.style.paddingLeft=6+Math.min(12,depth.get(n.id))*9+'px';b.onclick=()=>selectLayer(n.id);$('layerList').append(b)}
 setText('layerCount',shown+' / '+list.length);setText('sourceNodeSummary',state.key+' · SHA-256 '+state.digest);
}
function paintSelection(){for(const el of $('scene').querySelectorAll('.scene-node')){el.classList.toggle('selected',String(selected)===el.dataset.nodeId);el.classList.toggle('outline',outline)}for(const el of $('layerList').querySelectorAll('button'))el.setAttribute('aria-pressed',String(selected!=null&&String(selected)===el.dataset.layerId))}
function selectLayer(id){if(!state||!state.nodes.some(n=>n.id===id))return;selected=id;paintSelection();renderInspector();status('Đang inspect source node #'+id+'; Apply chỉ thay draft.')}
function renderInspector(){
 let orig=state&&state.nodes.find(n=>n.id===selected);$('editFields').disabled=!orig;if(!orig){setText('selectedName','Chưa chọn layer');setText('selectedMeta','Chọn bằng cây layer hoặc canvas.');return}
 const d=getDraft(state),patch=d.changes.find(x=>x.nodeId===selected)?.patch||{},r={...orig,...patch},effective=M.layout(state,d).find(n=>n.id===selected);
 setText('selectedName',orig.n+' · '+orig.type);setText('selectedMeta','#'+orig.id+' · parent '+orig.p+' · effective ['+effective.r.map(x=>Number(x.toFixed(2))).join(', ')+'] · '+state.head.slice(0,8));$('editText').value=r.text??'';$('editText').disabled=typeof orig.text!=='string';$('editFamily').value=M.FONT_FAMILIES.includes(r.family)?r.family:'Open Sans SemiBold';$('editFamily').disabled=typeof orig.text!=='string';$('editFont').value=r.font??18;$('editFont').disabled=typeof orig.text!=='string';
 for(const [i,k] of ['editX','editY','editW','editH'].entries())$(k).value=r.r[i];const canGap=['HBoxContainer','VBoxContainer'].includes(orig.type)&&Number.isFinite(orig.gap);$('editGap').disabled=!canGap;$('editGap').value=canGap?r.gap:'';
}
function renderAnnotations(){
 $('annotations').replaceChildren();if(!state)return;const d=getDraft(state);
 for(let i=0;i<d.annotations.length;i++){const a=d.annotations[i],box=E('div','issue-note');box.append(E('b','',a.severity+' · '+(a.nodeId===null?'screen':'#'+a.nodeId)),E('p','issue-text',a.note));const b=E('button','danger','Xóa note');b.type='button';b.onclick=()=>{save(state,M.removeAnnotation(state,getDraft(state),i));renderAnnotations();status('Đã xóa note draft.')};box.append(b);$('annotations').append(box)}
}
function downloadJSON(obj,name){const url=URL.createObjectURL(new Blob([JSON.stringify(obj,null,2)+'\n'],{type:'application/json'})),a=E('a');a.href=url;a.download=name;a.style.display='none';document.body.append(a);a.click();a.remove();setTimeout(()=>URL.revokeObjectURL(url),3000)}
function renderRouteRefs(){
 const panel=$('uiRefs'),contextPanel=$('uiContextPanel'),context=$('uiContextRefs');panel.replaceChildren();context.replaceChildren();contextPanel.hidden=true;contextPanel.open=false;
 const locale=$('localePick').value.toUpperCase(),res=$('resolutionPick').value==='1920'?'1920x1080':'1280x720';
 const primary=route.primary_reference_id==null?null:DATA.refs[route.primary_reference_id],current=route.native_primary_id==null||route.native_primary_id===route.primary_reference_id?null:DATA.refs[route.native_primary_id],variants=route.reference_ids.filter(id=>id!==route.primary_reference_id&&id!==route.native_primary_id).map(id=>DATA.refs[id]).filter(Boolean),contexts=route.context_reference_ids.map(id=>DATA.refs[id]).filter(Boolean);
 const matches=r=>r.locale===locale&&r.resolution===res;
 const ranked=list=>list.slice().sort((a,b)=>Number(matches(b))-Number(matches(a))||Number(b.locale===locale)-Number(a.locale===locale));
 let note=route.evidence_note;
 if(current)note+=' Ảnh chính lịch sử giữ nguyên; ảnh native đã duyệt nằm cạnh đó.';
 if(primary){note+=' Ảnh chính luôn hiển thị cùng locale/kích thước nguồn thật, kể cả khi không khớp bộ lọc đang chọn.';if(!matches(primary))note+=' Ảnh chính không khớp locale/độ phân giải đã chọn.'}
 if(primary&&!matches(primary)&&!(current&&matches(current))&&!variants.some(matches))note+=' Chưa có ảnh đúng cả locale + resolution cho nhóm này.';
 setText('routeEvidenceNote',note);
 // Primary is never lost to a resolution filter or the six-card preview cap.
 // Variants must depict this route; all broad context stays in another section.
 if(primary)panel.append(refButton(primary,'primary'));
 if(current)panel.append(refButton(current,'native-primary'));
 for(const r of ranked(variants).slice(0,Math.max(0,6-(primary?1:0)-(current?1:0))))panel.append(refButton(r,'variant'));
 if(!primary&&!variants.length)panel.append(E('small','muted','Chưa có ảnh độc lập của luồng trong corpus nguồn.'));
 if(contexts.length){contextPanel.hidden=false;setText('contextEvidenceNote',route.context_evidence_note);for(const r of ranked(contexts).slice(0,4))context.append(refButton(r,'context'))}
}
function refButton(r,role='global'){const b=E('button','ref-btn');b.type='button';b.dataset.refKey=r.key;b.dataset.refId=String(r.id);b.dataset.evidenceRole=role;const im=E('img');im.src=r.thumb;im.alt=r.label+' · '+r.source;im.loading='lazy';const label={primary:'ẢNH CHÍNH / primary', 'native-primary':'Ảnh native đã duyệt / verified',variant:'Ảnh đúng luồng / variant',context:'BỐI CẢNH / không phải bằng chứng',global:'Atlas chung / source'}[role];b.append(im,E('span','eyebrow',label),E('span','',r.label+' · '+r.source));b.onclick=()=>openProof(r.id);return b}
function showDialog(d){if(typeof d.showModal==='function')d.showModal();else d.setAttribute('open','')}
function closeDialog(d){if(typeof d.close==='function')d.close();else d.removeAttribute('open')}
function openProof(i){let r=DATA.refs[i];if(!r)return;setText('proofTitle',r.label+' · '+r.source);$('proofImage').src=r.thumb;$('proofImage').alt=r.label;setText('proofMeta','Provenance: '+r.source+'\n'+(r.source.startsWith('Board')?'Commit chứa file ảnh (không xác nhận commit lúc chụp): ':'Build/proof version: ')+r.version+'\nSHA-256 file nguồn: '+r.sha256+'\n'+r.path+(r.stage?'\nStage: '+r.stage+' · '+r.scope+'\nPublished main: '+r.production+'\nReviewed game: '+r.reviewed+'\nArtifact: '+r.artifact_id+'\nPreview nén WebP (không phải PNG gốc): '+r.thumbnail_size.join('×')+' · SHA-256 '+r.thumbnail_sha256:''));$('proofLink').href=sourceHref(r.url);showDialog($('proofDialog'))}
function renderProofs(){const q=textCase($('proofSearch').value),l=$('proofLocale').value,res=$('proofRes').value,k=$('proofKind').value;const list=DATA.refs.filter(r=>(!l||r.locale===l)&&(!res||r.resolution===res)&&(!k||r.source.includes(k))&&textCase(r.label+' '+r.path).includes(q));setText('proofCount',list.length+' / '+DATA.refs.length+' ảnh');$('proofGrid').replaceChildren(...list.map(r=>refButton(r,'global')))}
const roleLabel=r=>({enemy:'Mob',miniboss:'Miniboss',boss:'Boss'}[r]||r);
function artCard(p){
 const b=E('button','card artcard');b.type='button';b.dataset.profile=p.id;b.append(pill(roleLabel(p.role),p.role==='boss'?'archive':'info'),E('h3','',p.id));const pair=E('div','pair');
 for(const f of ['stock','clarity']){const d=E('div'),im=E('img');im.loading='lazy';im.src=p.previews[f].preview;im.alt=p.id+' '+f;d.append(im,E('small','',f==='stock'?'R0 stock':'R0 painted'));pair.append(d)}b.append(pair,pill(p.motion?'R01 · '+p.motion.clips.length+' clips':'Painted-only · đã có art',p.motion?'archive':'ok'));if(p.motion)b.append(E('p','',p.motion.total_references+' frame refs · '+p.motion.pixel_distinct+' ảnh pixel-distinct · '+(p.runtime_observation?'scrubber lưu trữ':'polish pending')));else b.append(E('p','','Không có R01 alternate trong registry hiện tại.'));if(p.runtime_observation){const v=p.runtime_observation;b.append(pill(v.runtime==='accepted'?'Đã kiểm chứng: '+v.tested_form+' · '+v.observed_action:'Chưa có bằng chứng runtime mới',v.runtime==='accepted'?'ok':'archive'))}b.onclick=()=>openArt(p.id);return b
}
function renderArt(){const q=textCase($('artSearch').value),role=$('artRole').value,mode=$('artMode').value,ps=DATA.art.profiles.filter(p=>(!role||p.role===role)&&(!mode||Boolean(p.motion)===(mode==='r01'))&&textCase(p.id+' '+p.role+' '+p.areas.join(' ')).includes(q));$('artGrid').replaceChildren(...ps.map(artCard));setText('artCount',ps.length+' / '+DATA.art.profiles.length)}
function openArt(id){
 activeProfile=DATA.art.profiles.find(p=>p.id===id);if(!activeProfile)return;const p=activeProfile;setText('artTitle',p.id+' · '+roleLabel(p.role));setText('artDetailMeta',p.status+' · khu vực '+p.areas.join(', ')+' · source '+p.source_sha);$('artStill').replaceChildren();
 if(p.runtime_observation){const v=p.runtime_observation,box=E('div','card');box.append(E('h3','',v.runtime==='accepted'?'Ảnh runtime đã duyệt':'Chờ kiểm chứng runtime'));if(v.thumb){const im=E('img');im.src=v.thumb;im.alt=p.id+' '+v.observed_action;box.append(im,E('p','',v.tested_form+' · '+v.observed_action),E('small','code',v.frame.file+' · '+v.frame.sha256+' · main '+DATA.manifest.art_runtime_catalog.production))}$('artStill').append(box);setText('artDetailMeta','Nguồn lưu trữ (stills / clip scrubber) · '+p.status+' · '+p.source_sha)}
 for(const [f,pr] of Object.entries(p.previews)){const b=E('div','card'),im=E('img');im.src=pr.preview;im.alt=p.id+' '+f;b.append(E('h3','',f),im,E('small','code',pr.path+' · SHA-256 '+pr.sha256));$('artStill').append(b)}
 $('motionPanel').hidden=!p.motion;setText('artSource','Profile manifest: '+DATA.art.profile_manifest+' · '+DATA.art.profile_manifest_sha256+'\n'+(p.motion?'Motion: '+p.motion.clip_file+' · '+p.motion.clip_sha256+'\nAtlas: '+p.motion.atlas_file+' · '+p.motion.atlas_sha256+(p.motion.gear_file?' · Props '+p.motion.gear_file:''):'Stock/clarity actual stored board assets, no R01 motion registry.'));
 if(p.motion){setText('motionSummary',p.motion.clips.length+' clips · '+p.motion.total_references+' frame references · '+p.motion.unique_cells+' distinct referenced cells · '+p.motion.pixel_distinct+' pixel-distinct crops · '+p.motion.status);$('clipButtons').replaceChildren();for(const c of p.motion.clips){let b=E('button','',c.name+' ('+c.frames.length+')');b.dataset.clip=c.name;b.type='button';b.onclick=()=>selectClip(c.name);$('clipButtons').append(b)}selectClip(p.motion.clips[0].name)}
 showDialog($('artDialog'));
}
function selectClip(name){if(!activeProfile?.motion)return;activeClip=activeProfile.motion.clips.find(c=>c.name===name);if(!activeClip)return;frameIndex=0;for(const b of $('clipButtons').querySelectorAll('button'))b.setAttribute('aria-pressed',String(b.dataset.clip===name));$('frameRange').max=String(activeClip.frames.length-1);showFrame()}
function showFrame(){if(!activeClip)return;frameIndex=clamp(frameIndex,0,activeClip.frames.length-1);const f=activeClip.frames[frameIndex],c=activeProfile.motion.cells[f.cell];$('motionImage').src=activeProfile.motion.preview_frames[c.preview_id];$('motionImage').alt=activeProfile.id+' '+activeClip.name+' '+(frameIndex+1);$('frameRange').value=String(frameIndex);$('framePrev').disabled=frameIndex===0;$('frameNext').disabled=frameIndex===activeClip.frames.length-1;setText('frameMeta',activeClip.name+' · frame '+(frameIndex+1)+' / '+activeClip.frames.length+' · '+f.cell+'\nRegion '+JSON.stringify(c.region)+' · speed '+activeClip.speed.toFixed(3)+' fps · duration×'+f.duration_multiplier+' · '+(activeClip.loop?'loop':'non-loop')+'\n'+activeClip.pixel_distinct+' pixel-distinct in clip · cell SHA-256 '+c.pixel_sha256)}
function severity(r){if(['20','21'].includes(r.i))return 'P1';if(r.sev.startsWith('P2'))return 'P2';if(r.sev.startsWith('P3'))return 'P3';if(/ĐỢI|CẦN CHỤP/.test(r.sev))return 'pending';return 'keep'}
function renderReview(){const q=textCase($('reviewSearch').value),f=$('severityFilter').value,all=DATA.rows.filter(r=>(!f||severity(r)===f)&&textCase(r.name+' '+r.review).includes(q));setText('reviewCount',all.length+' / '+DATA.rows.length);$('reviewGrid').replaceChildren();for(const r of all){const c=E('article','card'),sev=severity(r),label=sev==='pending'?'Cần bổ sung bằng chứng':sev==='keep'?r.sev:sev+' · '+r.sev;c.append(pill(label,sev==='P1'||sev==='P2'?'warn':sev==='P3'||sev==='pending'?'archive':'ok'),E('h3','',r.i+' · '+r.name),E('p','issue-text',(DATA.manifest.native_release?'Review lịch sử v1.1 · ':'')+r.review));
 for(const key of r.states){const s=screens.get(key),d=getDraft(s);for(const a of d.annotations)c.append(E('p','issue-note','Draft '+a.severity+' · '+a.note))}
 const b=E('button','tealbtn','Mở luồng');b.type='button';b.onclick=()=>chooseRoute(r.i);const a=E('a','','Mã nguồn ↗');a.href=sourceHref(r.source_url);a.target='_blank';a.rel='noopener noreferrer';const bar=E('div','buttonrow');bar.append(b,a);c.append(bar);$('reviewGrid').append(c)}}
function renderVersions(){
 const m=DATA.manifest,summary=$('versionSummary');summary.replaceChildren();const fact=E('div','facts');for(const [v,t] of [[m.route_count,'Nhóm UI'],[m.state_count,'State layout (32 runtime + Away)'],[m.evidence_count,'Ảnh thực tế'],[m.stable_states,'State AS-IS baseline'],[m.pending_states,'Changed / archive'],[DATA.art.summary.profiles,'Enemy profiles']]){let b=E('div','fact');b.append(E('b','',v),E('small','',t));fact.append(b)}summary.append(fact);
 for(const [name,val] of [['Current accepted main',m.accepted_main],['Geometry source',m.geometry_source],['EN geometry',m.geometry_en_status],['W1.1 proof build',m.w1_1_pack_verified.proof_build_sha],['Historical W1.1 Pack source hash',m.w1_1_pack_verified.pack_file_sha256],['Art source (stills / clip scrubber)',m.art_source],['Version',m.version]]){let d=E('div','version-item');d.append(E('b','',name),E('p','code',val));summary.append(d)}
 if(m.native_release){const d=E('div','version-item');d.append(E('b','','W1.2/W2 · native source SHA-256'),E('pre','code',Object.entries(m.native_release.source_hashes).map(([f,h])=>f+' · '+h).join('\n')));summary.append(d)}
 summary.append(E('h3','','Version history / Các mốc baseline bất biến'));for(const h of m.history){let d=E('div','version-item');d.append(E('b','',h.version),E('p','muted',h.status),E('p','code','main '+h.accepted_main+' · geometry '+h.geometry_baseline+' · proof '+h.proof_build));summary.append(d)}
 summary.append(E('div','warning','Bản ghi đã xác minh không bị sửa bởi draft. Future team thêm manifest version mới sau khi đúng SHA accepted + runtime proof; không thay trạng thái archive thành current chỉ bằng ảnh cũ.'));
 $('manifestList').replaceChildren();for(const s of m.states){let d=E('details','version-item');d.append(E('summary','',s.key+' · '+s.status),E('p','code','source '+s.source_sha+'\nraw JSON SHA-256 '+s.raw_json_sha256+'\n'+s.source_method));$('manifestList').append(d)}
}
initFonts();
if(stats.native_release)setText('reviewNativeScope','W1.2/W2 có ảnh native riêng đã duyệt; geometry mới của W1.2/3 chưa cập nhật.');
setText('headMeta','VER '+stats.version+' · ACCEPTED MAIN '+stats.accepted_main.slice(0,8)+' · UI SOURCE '+stats.geometry_source.slice(0,8)+' · OFFLINE / DRAFT ONLY. Không phải chứng nhận pixel/runtime.');
for(const s of new Set(DATA.rows.map(r=>r.scope)))$('scopeFilter').append(option(s,s));for(const f of M.FONT_FAMILIES)$('editFamily').append(option(f,f));
for(const b of document.querySelectorAll('[data-tab]')){b.setAttribute('role','tab');b.onclick=()=>showView(b.dataset.tab)}
$('routeSearch').oninput=renderRoutes;$('scopeFilter').onchange=renderRoutes;$('localePick').onchange=()=>stateForRoute(false);
$('statePick').onchange=()=>{state=screens.get($('statePick').value)||null;selected=null;renderStage();renderInspector();renderAnnotations();renderRouteRefs()};
$('resolutionPick').onchange=()=>{resizeStage();renderRouteRefs()};$('zoomToggle').onclick=()=>{zoom=!zoom;resizeStage()};$('outlineToggle').onclick=()=>{outline=!outline;$('outlineToggle').setAttribute('aria-pressed',String(outline));paintSelection()};window.addEventListener('resize',resizeStage);
$('layerSearch').oninput=renderLayerTree;$('applyEdit').onclick=()=>{if(!state||selected===null)return;const orig=state.nodes.find(n=>n.id===selected),d=getDraft(state),p={r:['editX','editY','editW','editH'].map(k=>Number($(k).value))};try{if(typeof orig.text==='string'){p.text=$('editText').value;p.font=Number($('editFont').value);p.family=$('editFamily').value}if(!$('editGap').disabled)p.gap=Number($('editGap').value);save(state,M.patch(state,d,selected,p));renderStage();renderInspector();status('Draft đã lưu cho layer #'+selected+'; source giữ nguyên.')}catch(e){status(e.message,true)}};
$('resetLayer').onclick=()=>{if(!state||selected===null)return;save(state,M.resetLayer(state,getDraft(state),selected));renderStage();renderInspector();status('Đã reset layer về nguyên bản.')};
$('resetDraft').onclick=()=>{if(!state)return;const d=getDraft(state);if((d.changes.length||d.annotations.length)&&!window.confirm('Xóa toàn bộ draft và annotation của màn này? Baseline không đổi.'))return;save(state,M.newDraft(state));renderStage();renderInspector();renderAnnotations();status('Đã reset draft màn này; baseline giữ nguyên.')};
$('addIssue').onclick=()=>{if(!state)return;try{save(state,M.annotate(state,getDraft(state),{nodeId:selected,severity:$('issueSeverity').value,note:$('issueNote').value}));$('issueNote').value='';renderAnnotations();status('Annotation đã thêm vào draft.')}catch(e){status(e.message,true)}};
$('exportDraft').onclick=async()=>{if(!state)return;const s=state;try{const d=await M.exportDraft(s,getDraft(s));downloadJSON(d,'VOID-draft-'+s.key.replace('/','-')+'-'+s.head.slice(0,8)+'.json');status('Đã export JSON · SHA-256 '+d.sha256)}catch(e){status(e.message,true)}};
$('importDraft').onclick=()=>{if(state)$('draftFile').click()};$('draftFile').onchange=async()=>{const f=$('draftFile').files[0],s=state;$('draftFile').value='';if(!f||!s)return;try{const d=await M.importDraft(s,await f.text());if(state?.key!==s.key)throw Error('Đã đổi màn hình khi đọc draft');const old=getDraft(s);if((old.changes.length||old.annotations.length)&&!window.confirm('Thay draft local của đúng baseline này bằng file import?'))return;save(s,d);renderStage();renderInspector();renderAnnotations();status('Khôi phục draft đã kiểm checksum và baseline.')}catch(e){status(e.message,true)}};
$('viewAllRefs').onclick=()=>showView('evidence');$('proofClose').onclick=()=>closeDialog($('proofDialog'));for(const id of ['proofLocale','proofRes','proofKind'])$(id).onchange=renderProofs;$('proofSearch').oninput=renderProofs;
for(const [v,t] of [[DATA.art.summary.profiles,'Profiles'],[DATA.art.summary.mob,'Mob'],[DATA.art.summary.miniboss,'Miniboss'],[DATA.art.summary.boss,'Boss'],[DATA.art.summary.r01,'R01 alternate'],[DATA.art.summary.painted_only,'Painted-only']]){const e=E('div','fact');e.append(E('b','',v),E('small','',t));$('artFacts').append(e)}setText('artNote',DATA.art.note);
$('artSearch').oninput=renderArt;$('artRole').onchange=$('artMode').onchange=renderArt;$('artClose').onclick=()=>closeDialog($('artDialog'));$('framePrev').onclick=()=>{frameIndex--;showFrame()};$('frameNext').onclick=()=>{frameIndex++;showFrame()};$('frameRange').oninput=()=>{frameIndex=Number($('frameRange').value);showFrame()};
$('reviewSearch').oninput=renderReview;$('severityFilter').onchange=renderReview;$('manifestExport').onclick=()=>downloadJSON(DATA.manifest,'VOID-studio-manifest-'+DATA.manifest.version+'.json');
renderRoutes();stateForRoute(false);renderProofs();renderArt();renderReview();renderVersions();
