"""Build an isolated two-version update test; never touches /Applications or a release."""
import hashlib,json,pathlib,plistlib,shutil,subprocess,sys,xml.etree.ElementTree as E
repo=pathlib.Path(__file__).resolve().parents[1];out=pathlib.Path(sys.argv[1]).resolve();port=int(sys.argv[2]) if len(sys.argv)>2 else 8894

if (out/'installed/UpdateFixture.app').exists():raise SystemExit('Use a fresh fixture directory; existing test apps are never overwritten.')
out.mkdir(parents=True,exist_ok=True);dep=pathlib.Path(subprocess.check_output(['zsh',str(repo/'Scripts/fetch-sparkle.sh')],text=True).strip());config=json.loads((repo/'Config/updater.json').read_text())
exe=out/'fixture-executable'
subprocess.run(['xcrun','swiftc',str(repo/'Tests/Fixtures/UpdateFixture.swift'),str(repo/'Tests/Fixtures/UpdateAutoDriver.swift'),'-module-cache-path',str(repo/'.build/module-cache'),'-o',str(exe),'-F',str(dep),'-framework','Sparkle','-framework','AppKit','-Xlinker','-rpath','-Xlinker','@executable_path/../Frameworks'],check=True)
def option(name,default):return sys.argv[sys.argv.index(name)+1] if name in sys.argv else default
current=option('--current-build','1');target=option('--target-build','2')
for version in [current,target]:
 parent=out/('installed' if version==current else 'staged');app=parent/'UpdateFixture.app';(app/'Contents/MacOS').mkdir(parents=True,exist_ok=True);(app/'Contents/Frameworks').mkdir(exist_ok=True)
 shutil.copy2(exe,app/'Contents/MacOS/UpdateFixture');subprocess.run(['ditto',str(dep/'Sparkle.framework'),str(app/'Contents/Frameworks/Sparkle.framework')],check=True)
 info={'CFBundleIdentifier':option('--bundle-id','local.lightcapture.updatefixture.'+hashlib.sha256(str(out).encode()).hexdigest()[:10]),'CFBundleName':'UpdateFixture','CFBundleExecutable':'UpdateFixture','CFBundlePackageType':'APPL','CFBundleVersion':version,'CFBundleShortVersionString':version+'.0','LSMinimumSystemVersion':'15.0','SUFeedURL':f'http://127.0.0.1:{port}/appcast.xml','SUPublicEDKey':config['publicKey'],'SURequireSignedFeed':True,'SUVerifyUpdateBeforeExtraction':True,'SUEnableAutomaticChecks':False,'SUAutomaticallyUpdate':False,'SUEnableSystemProfiling':False,'NSHighResolutionCapable':True,'LightCaptureAutoTest':'--automatic' in sys.argv,'LightCaptureTestInitialBuild':current,'LightCaptureInstallOnQuitTest':'--on-quit' in sys.argv,'LightCaptureCancelUpdateTest':'--cancel' in sys.argv,'NSAppTransportSecurity':{'NSAllowsLocalNetworking':True}}

 if '--without-update-policy' not in sys.argv:info['NSUpdateSecurityPolicy']=config['adHocUpdateSecurityPolicy']
 if '--old-without-update-policy' in sys.argv and version==current:info.pop('NSUpdateSecurityPolicy',None)
 if '--on-quit' in sys.argv:info.update(SUEnableAutomaticChecks=True,SUAutomaticallyUpdate=True)
 (app/'Contents/Info.plist').write_bytes(plistlib.dumps(info));subprocess.run(['codesign','--force','--sign','-',str(app)],check=True)
server=out/'server';server.mkdir(exist_ok=True);archive=server/'UpdateFixture.zip'
subprocess.run(['ditto','-c','-k','--sequesterRsrc','--keepParent',str(out/'staged/UpdateFixture.app'),str(archive)],check=True)
signature=subprocess.check_output([str(dep/'bin/sign_update'),'--account',config['keychainAccount'],'-p',str(archive)],text=True).strip()
s='http://www.andymatuschak.org/xml-namespaces/sparkle';E.register_namespace('sparkle',s)
rss=E.Element('rss',version='2.0');channel=E.SubElement(rss,'channel');E.SubElement(channel,'title').text='Generated LightCapture Update Test'
i=E.SubElement(channel,'item');E.SubElement(i,'title').text='Generated Test '+target+'.0';E.SubElement(i,'{'+s+'}version').text=target;E.SubElement(i,'{'+s+'}shortVersionString').text=target+'.0';E.SubElement(i,'{'+s+'}minimumSystemVersion').text='15.0';E.SubElement(i,'description').text='Generated fixture only. No user documents or installed LightCapture are replaced.'
E.SubElement(i,'enclosure',{'url':f'http://127.0.0.1:{port}/UpdateFixture.zip','length':str(archive.stat().st_size),'type':'application/octet-stream','{'+s+'}edSignature':signature})
E.ElementTree(rss).write(server/'appcast.xml',encoding='utf-8',xml_declaration=True)
subprocess.run([str(dep/'bin/sign_update'),'--account',config['keychainAccount'],str(server/'appcast.xml')],check=True)
print(out/'installed/UpdateFixture.app')
