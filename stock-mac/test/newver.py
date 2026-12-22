# stands in for GitHub's release page: first a damaged version, then a good one (999), then one that does not work (1000)
import http.server,hashlib,json,re,os,threading,subprocess,sys
if len(sys.argv)<2:
    subprocess.Popen([sys.executable,__file__,'serve'],stdout=subprocess.DEVNULL,stderr=open('newver.log','w'),start_new_session=True)
    import time,urllib.request
    for i in range(40):
        try:urllib.request.urlopen('http://127.0.0.1:8097/releases/tags/stock-register-live',timeout=2);print('update server is up');sys.exit()
        except OSError:time.sleep(.5)
    print(open('newver.log').read());sys.exit(1)
h=open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'index.test.html'),encoding='utf-8').read();V=lambda n:re.sub(r'<meta name="ver" content="\d+">',f'<meta name="ver" content="{n}">',h,count=1).encode()
P={998:V(998),999:V(999),1000:b'<!DOCTYPE html><html><head><meta name="ver" content="1000"></head><body>'+b'<p>broken</p>'*12000};sha={n:hashlib.sha256(b).hexdigest() for n,b in P.items()};sha[998]='0'*64;S={'at':998}
class H(http.server.BaseHTTPRequestHandler):
    def log_message(s,*a):pass
    def do_GET(s):
        if s.path.endswith('/releases/tags/stock-register-live'):
            n=S['at'];b=json.dumps({'body':json.dumps({'v':n,'shell':2,'sha256':sha[n],'notes':'Test'}),'assets':[{'name':f'app-{n}.html','browser_download_url':f'http://127.0.0.1:8097/dl/{n}'}]}).encode()
        elif s.path.startswith('/dl/'):n=int(s.path[4:]);b=P[n];S['at']=min(1000,n+1)
        else:s.send_response(404);s.end_headers();return
        s.send_response(200);s.send_header('Content-Length',str(len(b)));s.end_headers();s.wfile.write(b)
http.server.ThreadingHTTPServer(('127.0.0.1',8097),H).serve_forever()
