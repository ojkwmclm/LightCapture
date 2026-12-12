#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")/.."
version=2.10.1
sha=1a856d2a9edb8e628de88121d7be04cf0e2167f8641650b78fca00b14244cf27
dep="$PWD/.build/sparkle/$version"
if [[ ! -f "$dep/.verified-$sha" || ! -d "$dep/Sparkle.framework" || ! -x "$dep/bin/sign_update" ]]; then
  mkdir -p "$dep"
  if [[ ! -f "$dep/archive.tar.xz" ]]; then
    curl --fail --location --retry 2 --connect-timeout 15 --max-time 180 "https://github.com/sparkle-project/Sparkle/releases/download/$version/Sparkle-$version.tar.xz" -o "$dep/archive.tar.xz.part" >&2
    mv "$dep/archive.tar.xz.part" "$dep/archive.tar.xz"
  fi
  actual=$(shasum -a 256 "$dep/archive.tar.xz" | cut -d' ' -f1)
  [[ "$actual" == "$sha" ]] || { print -u2 'Sparkle checksum mismatch; remove the cached archive and retry.'; exit 1; }
  tar -xf "$dep/archive.tar.xz" -C "$dep"
  codesign --verify --deep --strict "$dep/Sparkle.framework"
  touch "$dep/.verified-$sha"
fi
print -r -- "$dep"
