#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")/.."
fixture_app="${LIGHTCAPTURE_FIXTURE_APP:-${TMPDIR:-/tmp}/LightCaptureRecordingFixture.app}"
mkdir -p "$fixture_app/Contents/MacOS" "$fixture_app/Contents/Resources"
xcrun swiftc Tests/Fixtures/RecordingFixture.swift -O -module-cache-path "${TMPDIR:-/tmp}/lightcapture-module-cache" -o "$fixture_app/Contents/MacOS/RecordingFixture" -framework AppKit
python3 - "$fixture_app" <<'PY'
import math,pathlib,plistlib,struct,sys,wave
p=pathlib.Path(sys.argv[1])
(p/'Contents/Info.plist').write_bytes(plistlib.dumps({'CFBundleExecutable':'RecordingFixture','CFBundleIdentifier':'local.lightcapture.audio1k','CFBundleName':'RecordingFixture','CFBundlePackageType':'APPL'}))
with wave.open(str(p/'Contents/Resources/tone.wav'),'wb') as w:
 w.setparams((1,2,48000,0,'NONE','not compressed'))
 w.writeframes(b''.join(struct.pack('<h',int(2000*math.sin(2*math.pi*1000*i/48000))) for i in range(48000*2)))
PY
codesign --force --sign - "$fixture_app"
echo "$fixture_app"
