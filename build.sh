#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")"
APP="LightCapture.app"
SPARKLE_DIR=$(zsh Scripts/fetch-sparkle.sh)
BUILD_CACHE="${TMPDIR:-/tmp}/lightcapture-module-cache"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$BUILD_CACHE"
xcrun swiftc -O -assert-config Debug Source/Localization.swift Source/UpdateController.swift Source/SingleInstance.swift Source/EditorUI.swift Source/Canvas.swift Source/Rotation.swift Source/RecordingSetup.swift Source/CaptureProcess.swift Source/RecordingLifecycle.swift Source/Recorder.swift Source/ScrollingCapture.swift Tests/UpdateTests.swift Tests/ReliabilityTests.swift Tests/RecordingSmoke.swift Source/main.swift -o "$APP/Contents/MacOS/LightCapture" -module-cache-path "$BUILD_CACHE" -target arm64-apple-macos15.0 -framework AppKit -framework Vision -framework ScreenCaptureKit -framework AVFoundation -framework Carbon -F "$SPARKLE_DIR" -framework Sparkle -Xlinker -rpath -Xlinker @executable_path/../Frameworks
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>LightCapture</string>
<key>CFBundleIdentifier</key><string>local.lightcapture.app</string>
<key>CFBundleName</key><string>LightCapture</string>
<key>CFBundleDisplayName</key><string>LightCapture</string>
<key>CFBundleIconFile</key><string>LightCapture.icns</string>
<key>CFBundleDevelopmentRegion</key><string>en</string>
<key>CFBundleLocalizations</key><array><string>en</string><string>zh-Hans</string></array>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.6.45</string>
<key>CFBundleVersion</key><string>64</string>
<key>LSMinimumSystemVersion</key><string>15.0</string>
<key>NSHighResolutionCapable</key><true/>
<key>NSMicrophoneUsageDescription</key><string>仅在你选择麦克风录屏时采集麦克风声音，并保存在本机录屏文件中。</string>
<key>NSScreenCaptureUsageDescription</key><string>用于你主动发起的截图和录屏。</string>
</dict></plist>
PLIST
python3 - "$APP/Contents/Info.plist" <<'PYCONFIG'
import json,plistlib,sys
p=sys.argv[1];d=plistlib.load(open(p,'rb'));c=json.load(open('Config/updater.json'))
d.update(SUFeedURL=c['feedURL'],SUPublicEDKey=c['publicKey'],SUEnableAutomaticChecks=True,SUAutomaticallyUpdate=False,SUEnableSystemProfiling=False,SUVerifyUpdateBeforeExtraction=True,SURequireSignedFeed=True,SUScheduledCheckInterval=86400)
# Explicitly authorize no extra updater processes. For ad-hoc builds this also
# selects Sparkle's supported non-atomic replacement/rollback compatibility path.
# Do not copy this policy unreviewed into future Developer ID distribution builds.
d['NSUpdateSecurityPolicy']=c['adHocUpdateSecurityPolicy']
assert d['NSUpdateSecurityPolicy']=={'AllowProcesses':{}}
with open(p,'wb') as f:plistlib.dump(d,f)
PYCONFIG
mkdir -p "$APP/Contents/Frameworks"
ditto "$SPARKLE_DIR/Sparkle.framework" "$APP/Contents/Frameworks/Sparkle.framework"
cp LICENSE "$APP/Contents/Resources/LightCapture-LICENSE.txt"
cp .build/sparkle/2.10.1/LICENSE "$APP/Contents/Resources/Sparkle-LICENSE.txt"
cp -R Assets/en.lproj Assets/zh-Hans.lproj "$APP/Contents/Resources/"
cp Assets/LightCapture.icns "$APP/Contents/Resources/LightCapture.icns"
codesign --force --sign - "$APP"
echo "已构建：$PWD/$APP"
