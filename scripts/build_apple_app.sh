#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
[[ "$(uname -s)" == Darwin ]] || { echo 'Apple builds require macOS.' >&2; exit 2; }
mode="${1:-}"
[[ $# -eq 1 && ( "$mode" == macos || "$mode" == ios || "$mode" == ios-simulator ) ]] || {
  echo 'Usage: build_apple_app.sh macos|ios|ios-simulator' >&2
  exit 2
}
: "${AUTH_APP_CONTEXT_KEY:?The approved client app-context build setting is required.}"
mkdir -p .cache/apple-ci dist

config="$(mktemp "$ROOT/.cache/apple-ci/.build-defines.XXXXXX")"
trap 'rm -f "$config"' EXIT
python3 - "$config" <<'PY'
import base64, datetime, json, os, pathlib, sys
version = next(
    line.split(':', 1)[1].strip()
    for line in pathlib.Path('pubspec.yaml').read_text().splitlines()
    if line.startswith('version:')
).split('+')[0]
key = os.environ['AUTH_APP_CONTEXT_KEY']
if os.environ.get('GITHUB_ACTIONS') == 'true':
    print('::add-mask::' + base64.b64encode(('AUTH_APP_CONTEXT_KEY=' + key).encode()).decode())
p = pathlib.Path(sys.argv[1])
p.chmod(0o600)
p.write_text(json.dumps({
    'AUTH_APP_CONTEXT_KEY': key,
    'ASODYA_API_URL': 'https://api.asodya.com',
    'ASODYA_AUTH_URL': 'https://auth.asodya.com',
    'ASODYA_DEVELOPMENT': False,
}))
PY

run_logged_build() {
  local kind="$1" log="$ROOT/.cache/apple-ci/$1-build.log"
  shift
  if "$@" >"$log" 2>&1; then
    printf 'Apple release build completed.\n'
    return 0
  fi
  if [[ "$kind" == ios && -d "$ROOT/.cache/apple-ci/Tasks.xcarchive/Products/Applications" ]]; then
    mkdir -p "$ROOT/dist"
    ditto -c -k --sequesterRsrc --keepParent "$ROOT/.cache/apple-ci/Tasks.xcarchive" "$ROOT/dist/tasks-ios-partial-unsigned.xcarchive.zip"
  fi
  python3 - "$log" <<'PYLOG'
import base64, os, re, sys
from pathlib import Path
text = Path(sys.argv[1]).read_text(errors='replace')
text = re.sub(r'(https://auth\.asodya\.com/[^\s\"<>?]*)(?:\?[^\s\"<>]*)', r'\1?[query omitted]', text)
key = os.environ.get('AUTH_APP_CONTEXT_KEY', '')
if key:
    for secret in [key, base64.b64encode(('AUTH_APP_CONTEXT_KEY=' + key).encode()).decode()]:
        text = text.replace(secret, '[redacted]')
lines = text.splitlines()
selected = []
pattern = re.compile(r'error[:\[]|exception|traceback|runtimeerror|failed to|undefined symbol|duplicate symbol|PhaseScriptExecution.*failed', re.I)
for index, line in enumerate(lines):
    if pattern.search(line):
        for context in lines[max(0, index - 1):min(len(lines), index + 4)]:
            if 'DART_DEFINES' not in context and context not in selected:
                selected.append(context[:1600])
print('Apple build failed; filtered native diagnostics:')
print('\n'.join(selected[-120:]) or 'No classified diagnostic found; retain the private build log for operator review.')
PYLOG
  return 1
}

case "$mode" in
  macos)
    run_logged_build macos flutter build macos --release --dart-define-from-file="$config" --verbose
    python3 "$ROOT/scripts/ensure_macos_monterey_compat.py" "$ROOT/build/macos/Build/Products/Release/Tasks.app" "$ROOT"
    codesign --force --deep --sign - --entitlements "$ROOT/macos/Runner/Release.entitlements" "$ROOT/build/macos/Build/Products/Release/Tasks.app"
    ;;
  ios-simulator)
    run_logged_build ios-simulator flutter build ios --simulator --debug --dart-define-from-file="$config" --verbose
    app="$ROOT/build/ios/iphonesimulator/Runner.app"
    [[ -d "$app" ]] || app="$ROOT/build/ios/iphonesimulator/Tasks.app"
    [[ -x "$app/Runner" || -x "$app/Tasks" ]]
    mkdir -p "$ROOT/dist"
    ditto -c -k --sequesterRsrc --keepParent "$app" "$ROOT/dist/tasks-ios-simulator-only.app.zip"
    shasum -a 256 "$ROOT/dist/tasks-ios-simulator-only.app.zip" > "$ROOT/dist/ios-simulator-SHA256SUMS"
    ;;
  ios)
    run_logged_build ios-config flutter build ios --release --config-only --no-codesign --dart-define-from-file="$config" --verbose
    archive="$ROOT/.cache/apple-ci/Tasks.xcarchive"
    run_logged_build ios xcodebuild -workspace ios/Runner.xcworkspace -scheme Runner \
      -configuration Release -destination 'generic/platform=iOS' -archivePath "$archive" \
      CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY= archive
    mkdir -p "$ROOT/dist"
    [[ -d "$archive" ]] || { echo 'Unsigned Xcode archive missing.' >&2; exit 2; }
    ditto -c -k --sequesterRsrc --keepParent "$archive" "$ROOT/dist/tasks-ios-unsigned.xcarchive.zip"
    ;;
esac
