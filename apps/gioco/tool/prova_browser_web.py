from playwright.sync_api import sync_playwright
import json
import shutil
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from threading import Thread
from pathlib import Path
from urllib.parse import urlparse
root = Path('build/web').resolve()
class Preview(SimpleHTTPRequestHandler):
 def translate_path(self, path):
  return super().translate_path(path.removeprefix('/app'))
 def log_message(self, *args): pass

server = ThreadingHTTPServer(('127.0.0.1', 0), partial(Preview, directory=str(root)))
Thread(target=server.serve_forever, daemon=True).start()
with sync_playwright() as p:
 b=p.chromium.launch(executable_path=shutil.which('google-chrome'),args=['--enable-unsafe-swiftshader'])
 for admin in (False,True):
  c=b.new_context(viewport={'width':414,'height':896},service_workers='block')
  account={'nick':'Fixture','token':'fixture','codice':'fixture','admin':admin}
  c.add_init_script("localStorage.setItem('flutter.affinity-intro','true'); localStorage.setItem('flutter.affinity-tutorial','true'); localStorage.setItem('flutter.affinity-account-v1',"+json.dumps(json.dumps(json.dumps(account)))+");")
  calls=[]
  def route(r):
   u=urlparse(r.request.url)
   if '/api/' in u.path:
    calls.append((r.request.method,u.path))
    d={}
    if u.path.endswith('/enigmi'):d={'enigmi':[]}
    if u.path.endswith('/casi'):d={'casi':[]}
    if u.path.endswith('/io'):return r.fulfill(status=503,body='{}')
    return r.fulfill(status=403 if '/gestione/' in u.path and not admin else 200,json=d)
   if u.hostname=='127.0.0.1':return r.continue_()
   if u.hostname == 'www.gstatic.com' and u.path.startswith('/flutter-canvaskit/'):
    path=root/'canvaskit'/('chromium' if '/chromium/' in u.path else '')/Path(u.path).name
    if path.is_file():return r.fulfill(path=path,headers={'access-control-allow-origin':'*','content-type':'application/wasm' if path.suffix=='.wasm' else 'application/javascript'})
   return r.abort()
  c.route('**/*',route)
  page=c.new_page()
  page.on('pageerror',lambda e:print('pageerror',str(e)[:350],flush=True))
  page.goto(f'http://127.0.0.1:{server.server_port}/app/')
  sem=page.locator('flt-semantics-placeholder')
  sem.wait_for(state='attached',timeout=45000)
  sem.dispatch_event('click')
  menu=page.get_by_role('button',name='Menu',exact=False)
  try:
   menu.wait_for(timeout=60000)
  except Exception:
   print(page.locator('body').aria_snapshot()[:3500], flush=True)
   raise
  menu.click()
  print('Menu', page.locator('body').aria_snapshot()[:1800], flush=True)
  page.get_by_label('Profilo',exact=True).or_(page.get_by_text('Profilo',exact=True)).first.wait_for()
  accesso=page.get_by_label('Admin', exact=True).or_(page.get_by_text('Admin',exact=True)).first
  if admin:
   accesso.click()
   page.get_by_label('Centro di controllo', exact=False).or_(page.get_by_text('Centro di controllo', exact=False)).first.wait_for()
  else:
   assert accesso.count()==0
  print('Home e menu verificati. Ruolo amministratore:', admin, flush=True)


  c.close()
