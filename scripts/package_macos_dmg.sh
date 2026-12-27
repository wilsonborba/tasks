#!/usr/bin/env bash
# Build a read-only drag-install disk image from a verified universal macOS app bundle.
set -euo pipefail
[[ "$(uname -s)" == Darwin && $# -eq 2 ]] || {
  echo 'Usage on macOS: package_macos_dmg.sh Tasks.app output.dmg' >&2
  exit 2
}
app="$1"
output="$2"
[[ -d "$app" && ! -L "$app" && "$output" == *.dmg && ! -d "$output" ]]
plist="$app/Contents/Info.plist"
[[ "$(plutil -extract CFBundleIdentifier raw "$plist")" == com.asodya.tasks ]]
[[ "$(plutil -extract CFBundleExecutable raw "$plist")" == Tasks ]]
codesign --verify --deep --strict "$app"

mkdir -p "$(dirname "$output")"
stage="$(mktemp -d "$(dirname "$output")/.tasks-image.XXXXXXXX")"
mount="$stage/mounted"
attached=false
cleanup() {
  if [[ "$attached" == true ]]; then
    hdiutil detach "$mount" || { echo "Could not detach $mount" >&2; return 1; }
  fi
  rm -rf "$stage"
}
trap cleanup EXIT
mkdir "$stage/contents" "$mount"
ditto "$app" "$stage/contents/Tasks.app"
ln -s /Applications "$stage/contents/Applications"
hdiutil create -quiet -volname Tasks -format UDZO -fs HFS+ \
  -srcfolder "$stage/contents" "$stage/image.dmg"
hdiutil verify -quiet "$stage/image.dmg"
hdiutil attach -quiet -readonly -nobrowse -noautoopen -mountpoint "$mount" "$stage/image.dmg"
attached=true

installed="$mount/Tasks.app"
[[ "$(readlink "$mount/Applications")" == /Applications ]]
[[ -x "$installed/Contents/MacOS/Tasks" ]]
lipo "$installed/Contents/MacOS/Tasks" -verify_arch x86_64 arm64
codesign --verify --deep --strict "$installed"

python3 - "$app" "$installed" <<'PY'
import filecmp
import os
from pathlib import Path
import sys

source, mounted = map(Path, sys.argv[1:])

def members(root):
    return {entry.relative_to(root) for entry in root.rglob('*')}

paths = members(source)
if paths != members(mounted):
    raise SystemExit("Disk image changed bundle membership")
for path in paths:
    left, right = source / path, mounted / path
    if left.is_symlink() or right.is_symlink():
        same = left.is_symlink() and right.is_symlink() and os.readlink(left) == os.readlink(right)
    elif left.is_dir():
        same = right.is_dir()
    else:
        same = left.is_file() and right.is_file() and filecmp.cmp(left, right, shallow=False)
    if not same:
        raise SystemExit(f"Disk image changed {path}")
print(f"Verified {len(paths)} bundle entries in the mounted disk image")
PY

hdiutil detach -quiet "$mount"
attached=false
mv -f "$stage/image.dmg" "$output"
shasum -a 256 "$output"
