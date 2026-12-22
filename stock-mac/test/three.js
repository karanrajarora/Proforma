// an upgrade: days from the version before are copied aside first, and can be brought back
const S=ms=>new Promise(r=>setTimeout(r,ms)),R={},A=(n,ok,x)=>{R[n]=(ok?'ok':'WRONG')+(x!==undefined?' '+JSON.stringify(x):'');};
for(let i=0;i<100&&!document.querySelector('.reg');i++)await S(100);A('old days open',!!regs['2026-12-18'],Object.keys(regs));A('restore point made',await _mac('point-has'));
const r=JSON.parse(JSON.stringify(regs['2026-12-18']));r.rows[0].left=999;await saveReg(r);await saveReg({...r,date:'2026-12-19'});A('changed since',regs['2026-12-18'].rows[0].left===999);A('goes back',await _mac('point-use'));
const d=await allOf('regs');A('days as before',Object.keys(d).join()==='2026-12-18'&&d['2026-12-18'].rows[0].left===5,Object.keys(d));return JSON.stringify(R,null,1);
