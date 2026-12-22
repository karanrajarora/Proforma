// second run, after quitting: everything must still be there
const S=ms=>new Promise(r=>setTimeout(r,ms)),R={},A=(n,ok,x)=>{R[n]=(ok?'ok':'WRONG')+(x!==undefined?' '+JSON.stringify(x):'');};
for(let i=0;i<100&&!document.querySelector('.reg');i++)await S(100);
A('days kept',Object.keys(regs).sort().join()==='2026-12-19,2026-12-20',Object.keys(regs));A('stock kept',[...document.querySelectorAll('.reg td.L')].map(e=>e.innerText.trim()).join()==='25,0,7,32');
A('look kept',document.documentElement.dataset.mode==='neon');A('photo kept',(await pgs.get('2026-12-20')||'').length>50000);A('key kept',(await stockMac.status()).key===true);A('link kept',site().repo==='karanrajarora/stock');
const pic=await loadImg(await pgs.get('2026-12-20'));A('photo opens',pic.naturalWidth>600);await editDay('2026-12-20');A('edit opens',document.querySelectorAll('#rows .r').length===3);
go('stock');{const f=SY.fp;delete SY.fp;await sameLock();A('same lock code after a restart',!!f&&SY.fp===f);A('his key after a restart',await _mac('oper-get')==='github_pat_PHONEPHONEPHONE99');}await sync();A('phone upload arrives',!syncErr&&!!regs['2026-12-21']&&regs['2026-12-21'].from==='phone',syncErr||Object.keys(regs));A('its photo too',(await pgs.get('2026-12-21')||'').length>50000);A('its figures',regs['2026-12-21']&&regs['2026-12-21'].rows.length>9);A('still set up',$('[data-sync]')&&/Synced/.test($('[data-sync]').innerText));
go('stock');return JSON.stringify(R,null,1);
