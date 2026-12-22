# the operator's page in Safari (the engine every iPhone uses), against the stand-in for GitHub
import json,sys,time,base64,urllib.request,subprocess,os
box=sys.argv[1];d=os.path.dirname(os.path.abspath(__file__));W='http://127.0.0.1:4455';M='http://127.0.0.1:8098'
def go(m,p,b=None):
    r=urllib.request.Request(W+p,method=m,data=json.dumps(b).encode() if b is not None else None,headers={'Content-Type':'application/json'});return json.loads(urllib.request.urlopen(r,timeout=120).read())['value']
P=subprocess.Popen(['safaridriver','-p','4455']);time.sleep(3)
s='/session/'+go('POST','/session',{'capabilities':{'alwaysMatch':{'browserName':'safari'}}})['sessionId'];js=lambda c:go('POST',s+'/execute/sync',{'script':c,'args':[]})
def wait(c,t=90):
    e=time.time()+t
    while time.time()<e:
        if js('return '+c):return
        time.sleep(.5)
    print('WRONG waited for',c,'|',js("return document.querySelector('main').innerText+' / '+document.querySelector('dialog').innerText"));sys.exit(1)
try:
    go('POST',s+'/url',{'url':f'{M}/site/upload/?api=1#r=karanrajarora/stock&k=github_pat_PHONEPHONEPHONE99&s={box}'})
    wait("!!document.querySelector('[data-cam]')");print('opens:',js("return document.querySelector('.day').innerText").replace(chr(10),' '))
    b=base64.b64encode(open(d+'/big.jpg','rb').read()).decode();t=time.time()
    js(f"const u=Uint8Array.from(atob('{b}'),c=>c.charCodeAt(0)),x=new DataTransfer();x.items.add(new File([u],'page.jpg',{{type:'image/jpeg'}}));const i=document.querySelector('#gal');i.files=x.files;i.dispatchEvent(new Event('change',{{bubbles:true}}));return 1")
    wait("!!document.querySelector('[data-send],[data-ddok]')");
    if js("return !!document.querySelector('[data-ddok]')"):js("document.querySelector('[data-dd]').value='21/12/26';document.querySelector('[data-ddok]').click();return 1");wait("!!document.querySelector('[data-send]')")
    print('read in',round(time.time()-t,1),'s, lines',js("return document.querySelectorAll('.reg tbody tr:not(.tot)').length"),js("return document.querySelector('.day').innerText"))
    js("document.querySelector('[data-chg]').click();document.querySelector('#odate').value='21/12/26';document.querySelector('[data-chggo]').click();return 1");time.sleep(1);js("document.querySelector('[data-send]').click();return 1");wait("!!document.querySelector('.ok2')",30)
    print('RESULT',js("return document.querySelector('.ok2').innerText").replace(chr(10),' '))
finally:
    try:go('DELETE',s)
    except Exception:pass
    P.kill()
