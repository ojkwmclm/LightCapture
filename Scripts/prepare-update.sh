#!/bin/zsh
# Prepare reviewable signed release assets; never uploads or changes Git refs.
set -euo pipefail
cd "$(dirname "$0")/.."
app="${1:-LightCapture.app}"
dep=$(zsh Scripts/fetch-sparkle.sh)
account=$(python3 -c 'import json;print(json.load(open("Config/updater.json"))["keychainAccount"])')
expected=$(python3 -c 'import json;print(json.load(open("Config/updater.json"))["publicKey"])')
actual=$("$dep/bin/generate_keys" --account "$account" -p)
[[ "$actual" == "$expected" ]] || { print -u2 'The signing key does not match Config/updater.json.'; exit 1; }
codesign --verify --deep --strict "$app"
version=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$app/Contents/Info.plist")
build=$(/usr/libexec/PlistBuddy -c 'Print CFBundleVersion' "$app/Contents/Info.plist")
[[ "$version" =~ '^[0-9]+(\.[0-9]+)*$' && "$build" =~ '^[0-9]+$' ]] || { print -u2 'Invalid release version.'; exit 1; }
out="$PWD/.build/release/$version"
mkdir -p "$out"
archive="$out/LightCapture-v$version-macOS-arm64.zip"
ditto -c -k --sequesterRsrc --keepParent "$app" "$archive"
"$dep/bin/sign_update" --account "$account" -p "$archive" > "$out/archive-signature.txt"
python3 - "$archive" "$out" "$version" "$build" "$app" <<'PY'
import datetime,email.utils,json,pathlib,plistlib,sys,xml.etree.ElementTree as E
archive,out,version,build,app=map(str,sys.argv[1:]);out=pathlib.Path(out)
s='http://www.andymatuschak.org/xml-namespaces/sparkle';E.register_namespace('sparkle',s)
info=plistlib.load(open(pathlib.Path(app)/'Contents/Info.plist','rb'));config=json.load(open('Config/updater.json'))
assert info['SUPublicEDKey']==config['publicKey'] and info['CFBundleIdentifier']=='local.lightcapture.app'
assert info.get('NSUpdateSecurityPolicy')==config['adHocUpdateSecurityPolicy']=={'AllowProcesses':{}}, 'Missing tested ad-hoc update compatibility policy'
rss=E.Element('rss',version='2.0');channel=E.SubElement(rss,'channel');E.SubElement(channel,'title').text='LightCapture Updates';E.SubElement(channel,'link').text='https://github.com/ojkwmclm/LightCapture/releases';E.SubElement(channel,'description').text='Signed stable updates for LightCapture.'
i=E.SubElement(channel,'item');E.SubElement(i,'title').text='LightCapture '+version
E.SubElement(i,'pubDate').text=email.utils.format_datetime(datetime.datetime.now(datetime.timezone.utc))
E.SubElement(i,'{'+s+'}version').text=build;E.SubElement(i,'{'+s+'}shortVersionString').text=version
E.SubElement(i,'{'+s+'}minimumSystemVersion').text=info['LSMinimumSystemVersion']
E.SubElement(i,'description').text='LightCapture '+version+' — 更新说明 / Release notes: https://github.com/ojkwmclm/LightCapture/releases/tag/v'+version
E.SubElement(i,'enclosure',{'url':'https://github.com/ojkwmclm/LightCapture/releases/download/v'+version+'/'+pathlib.Path(archive).name,'length':str(pathlib.Path(archive).stat().st_size),'type':'application/octet-stream','{'+s+'}edSignature':(out/'archive-signature.txt').read_text().strip()})
E.indent(rss);E.ElementTree(rss).write(out/'appcast.xml',encoding='utf-8',xml_declaration=True)
PY
"$dep/bin/sign_update" --account "$account" "$out/appcast.xml" >/dev/null
"$dep/bin/sign_update" --account "$account" --verify "$out/appcast.xml"
(cd "$out"; shasum -a 256 "${archive:t}" > SHA256SUMS)
print -r -- "Prepared (not published): $out"
