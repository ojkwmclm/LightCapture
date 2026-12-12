#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")/.."
sparkle_dir=$(zsh Scripts/fetch-sparkle.sh)
validation_dir="${LIGHTCAPTURE_EXTENDED_BUILD:-${TMPDIR:-/tmp}/LightCapture-extended-build}"
mkdir -p "$validation_dir/module-cache"
python3 - "$validation_dir/main.swift" <<'PY'
from pathlib import Path
import sys
s=Path('Source/main.swift').read_text()
entry='''
if let i=CommandLine.arguments.firstIndex(of:"--extended-lock-holder") {
    let lock=try! InstanceLock(path:CommandLine.arguments[i+1]);print("HELD");fflush(stdout)
    withExtendedLifetime(lock){RunLoop.main.run()}
}
if CommandLine.arguments.contains("--extended-units") || CommandLine.arguments.contains("--extended-app") || CommandLine.arguments.contains("--extended-recording") {
    let testApplication=NSApplication.shared
    Task { @MainActor in
        do {
            if CommandLine.arguments.contains("--extended-recording") {try await extendedRecordingTests()}
            else {
                let checks=try await (CommandLine.arguments.contains("--extended-app") ? extendedAppTests():extendedUnitTests())
                let result:[String:Any]=["status":checks.contains(where:{$0.hasPrefix("FAIL")}) ? "FAIL":"PASS","checks":checks]
                let data=try JSONSerialization.data(withJSONObject:result,options:[.prettyPrinted,.sortedKeys]);print(String(decoding:data,as:UTF8.self))
            }
            exit(0)
        }catch{fputs("Extended tests failed: \\(error)\\n",stderr);exit(1)}
    }
    testApplication.run()
}
'''
s=s.replace('if CommandLine.arguments.contains("--permission-diagnostics") {',entry+'\nif CommandLine.arguments.contains("--permission-diagnostics") {')
Path(sys.argv[1]).write_text(s)
PY
sources=(Source/*.swift)
sources=("${(@)sources:#Source/main.swift}")
xcrun swiftc -O -whole-module-optimization -assert-config Debug "${sources[@]}" Tests/UpdateTests.swift Tests/ReliabilityTests.swift Tests/RecordingSmoke.swift Tests/ExtendedRecordingTests.swift Tests/ExtendedUnitTests.swift Tests/ExtendedAppTests.swift "$validation_dir/main.swift" -o "$validation_dir/LightCaptureValidation" -module-cache-path "$validation_dir/module-cache" -target arm64-apple-macos15.0 -framework AppKit -framework Vision -framework ScreenCaptureKit -framework AVFoundation -framework Carbon -framework PDFKit -F "$sparkle_dir" -framework Sparkle -Xlinker -rpath -Xlinker "$sparkle_dir"
exec "$validation_dir/LightCaptureValidation" "${@}"
