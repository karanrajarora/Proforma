// first run: read a page, save, change settings, publish to a stand-in for GitHub
const S=ms=>new Promise(r=>setTimeout(r,ms)),until=async(f,ms=30000)=>{const t=Date.now();while(Date.now()-t<ms){try{const v=await f();if(v)return v;}catch(e){}await S(100);}throw Error('waited too long for '+f+' | dialog: '+(dlg.open?dlg.innerText:'-')+' | page: '+main.innerText.slice(0,160)+' | '+JSON.stringify(R));},R={},A=(n,ok,x)=>{R[n]=(ok?'ok':'WRONG')+(x!==undefined?' '+JSON.stringify(x):'');};
window.onerror=m=>{R.pageError=String(m);};
await until(()=>$('#drop'));A('opens',$('h1').innerText==='Stock available');
const want=/*EXPECTED*/,pics=/*PICS*/;
for(const f in pics){const im=await loadImg(pics[f]),px=toPixels(im,1600),t0=performance.now(),o=await runOcr(px.img,null,'2026-12-21',null,null),sec=Math.round(performance.now()-t0)/1000,got=o.r.rows.map(x=>[x.name.gsm,x.name.dia,x.name.len,x.name.colour,...x.v]),n=want[f].flat().length,same=JSON.stringify(got)===JSON.stringify(want[f]),bad=want[f].flatMap((r,i)=>r.map((v,k)=>got[i]&&got[i][k]===v?null:[i,k,v,got[i]&&got[i][k]]).filter(Boolean));
  if(f!=='big.jpg')A(f+' reads the same as Chrome',same,bad.length?bad:sec+' s');else R['photo '+f]=`${n-bad.length} of ${n} the same, ${sec} s`+(bad.length?' '+JSON.stringify(bad):'');
}
A('worker',!!W);const u=pics['big.jpg'];
// the whole path a person takes: choose a file, give the date, save
const bin=Uint8Array.from(atob(u.split(',')[1]),c=>c.charCodeAt(0)),f=new File([bin],'page.jpg',{type:'image/jpeg'}),dt=new DataTransfer();dt.items.add(f);$('#file').files=dt.files;$('#file').dispatchEvent(new Event('change',{bubbles:true}));
await until(()=>$('[data-dd]')||$('#adate')||Object.keys(regs).length||dlg.open,150000);if($('[data-dd]')){$('[data-dd]').value='20/12/26';$('[data-ddok]').click();}await until(()=>Object.keys(regs).length&&!busy);await S(500);{const d=Object.keys(regs)[0];R.savedAs=d;if(d!=='2026-12-20'){moveAsk(d);$('#mdate').value='20/12/26';$('[data-movego]').click();await until(()=>regs['2026-12-20']&&!regs[d]);}}
await S(800);A('saved from a photo',!!regs['2026-12-20']&&have.has('2026-12-20'));
// made-up figures for the rest
const p=(gsm,dia,colour,len=null)=>({gsm,dia,len,wrap:null,colour}),row=(p,o,m,x)=>({p,open:o,made:m,out:x,left:o+m-x,mark:null,fix:[0,0,0,0],rd:null,nm:0});
await dayOff('2026-12-20',false);await saveReg({date:'2026-12-19',people:'3',totals:[9,4],rows:[row(p(240,8,'Mix'),20,5,4),row(p(240,8,'White'),10,4,0)],prod:[],slit:{gsm:60,kg:300},savedAt:new Date().toISOString(),audit:[]});
await undel();const st=regs['2026-12-20'];st.rows=[row(p(240,8,'Mix'),21,10,6),row(p(240,8,'White'),14,0,14),row(p(300,10,'White'),7,0,0)];await saveReg(st);go('stock');
A('table',[...document.querySelectorAll('.reg td.L')].map(e=>e.innerText.trim()).join()==='25,0,7,32',[...document.querySelectorAll('.reg td.L')].map(e=>e.innerText.trim()));
for(const v of['cal','avg','stock']){$(`nav [data-v=${v}]`).click();await S(150);}A('pages',!$('.pageError'));
$('[data-fold]').click();A('side menu',document.documentElement.classList.contains('slim'));$('[data-fold]').click();
$('nav [data-set]').click();$('[data-mode=neon]').click();$('dialog [data-x]').click();
await fileOut('Stock test.png',new Blob([new Uint8Array([1,2,3,4])]),'image/png');copyTxt();await until(()=>/copied/.test($('#toast').textContent));A('copy',true);
A('window is offline',await fetch('https://api.github.com').then(()=>false,()=>true));A('window is offline too',await fetch('http://127.0.0.1:8098/_state').then(()=>false,()=>true));
// publish: wrong key, right key, again, and never over another site
window.__fast=300;$('[data-pub]').click();await until(()=>$('#pkey'));$('#prepo').value='karanrajarora/stock';$('#pkey').value='github_pat_WRONGWRONGWRONG99';$('[data-pubsave]').click();await until(()=>$('[data-pubgo]'));$('[data-pubgo]').click();
R.wrongKey=await until(()=>/Not published/.test(dlg.innerText)&&$('dialog p').innerText);$('[data-pubset]').click();await until(()=>$('#pkey'));$('#pkey').value='github_pat_TESTTESTTESTTEST1234';$('[data-pubsave]').click();await until(()=>$('[data-pubgo]'));$('[data-pubgo]').click();
await until(()=>/^Published/.test(dlg.innerText));A('publish',true,site().url);A('page address read back',await stockMac.live(window.__live||'http://127.0.0.1:8098/site/',publish.d.text));
A('key stays out of the page',JSON.stringify(await stockMac.status())==='{"key":true}');
$('dialog [data-x]').click();
// the operator's phone: lock, sync, and what the phone page needs
A('locks and opens',await _mac('open',await _mac('seal','नमस्ते 1″'))==='नमस्ते 1″');SY.on=true;await saveSy();await sync();A('sync',!syncErr,syncErr);A('sync knows both days',Object.keys(SY.seen).sort().join()==='2026-12-19,2026-12-20');A('nothing deleted by itself',Object.keys(regs).length===2);R.boxKey=await _mac('box-key');A('box key',/^[\w-]{43}$/.test(R.boxKey));
A('other addresses refused',await _mac('gh','GET','/user','').then(()=>false,()=>true)&&await _mac('gh','DELETE','/repos/karanrajarora/stock','').then(()=>false,()=>true)&&await _mac('gh','DELETE','/repos/karanrajarora/stock/contents/stock.txt','').then(()=>false,()=>true));
await stockMac.setKey('github_pat_TESTTESTTESTTEST1234');A('lock code stays after the GitHub key changes',await _mac('box-key')===R.boxKey);A('his key is kept',await _mac('oper-set','github_pat_PHONEPHONEPHONE99')&&await _mac('oper-get')==='github_pat_PHONEPHONEPHONE99');
return JSON.stringify(R,null,1);
