const test=require('node:test'), assert=require('node:assert/strict'), crypto=require('node:crypto');
const M=require('../source/model.js');
const BASE={key:'demo/vi',head:'a'.repeat(40),digest:'b'.repeat(64),nodes:[{id:1,p:-1,r:[100,200,400,300],type:'HBoxContainer',gap:8},{id:2,p:1,r:[110,210,100,40],text:'Cơ bản',family:'Open Sans SemiBold',font:18},{id:3,p:1,r:[218,210,100,40],text:'Đầm lầy',family:'Open Sans SemiBold',font:18},{id:4,p:3,r:[220,224,30,20],type:'Control'}]};
const S=M.deepFreeze(structuredClone(BASE));
test('valid edits and geometry inheritance preserve source',()=>{
 let d=M.newDraft(S);d=M.patch(S,d,1,{r:[120,210,400,300],gap:12});d=M.patch(S,d,3,{r:[225,215,100,40],text:'Đầm lầy hoang',font:22,family:'Noto Sans'});const v=M.layout(S,d);
 assert.deepEqual(v[0].r,[120,210,400,300]);assert.deepEqual(v[1].r,[130,220,100,40]);assert.deepEqual(v[2].r,[249,225,100,40]);assert.deepEqual(v[3].r,[251,239,30,20]);assert.equal(v[2].text,'Đầm lầy hoang');assert.deepEqual(S,BASE);assert.deepEqual(M.layout(S,M.resetLayer(S,d,3))[2].r,[242,220,100,40]);assert.deepEqual(M.newDraft(S).changes,[]);
});
test('invalid fields rejected, unknown font / id / non-finite / unsupported gap',()=>{
 const d=M.newDraft(S);
 for(const [id,p] of [[2,{font:NaN}],[2,{font:0}],[2,{family:'url(evil)'}],[2,{gap:20}],[1,{text:'bad'}],[99,{r:[1,1,1,1]}],[2,{r:[1,1,-1,1]}],[2,{script:'<script>'}],[2,{r:[0,0,9999,1]}]])assert.throws(()=>M.patch(S,d,id,p));
});
test('source compare and reset remove no-op patch; annotation separation',()=>{
 let d=M.patch(S,M.newDraft(S),2,{text:'Cơ bản'});assert.equal(d.changes.length,0);
 d=M.annotate(S,d,{nodeId:2,severity:'P2',note:'Thử focus'});assert.equal(d.annotations.length,1);assert.equal(d.changes.length,0);assert.throws(()=>M.annotate(S,d,{severity:'BAD',note:'invalid',nodeId:null}));
});
test('draft export checksum and import rejects tampering and another baseline',async()=>{
 let d=M.patch(S,M.newDraft(S),2,{text:'A <script>literal</script>'});
 let e=await M.exportDraft(S,d);
 let sum=crypto.createHash('sha256').update(M.canonical(d)).digest('hex');
 assert.equal(e.sha256,sum);assert.deepEqual(await M.importDraft(S,JSON.stringify(e)),d);
 let corrupt=structuredClone(e);corrupt.changes[0].patch.text='tampered';await assert.rejects(()=>M.importDraft(S,JSON.stringify(corrupt)));
 let other=structuredClone(S);other.digest='c'.repeat(64);await assert.rejects(()=>M.importDraft(other,JSON.stringify(e)));
 await assert.rejects(()=>M.importDraft(S,'{}'));
});
test('known SHA256 vectors, deterministic sorted key checksum',async()=>{
 for(const s of ['','abc','Tiếng Việt 🚀', 'x'.repeat(1000)])assert.equal(M.sha256(s),crypto.createHash('sha256').update(s).digest('hex'));
 assert.equal(M.canonical({z:1,a:[{b:2,a:3}]}),'{"a":[{"a":3,"b":2}],"z":1}');
});
