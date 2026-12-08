#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")/.."
test_root=$(mktemp -d "${TMPDIR:-/tmp}/lightcapture-diskfull.XXXXXX")
volume="$test_root/volume"
mkdir -p "$volume"
hdiutil create -size 32m -fs HFS+ -volname LightCaptureIsolatedFullDisk "$test_root/disk.dmg"
hdiutil attach "$test_root/disk.dmg" -nobrowse -mountpoint "$volume"
trap 'hdiutil detach "$volume" || true' EXIT
python3 - "$volume" <<'PY'
import os,pathlib,sys
v=pathlib.Path(sys.argv[1]);assert os.path.ismount(v)
try:
 with (v/'filler.bin').open('wb') as f:
  while True:f.write(bytes(65536));f.flush();os.fsync(f.fileno())
except OSError as e:
 if e.errno!=28:raise
print('Isolated volume free bytes:',os.statvfs(v).f_bavail*os.statvfs(v).f_frsize)
PY
LIGHTCAPTURE_EXTENDED_SCENARIO=diskfull LIGHTCAPTURE_FULL_VOLUME="$volume" LIGHTCAPTURE_EXTENDED_OUTPUT="$test_root/results" LIGHTCAPTURE_EXTENDED_BUILD="$test_root/build" zsh Tests/run-extended.sh --extended-recording
echo "Evidence retained: $test_root"
