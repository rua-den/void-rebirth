const $=id=>document.getElementById(id), cv=$('preview'), ctx=cv.getContext('2d');
let ai=false, data, image, index=0, timer, serial=0, connecting=0;
const lastKey={local:'alpha',ai:'magenta'};
function pressed(id,on){
  $(id).classList.toggle('active',on);
  $(id).setAttribute('aria-pressed',String(on));
}
function remember(id){
  try{localStorage.setItem('void-studio-job',id)}catch{}
}
function previous(){
  try{return localStorage.getItem('void-studio-job')}catch{return null}
}
const statusText=t=>$('status').textContent=t;
const label=s=>s.replaceAll('_',' ').replace(/\b\w/g,c=>c.toUpperCase());
async function request(url,options){
  const res=await fetch(url,options), body=await res.json();
  if(!res.ok) throw Error(body.error||res.statusText);
  return body;
}
function draw(){
  if(!data)return;
  const s=data.sprites[index], [x,y,w,h]=s.rect, [px,py]=s.pivot_px;
  const W=cv.width=Math.round(cv.clientWidth*devicePixelRatio);
  const H=cv.height=Math.round(cv.clientHeight*devicePixelRatio);
  if(!W||!H)return;
  const scale=Math.min(W/(2*Math.max(px,w-px)+16),H/(h+12));
  ctx.translate(W/2,H/2+(py-h/2)*scale);
  if($('flip').classList.contains('active'))ctx.scale(-1,1);
  ctx.scale(scale,scale);
  ctx.drawImage(image,x,y,w,h,-px,-py,w,h);
  if($('anchor').classList.contains('active')){
    ctx.fillStyle='#ba99ff99';ctx.fillRect(-W/scale,0,W*2/scale,1/scale);
    ctx.fillStyle='#65ebcd';ctx.fillRect(-4,-4,8,8);
  }
  $('name').textContent=label(s.id);
  $('stats').textContent=w+' × '+h+' px   ·   Pivot '+px+', '+py+'   ·   '+(index+1)+' / '+data.sprites.length+(data.fps?'   ·   '+data.fps+' FPS':'');
  [...$('strip').children].forEach((b,i)=>b.classList.toggle('active',i===index));
}
function stop(){
  clearInterval(timer);timer=null;$('play').textContent='Phát';
  $('play').setAttribute('aria-pressed','false');
}
async function load(id){
  stop();
  const current=++serial, info=await request('/info/'+id), im=new Image();
  im.src='/atlas/'+id;await im.decode();
  if(current!==serial)return;
  data=info;image=im;index=0;
  remember(id);
  $('play').hidden=!info.fps;
  $('badge').textContent='FORGE QA · '+info.qa.toUpperCase()+'   /   '+(info.fps?'CLIP':'SPRITES');
  $('zip').href='/export/'+id;$('zip').download=id+'.zip';
  $('png').href=im.src;$('png').download=id+'.png';
  $('strip').replaceChildren(...info.sprites.map((s,i)=>{
    const b=document.createElement('button'), t=document.createElement('span');
    t.className='thumb';
    t.style.backgroundImage='url('+im.src+')';
    t.style.backgroundSize=info.columns*76+'px '+info.rows*76+'px';
    t.style.backgroundPosition=(-s.rect[0]*76/info.cell)+'px '+(-s.rect[1]*76/info.cell)+'px';
    b.append(t,label(s.id));b.onclick=()=>{stop();index=i;draw()};return b;
  }));draw();return info;
}
async function list(id){
  const jobs=await request('/jobs');
  $('jobs').replaceChildren(...jobs.map(j=>new Option(j==='void_r01'?'VOID • Bestiary R01':'Studio • '+j,j)));
  const selected=jobs.includes(id)?id:jobs[0];
  $('jobs').value=selected;return load(selected);
}
async function connect(){
  const current=++connecting;
  $('connection').textContent='Đang kết nối…';$('model').replaceChildren();
  $('retry').disabled=true;
  try{
    const models=await request('/models');
    if(current!==connecting)return;
    $('model').replaceChildren(...models.map(m=>new Option(m,m)));
    $('connection').textContent=models.length?'● 127.0.0.1:8188 · '+models.length+' checkpoint':'Chưa có checkpoint trong ComfyUI.';
  }catch(e){
    if(current===connecting)$('connection').textContent=e.message+' Hoặc chuyển sang Nhập PNG.';
  }finally{
    if(current===connecting)$('retry').disabled=false;
  }
}
function fields(){
  for(const element of $('local').querySelectorAll('input,select'))element.disabled=ai;
  for(const element of $('ai').querySelectorAll('input,select,textarea'))element.disabled=!ai;
  $('speed').hidden=$('kind').value==='0';
  $('fps').disabled=ai||$('speed').hidden;
}
function tab(on){
  if(ai!==on)lastKey[ai?'ai':'local']=$('key').value;
  ai=on;$('local').hidden=on;$('ai').hidden=!on;
  $('key').options[0].disabled=ai;$('key').value=lastKey[ai?'ai':'local'];
  $('submit').textContent=ai?'Tạo ảnh và chạy Forge':'Xử lý bằng Forge';
  pressed('importTab',!ai);pressed('comfyTab',ai);
  fields();
  if(on)connect();
}
$('importTab').onclick=()=>{if(ai)tab(false)};
$('comfyTab').onclick=()=>{if(!ai)tab(true)};
$('retry').onclick=connect;
$('kind').onchange=fields;
$('jobs').onchange=()=>load($('jobs').value).catch(e=>statusText(e.message));
$('bg').onclick=()=>pressed('bg',$('stage').classList.toggle('light'));
for(const k of ['flip','anchor'])$(k).onclick=()=>{pressed(k,!$(k).classList.contains('active'));draw()};
$('play').onclick=()=>{
  if(timer)return stop();
  if(!data?.fps)return;
  $('play').textContent='Dừng';
  $('play').setAttribute('aria-pressed','true');
  timer=setInterval(()=>{index=(index+1)%data.sprites.length;draw()},1000/data.fps);
};
$('form').onsubmit=async e=>{
  e.preventDefault();
  const buttons=['submit','importTab','comfyTab'];
  for(const id of buttons)$(id).disabled=true;
  try{
    const cfg={source:ai?'ComfyUI':'PNG',key:$('key').value,cell:+$('cell').value,
      cols:ai?1:+$('cols').value,rows:ai?1:+$('rows').value,size:ai?+$('size').value:384,
      fps:!ai&&+$('kind').value?+$('fps').value:0,seed:ai?+$('seed').value:0};
    if(ai){
      if(!$('model').value)throw Error('Chọn checkpoint trong ComfyUI.');
      cfg.model=$('model').value;cfg.prompt=$('prompt').value;
    }else{
      const file=$('file').files[0];
      if(!file||file.size>16777216)throw Error('Chọn PNG tối đa 16 MiB.');
      cfg.png=await new Promise((resolve,reject)=>{
        const r=new FileReader();r.onload=()=>resolve(r.result.split(',')[1]);r.onerror=()=>reject(r.error);r.readAsDataURL(file);
      });
    }
    statusText(ai?'ComfyUI đang tạo ảnh. Forge sẽ xử lý sau khi có PNG…':'Đang tách ảnh và kiểm tra…');
    const result=await request('/build',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(cfg)});
    const info=await list(result.id);statusText('Đã lưu output/'+result.id+' · QA '+(info?.qa?.toUpperCase()||'—'));
  }catch(e){statusText(e.message)}finally{for(const id of buttons)$(id).disabled=false}
};
window.onresize=draw;
tab(false);
list(previous()).catch(e=>{
  statusText(e.message);
  if(previous()!=='void_r01')list('void_r01').catch(inner=>statusText(inner.message));
});
