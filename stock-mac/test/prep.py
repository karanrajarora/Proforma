# makes the test copy of the page and the two runnable scripts
import base64,json,os
d=os.path.dirname(os.path.abspath(__file__));r=lambda f:open(os.path.join(d,f)).read()
h=open(os.path.join(d,os.environ.get('PAGE','../index.html'))).read();x='let line=[],pumping=false;';assert h.count(x) in(1,2)
open(os.path.join(d,'index.test.html'),'w').write((x+'window.__e=s=>eval(s);').join(h.rsplit(x,1)))
U=lambda f:'data:image/'+('png' if f.endswith('png') else 'jpeg')+';base64,'+base64.b64encode(open(os.path.join(d,f),'rb').read()).decode()
E=json.loads(r('expected.json'));one=r('one.js').replace('/*EXPECTED*/',json.dumps(E)).replace('/*PICS*/',json.dumps({f:U(f) for f in E}))
for n,s in(('one',one),('two',r('two.js')),('three',r('three.js')),('four',r('four.js'))):open(os.path.join(d,n+'.run.js'),'w').write('while(!window.__e)await new Promise(r=>setTimeout(r,50));return await __e('+json.dumps('(async()=>{'+s+'})()')+');')
