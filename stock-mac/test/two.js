// second run, after quitting: everything must still be there
const S=ms=>new Promise(r=>setTimeout(r,ms)),R={},A=(n,ok,x)=>{R[n]=(ok?'ok':'WRONG')+(x!==undefined?' '+JSON.stringify(x):'');};
for(let i=0;i<100&&!document.querySelector('.reg');i++)await S(100);
A('days kept',Object.keys(regs).sort().join()==='2026-12-19,2026-12-20',Object.keys(regs));A('stock kept',[...document.querySelectorAll('.reg td.L')].map(e=>e.innerText.trim()).join()==='25,0,7,32');
A('look kept',document.documentElement.dataset.mode==='neon');A('photo kept',(await pgs.get('2026-12-20')||'').length>50000);A('key kept',(await stockMac.status()).key===true);A('link kept',site().repo==='karanrajarora/stock');
go('stock');await editDay('2026-12-20');A('edit shows the photo',document.querySelectorAll('#rows .strip').length>0||cur.img!=null);
go('stock');return JSON.stringify(R,null,1);
