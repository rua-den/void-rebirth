const $=id=>document.getElementById(id), cv=$('preview'), ctx=cv.getContext('2d');
let ai=false, data, image, index=0, timer, serial=0;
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
  const W=cv.width=cv.clientWidth*devicePixelRatio,H=cv.height=cv.clientHeight*devicePixelRatio;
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
function stop(){clearInterval(timer);timer=null;$('play').textContent='Phát'}
async function load(id){
  stop();
  const current=++serial, info=await request('/info/'+id), im=new Image();
  im.src='/atlas/'+id;await im.decode();
  if(current!==serial)return;
  data=info;image=im;index=0;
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
  }));draw();
}
async function list(id){
  const jobs=await request('/jobs');
  $('jobs').replaceChildren(...jobs.map(j=>new Option(j==='void_r01'?'VOID • Bestiary R01':'Studio • '+j,j)));
  $('jobs').value=id;await load(id);
}
async function connect(){
  $('connection').textContent='Đang kết nối…';$('model').replaceChildren();
  try{
    const models=await request('/models');
    $('model').replaceChildren(...models.map(m=>new Option(m,m)));
    $('connection').textContent=models.length?'● 127.0.0.1:8188 · '+models.length+' checkpoint':'Chưa có checkpoint trong ComfyUI.';
  }catch(e){$('connection').textContent='Chưa kết nối. Mở ComfyUI ở cổng 8188 hoặc nhập PNG.'}
}
function tab(on){
  ai=on;$('local').hidden=on;$('ai').hidden=!on;
  $('key').options[0].disabled=ai;$('key').value=ai?'magenta':'alpha';
  $('submit').textContent=ai?'Tạo ảnh và chạy Forge':'Xử lý bằng Forge';
  $('importTab').classList.toggle('active',!ai);$('comfyTab').classList.toggle('active',ai);
  if(on)connect();
}
$('importTab').onclick=()=>tab(false);$('comfyTab').onclick=()=>tab(true);$('retry').onclick=connect;
$('kind').onchange=()=>$('speed').hidden=$('kind').value==='0';
$('jobs').onchange=()=>load($('jobs').value).catch(e=>statusText(e.message));
$('bg').onclick=()=>$('stage').classList.toggle('light');
for(const k of ['flip','anchor'])$(k).onclick=()=>{$(k).classList.toggle('active');draw()};
$('play').onclick=()=>{
  if(timer)return stop();
  $('play').textContent='Dừng';
  timer=setInterval(()=>{index=(index+1)%data.sprites.length;draw()},1000/data.fps);
};
$('form').onsubmit=async e=>{
  e.preventDefault();$('submit').disabled=true;
  try{
    const cfg={source:ai?'ComfyUI':'PNG',key:$('key').value,cell:+$('cell').value,
      cols:ai?1:+$('cols').value,rows:ai?1:+$('rows').value,size:+$('size').value,
      fps:!ai&&+$('kind').value?+$('fps').value:0,seed:+$('seed').value};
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
    await list(result.id);statusText('Đã lưu output/'+result.id+' · QA '+data.qa.toUpperCase());
  }catch(e){statusText(e.message)}finally{$('submit').disabled=false}
};
window.onresize=draw;
list('void_r01').catch(e=>statusText(e.message));
