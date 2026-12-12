"""Real signed Sparkle updates of disposable applications only; never /Applications.
Use a new output directory. No UI automation, user documents or Git writes.
"""
import functools,http.server,json,pathlib,plistlib,shutil,subprocess,sys,threading,time
repo=pathlib.Path(__file__).resolve().parents[1]
root=pathlib.Path(sys.argv[1]).resolve();root.mkdir(parents=True,exist_ok=True)
modes=[x for x in sys.argv[2:] if not x.startswith('--')] or ['valid','bootstrap','repeat','on-quit','cancel','bad-archive','bad-feed','no-update','missing-feed','downgrade']
assert all(x in ['valid','bootstrap','repeat','on-quit','cancel','bad-archive','bad-feed','no-update','missing-feed','downgrade'] for x in modes)
results=[]
def prepare(out,port,extra):
 p=subprocess.run([sys.executable,str(repo/'Tests/prepare-update-fixture.py'),str(out),str(port),'--automatic']+extra,capture_output=True,text=True)
 (out/'build.log').write_text(p.stdout+p.stderr);assert p.returncode==0,p.stderr

def host(app,out,args=()):
 log=(out/'process.log').open('a')
 p=subprocess.Popen([str(app/'Contents/MacOS/UpdateFixture'),*args],stdout=log,stderr=log)
 return p,log

def finish(p,log):
 if p.poll() is None:p.terminate()
 try:p.wait(timeout=5)
 except subprocess.TimeoutExpired:p.kill();p.wait()
 log.close()

def build_of(app):
 try:return plistlib.load((app/'Contents/Info.plist').open('rb'))['CFBundleVersion']
 except FileNotFoundError:return None # Legacy replacement may briefly move the old bundle away.

for mode in modes:
 out=root/mode;server_dir=out/'server';server_dir.mkdir(parents=True,exist_ok=True)
 class Quiet(http.server.SimpleHTTPRequestHandler):
  def log_message(self,*args):pass
 server=http.server.ThreadingHTTPServer(('127.0.0.1',0),functools.partial(Quiet,directory=str(server_dir)))
 try:
  extra=['--without-update-policy'] if '--without-update-policy' in sys.argv else []
  if mode=='on-quit':extra+=['--on-quit']
  if mode=='bootstrap':extra+=['--old-without-update-policy']
  if mode=='cancel':extra+=['--cancel']
  if mode=='downgrade':extra+=['--target-build','0']
  prepare(out,server.server_port,extra)
  feed=server_dir/'appcast.xml';archive=server_dir/'UpdateFixture.zip'
  if mode=='bad-archive':
   data=bytearray(archive.read_bytes());data[len(data)//2]^=1;archive.write_bytes(data)
  if mode=='bad-feed':feed.write_bytes(feed.read_bytes().replace(b'Generated Test 2.0',b'Generated Test X.0'))
  if mode=='no-update':feed.write_bytes((repo/'updates/appcast.xml').read_bytes())
  if mode=='missing-feed':feed.unlink()
  threading.Thread(target=server.serve_forever,daemon=True).start()
  app=out/'installed/UpdateFixture.app';marker=out/'installed/launched-version-2.txt';events=out/'installed/driver-events.txt'
  p,log=host(app,out);deadline=time.monotonic()+45;quit_without_relaunch=None
  try:
   while time.monotonic()<deadline:
    p.poll()
    trace=events.read_text() if events.exists() else ''
    if marker.exists() or 'error:' in trace or 'not-found:' in trace or ('cancelled' in trace and p.returncode is not None):break
    if mode=='on-quit' and build_of(app)=='2' and p.returncode is not None:
     time.sleep(.5);quit_without_relaunch=not marker.exists();break
    time.sleep(.1)
   version=build_of(app);trace=events.read_text() if events.exists() else ''
  finally:finish(p,log)
  rounds=[]
  if mode=='on-quit' and version=='2' and quit_without_relaunch:
   p,log=host(app,out)
   try:
    end=time.monotonic()+5
    while not marker.exists() and time.monotonic()<end:p.poll();time.sleep(.1)
   finally:finish(p,log)
  if mode in ['valid','bootstrap','repeat']:passed=version=='2' and marker.exists() and 'ready' in trace
  elif mode=='on-quit':passed=version=='2' and marker.exists() and quit_without_relaunch and 'staged-on-quit' in trace
  elif mode=='cancel':passed=version=='1' and not marker.exists() and 'cancelled' in trace and 'download' not in trace
  elif mode in ['no-update','downgrade']:passed=version=='1' and 'not-found:' in trace and 'download' not in trace
  else:passed=version=='1' and not marker.exists() and 'error:' in trace
  if mode=='repeat' and passed:
   time.sleep(1.3) # The relaunched test version exits on its own after writing its marker.
   bundle_id=plistlib.load((app/'Contents/Info.plist').open('rb'))['CFBundleIdentifier']
   second=out/'second';second.mkdir()
   prepare(second,server.server_port,extra+['--current-build','2','--target-build','3','--bundle-id',bundle_id])
   for name in ['UpdateFixture.zip','appcast.xml']:shutil.copy2(second/'server'/name,server_dir/name)
   p,log=host(app,out,['--run-update-again']);third=out/'installed/launched-version-3.txt'
   try:
    end=time.monotonic()+45
    while not third.exists() and time.monotonic()<end:p.poll();time.sleep(.1)
    passed=third.exists() and build_of(app)=='3';version=build_of(app)
    rounds=[{'installedBuild':version,'relaunchMarker':third.exists()}]
   finally:finish(p,log)
  result={'scenario':mode,'status':'PASS' if passed else 'FAIL','installedBuild':version,'relaunchMarker':marker.exists(),'events':trace,'secondUpdate':rounds}
  if mode=='on-quit':result['quitDidNotForceRelaunch']=quit_without_relaunch
  results.append(result);print(json.dumps(result),flush=True)
 finally:server.shutdown();server.server_close()
(root/'results.json').write_text(json.dumps(results,indent=2))
sys.exit(0 if all(r['status']=='PASS' for r in results) else 1)
