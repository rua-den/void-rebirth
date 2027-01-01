// Local DOM execution of the actual self-contained index.html, not browser pixel QA.
const assert=require('node:assert/strict');
const fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto');
const {JSDOM,VirtualConsole,ResourceLoader}=require('jsdom');
const M=require('../source/model.js');
const h=fs.readFileSync(path.join(process.env.STUDIO_DIR||path.join(__dirname,'..'),'index.html'),'utf8');
const errors=[],requests=[],downloads=[];
class OfflineLoader extends ResourceLoader{fetch(url){if(!url.startsWith('data:'))requests.push(url);return null}}
const vc=new VirtualConsole();vc.on('jsdomError',e=>errors.push(String(e)));vc.on('error',e=>errors.push(String(e)));
const dom=new JSDOM(h,{url:'file:///VOID-Studio/index.html',runScripts:'dangerously',pretendToBeVisual:true,virtualConsole:vc,resources:new OfflineLoader(),beforeParse(w){
 w.TextEncoder=TextEncoder;w.TextDecoder=TextDecoder;w.Blob=Blob;w.confirm=()=>true;
 let pending=null;w.URL.createObjectURL=b=>{pending=b;return 'blob:mock-offline'};w.URL.revokeObjectURL=()=>{};
 w.HTMLAnchorElement.prototype.click=function(){if(this.download)downloads.push({name:this.download,blob:pending})};
 Object.defineProperty(w.HTMLElement.prototype,'clientWidth',{get(){return 1000},configurable:true});
}});
const {window:w}=dom,$=id=>w.document.getElementById(id),data=JSON.parse($('studio-data').textContent);
const count=(id,selector)=>$(id).querySelectorAll(selector).length;
const change=(id,value,event='change')=>{$(id).value=value;$(id).dispatchEvent(new w.Event(event,{bubbles:true}))};
const tick=()=>new Promise(r=>setTimeout(r,10));
const route=i=>$('routeList').querySelector('[data-route-id="'+i+'"]').click();
const tab=t=>w.document.querySelector('[data-tab="'+t+'"]').click();
const assertText=(id,pat)=>assert.match($(id).textContent,pat,id);
(async()=>{
 // Default and actual source layer tree.
 assert.deepEqual(errors,[]);assert.equal(count('routeList','button'),33);assertText('routeCount',/33 \/ 33/);
 const s=data.screens.find(n=>n.key==='01-base-menu/vi');assert(s);assert.equal(count('scene','.scene-node'),s.nodes.length);
 assertText('layoutStatus',/4fcf1fba/);assertText('screenBadge',/OBSERVED AS-IS/);
 // Search, route filter and source selection.
 change('routeSearch','chiến thuật','input');assert(count('routeList','button')>0&&count('routeList','button')<33);change('routeSearch','','input');
 change('scopeFilter','W1');assert(count('routeList','button')>0&&count('routeList','button')<33);change('scopeFilter','');
 route('23');assert.equal(count('uiRefs','button'),1,'Salvage primary must remain visible without a matching locale/size');assert.equal($('uiRefs').querySelector('button').dataset.refKey,'wiki-04-pack-salvage-confirm');assert.equal($('uiRefs').querySelector('button').dataset.evidenceRole,'primary');assertText('uiRefs',/1600 × 900/);assertText('routeEvidenceNote',/Enhance/);
 route('28');assert.equal($('uiRefs').querySelector('button').dataset.refKey,'battle-pack');for(const b of $('uiRefs').querySelectorAll('button'))assert(['battle-pack','wiki-11-battle-pack-weapon-swap'].includes(b.dataset.refKey),'Battle Pack cannot show hub Pack/Skills as route evidence');
 route('27');for(const b of $('uiRefs').querySelectorAll('button'))assert(b.dataset.refKey.startsWith('boss-'),'Boss route only boss-specific actual refs');
 route('32');assert.equal($('uiRefs').querySelector('button').dataset.refKey,'battle-14');assert(count('uiContextRefs','button')>0);for(const b of $('uiContextRefs').querySelectorAll('button'))assert.equal(b.dataset.evidenceRole,'context');
 route('20');assertText('screenBadge',/ARCHIVE ONLY/);change('localePick','en');assert.equal($('stageSize').hidden,true);assertText('stageEmpty',/Không có layout EN/);change('resolutionPick','1280');assert(count('uiRefs','button')<=6);assert.equal($('uiRefs').querySelector('button').dataset.evidenceRole,'primary');assert.equal($('uiRefs').querySelector('button').dataset.refKey,'r2-06a-full-pack');assert([...$('uiRefs').querySelectorAll('button')].some(b=>data.refs[Number(b.dataset.refId)].locale==='EN'&&data.refs[Number(b.dataset.refId)].resolution==='1280x720'));
 if(data.manifest.native_release){const b=$('uiRefs').querySelector('[data-evidence-role="native-primary"]');assert.equal(b.dataset.refKey,'w12-vi-1920x1080-01-pack');assertText('routeEvidenceNote',/Ảnh chính lịch sử/);b.click();assertText('proofMeta',/Preview nén WebP \(không phải PNG gốc\): 768×432/);assertText('proofMeta',new RegExp(data.refs[Number(b.dataset.refId)].sha256));assert($('proofImage').src.startsWith('data:image/webp;base64,'));$('proofClose').click()}
 change('localePick','vi');change('resolutionPick','1280');assertText('layoutStatus',/720p normalized preview/);assert.match($('scene').style.transform,/scale\(/);
 route('29');assert.equal($('stageSize').hidden,true);route('33');assert.equal($('stageSize').hidden,true);
 route('01');change('resolutionPick','1920');assert.equal(count('scene','.scene-node'),s.nodes.length);
 // Real native label selection, edit, canvas view, and separate annotation.
 let n=s.nodes.find(x=>x.type==='Label'&&x.text&&x.r[2]>3&&x.r[3]>3);assert(n);
 $('layerList').querySelector('[data-layer-id="'+n.id+'"]').click();assert.equal($('editText').value,n.text);assertText('selectedMeta',new RegExp('#'+n.id+' '));
 $('editText').value='Bản nháp <script>window.__pwn=1</script>';const newX=n.r[0]+5;$('editX').value=String(newX);$('editFont').value=22;$('applyEdit').click();
 let layer=$('scene').querySelector('[data-node-id="'+n.id+'"]');assert(layer.textContent.includes('Bản nháp <script>'));assert.equal(w.__pwn,undefined);assertText('draftBadge',/1 layer edit/);assertText('selectedMeta',/effective/);
 $('issueSeverity').value='P2';$('issueNote').value='Focus test draft';$('addIssue').click();assertText('annotations',/Focus test draft/);assertText('draftBadge',/1 note/);
 $('exportDraft').click();await tick();assert.equal(downloads.length,1);let out=JSON.parse(await downloads[0].blob.text());let {sha256,...payload}=out;
 assert.equal(out.baseline.source_sha,s.head);assert.equal(out.baseline.source_json_sha256,s.digest);assert.equal(payload.changes[0].patch.r[0],newX);assert.equal(sha256,crypto.createHash('sha256').update(M.canonical(payload)).digest('hex'));assert.equal(payload.annotations[0].note,'Focus test draft');
 assert.equal(JSON.parse($('studio-data').textContent).screens.find(x=>x.key===s.key).nodes.find(x=>x.id===n.id).text,n.text); // source remains unchanged
 // Reset and valid/tampered draft import through the exact file handler.
 $('resetLayer').click();assertText('draftBadge',/0 layer edit/);assert.equal($('editText').value,n.text);$('resetDraft').click();assertText('draftBadge',/0 note/);
 async function importFile(text){Object.defineProperty($('draftFile'),'files',{configurable:true,value:[{text:async()=>text}]});$('draftFile').dispatchEvent(new w.Event('change',{bubbles:true}));await tick()}
 await importFile('{}');assertText('status',/Invalid draft export/);assertText('draftBadge',/0 layer edit/);
 let tamper=structuredClone(out);tamper.changes[0].patch.text='corrupt';await importFile(JSON.stringify(tamper));assertText('status',/checksum mismatch/);
 await importFile(JSON.stringify(out));assertText('status',/Khôi phục draft/);assertText('draftBadge',/1 layer edit/);assert.equal($('editText').value,'Bản nháp <script>window.__pwn=1</script>');
 route('20');await importFile(JSON.stringify(out));assertText('status',/does not match exact source baseline/);
 // Proof gallery: actual locale and physical resolution filter.
 tab('evidence');assert.equal(count('proofGrid','button'),data.manifest.native_release?171:107);change('proofLocale','EN');change('proofRes','1280x720');let expected=data.refs.filter(r=>r.locale==='EN'&&r.resolution==='1280x720').length;assert(expected>0);assert.equal(count('proofGrid','button'),expected);$('proofGrid').querySelector('button').click();assertText('proofMeta',/SHA-256 file nguồn/);$('proofClose').click();
 // Art: full roles, distinguish painted-only, actual registered frame scrub.
 tab('art');assert.equal(count('artGrid','button'),33);change('artMode','painted');assert.equal(count('artGrid','button'),25);change('artMode','r01');assert.equal(count('artGrid','button'),8);change('artRole','boss');assert.equal(count('artGrid','button'),3);change('artRole','');change('artSearch','grunt','input');assert.equal(count('artGrid','button'),1);$('artGrid').querySelector('button').click();assertText('motionSummary',/5 clips · 15 frame references · 12 distinct referenced cells · 12 pixel-distinct/);$('clipButtons').querySelector('[data-clip="attack"]').click();assertText('frameMeta',/attack · frame 1 \/ 3/);const before=$('motionImage').src;$('frameNext').click();assertText('frameMeta',/attack · frame 2 \/ 3/);assert.notEqual($('motionImage').src,before);change('frameRange','2','input');assertText('frameMeta',/frame 3 \/ 3/);assert.equal($('frameNext').disabled,true);$('artClose').click();
 // UX prioritization, version/digests, no external resource requests or script errors.
 tab('review');if(data.manifest.native_release)assertText('reviewNativeScope',/W1.2\/W2 có ảnh native riêng đã duyệt; geometry mới/);change('severityFilter','P2');assert($('reviewGrid').textContent.includes('FOCUS'));tab('versions');assert.equal(count('manifestList','details'),33);assertText('versionSummary',/2027\.01\.02-v1\b/);assertText('versionSummary',/First HTML LOCAL reference baseline/);assertText('versionSummary',/Distribution and association correction/);$('manifestExport').click();assert.equal(downloads.length,2);
 assertText('openSansLicense',/Apache License/);assertText('openSansLicense',/END OF TERMS AND CONDITIONS/);assertText('notoSansLicense',/SIL OPEN FONT LICENSE/);assertText('notoSansLicense',/TERMINATION/);assert.equal($('fontLicenses').closest('[hidden]'),null,'Readable notices must be outside hidden app views');assert.deepEqual(errors,[]);assert.deepEqual(requests,[]);console.log('DOM_INTERACTION_PASS actual generated HTML: route/filter/state/locale/720p, semantic edit/reset, guard/tamper/file import and SHA export, annotations, evidence, 33-profile art/clip scrub, review/history; 0 network requests; 0 DOM script errors (non-rendering emulator).');
})().catch(e=>{console.error(e);process.exitCode=1}).finally(()=>dom.window.close());
