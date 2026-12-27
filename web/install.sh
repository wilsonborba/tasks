#!/usr/bin/env bash
set -euo pipefail

fail() {
  printf 'Tasks installer: %s\n' "$*" >&2
  exit 1
}

readonly install_root="$HOME/.local/opt/asodya-tasks"
readonly bin_link="$HOME/.local/bin/tasks"
readonly desktop_dir="$HOME/.local/share/applications"
readonly desktop_file="$desktop_dir/asodya-tasks.desktop"
readonly icon_dir="$HOME/.local/share/icons/hicolor/192x192/apps"
readonly icon_file="$icon_dir/asodya-tasks.png"
readonly api_base='https://api.asodya.com/apps/tasks/v1'
readonly web_icon_url='https://tasks.asodya.com/icons/Icon-192.png'

uninstall_tasks() {
  rm -rf -- "$install_root"
  rm -f -- "$bin_link" "$desktop_file" "$icon_file"
  if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "$desktop_dir" >/dev/null 2>&1 || true
  fi
  printf 'Tasks has been uninstalled from %s.\n' "$HOME/.local"
}

if [[ $# -eq 1 && "${1:-}" == '--uninstall' ]]; then
  uninstall_tasks
  exit 0
fi

[[ $# -eq 0 ]] || fail 'Usage: install.sh [--uninstall]'
[[ ${EUID:-$(id -u)} -ne 0 ]] || fail 'Run as your ordinary desktop user, without sudo.'
[[ $(uname -s) == Linux && ( $(uname -m) == x86_64 || $(uname -m) == amd64 ) ]] || \
  fail 'This installer supports 64-bit x86 Linux. Use the website for other platforms.'

for dependency in curl python3 tar; do
  command -v "$dependency" >/dev/null 2>&1 || fail "$dependency is required."
done

umask 022
cache_base="${XDG_CACHE_HOME:-$HOME/.cache}/tasks/install"
mkdir -p "$cache_base"
install_work="$(mktemp -d "$cache_base/.download.XXXXXX")"
trap 'rm -rf -- "$install_work"' EXIT

curl --fail --silent --show-error --proto '=https' --proto-redir '=https' \
  --connect-timeout 20 --max-time 60 --max-filesize 65536 \
  --header 'Cache-Control: no-cache' --output "$install_work/metadata.json" \
  "$api_base/downloads/linux-x64" \
  || fail 'No active Linux release could be read from api.asodya.com. Try again later.'

python3 - "$install_work" <<'PY'
import json
import pathlib
import re
import sys

root = pathlib.Path(sys.argv[1])
raw = (root / 'metadata.json').read_bytes()
if len(raw) > 65536:
    raise SystemExit('Release metadata is too large.')

payload = json.loads(raw)
data = payload.get('data', payload) if isinstance(payload, dict) else None
if isinstance(data, dict) and 'linux-x64' in data and isinstance(data['linux-x64'], dict):
    data = data['linux-x64']
if not isinstance(data, dict):
    raise SystemExit('Invalid release metadata.')
if data.get('available') is not True:
    raise SystemExit('Tasks Linux release is not currently available.')

version = data.get('version')
size = data.get('size_bytes')
digest = data.get('sha256')
filename = data.get('filename')
dl_ref = data.get('download_path') or data.get('download_url')

if not isinstance(version, str) or not re.fullmatch(
    r'[0-9]+\.[0-9]+\.[0-9]+(?:[-+][A-Za-z0-9.-]+)?', version
):
    raise SystemExit('Invalid release version.')
if type(size) is not int or not 0 < size <= 512 * 1024 * 1024:
    raise SystemExit('Invalid release size.')
if not isinstance(digest, str) or not re.fullmatch(r'[a-fA-F0-9]{64}', digest):
    raise SystemExit('Invalid release checksum.')
if not isinstance(filename, str) or not filename.startswith('tasks-') or not filename.endswith('.tar.gz'):
    raise SystemExit('Unexpected release filename.')
if dl_ref not in {'/downloads/linux-x64/tar.gz', '/apps/tasks/v1/downloads/linux-x64/tar.gz'}:
    raise SystemExit('Unexpected release download path.')

(root / 'size').write_text(str(size))
(root / 'version').write_text(version)
PY

release_size="$(cat "$install_work/size")"
release_version="$(cat "$install_work/version")"

curl --fail --silent --show-error --proto '=https' --proto-redir '=https' \
  --connect-timeout 20 --max-time 900 --max-filesize "$release_size" \
  --output "$install_work/release.tar.gz" "$api_base/downloads/linux-x64/tar.gz" \
  || fail 'The Linux archive could not be downloaded completely.'

python3 - "$install_work" <<'PY'
import hashlib
import json
import pathlib
import shutil
import sys
import tarfile

root = pathlib.Path(sys.argv[1])
payload = json.loads((root / 'metadata.json').read_text())
data = payload.get('data', payload)
if isinstance(data, dict) and 'linux-x64' in data and isinstance(data['linux-x64'], dict):
    data = data['linux-x64']

archive = root / 'release.tar.gz'
if archive.stat().st_size != data['size_bytes']:
    raise SystemExit('Release size mismatch; nothing was installed.')

digest = hashlib.sha256()
with archive.open('rb') as src:
    for chunk in iter(lambda: src.read(1024 * 1024), b''):
        digest.update(chunk)
if digest.hexdigest() != data['sha256'].lower():
    raise SystemExit('Release checksum mismatch; nothing was installed.')

unpack = root / 'unpack'
unpack.mkdir(parents=True, exist_ok=True)
seen = set()

with tarfile.open(archive, 'r:gz') as tar:
    members = []
    expanded = 0
    for member in tar:
        expanded += member.size
        if len(members) >= 50000 or expanded > 2 * 1024 * 1024 * 1024:
            raise SystemExit('Release archive exceeds extraction limits.')
        members.append(member)

    for member in members:
        path = pathlib.PurePosixPath(member.name)
        if (
            path.is_absolute()
            or '\\' in member.name
            or '..' in path.parts
            or not path.parts
            or str(path) in seen
        ):
            raise SystemExit(f'Unsafe release archive path: {member.name}')
        if not member.isdir() and not member.isfile():
            raise SystemExit('Release archive links or special files are not allowed.')
        seen.add(str(path))

    for member in members:
        target = unpack.joinpath(*pathlib.PurePosixPath(member.name).parts)
        if member.isdir():
            target.mkdir(parents=True, exist_ok=True)
            continue
        target.parent.mkdir(parents=True, exist_ok=True)
        with tar.extractfile(member) as src, target.open('xb') as dst:
            shutil.copyfileobj(src, dst)
        target.chmod(member.mode & 0o755)

bundle_dir = unpack / 'bundle'
if not (bundle_dir / 'tasks').is_file():
    if (unpack / 'tasks' / 'tasks').is_file():
        bundle_dir = unpack / 'tasks'
    elif (unpack / 'tasks').is_file():
        bundle_dir = unpack
    else:
        raise SystemExit('The release archive is missing the tasks executable.')

if not (bundle_dir / 'data' / 'flutter_assets').is_dir():
    raise SystemExit('The release archive is missing Flutter assets.')

(root / 'bundle_dir').write_text(str(bundle_dir))
print(f"Verified Tasks {data['version']} (size and SHA-256).")
PY

bundle_dir="$(cat "$install_work/bundle_dir")"
mkdir -p "$(dirname "$install_root")" "$HOME/.local/bin" "$desktop_dir" "$icon_dir"

staging_dir="${install_root}.staging.$$"
rm -rf -- "$staging_dir"
cp -a "$bundle_dir" "$staging_dir"
chmod 0755 "$staging_dir/tasks"
rm -rf -- "$install_root"
mv "$staging_dir" "$install_root"

ln -sfn "$install_root/tasks" "$bin_link"

curl --fail --silent --proto '=https' --proto-redir '=https' \
  --connect-timeout 10 --max-time 30 --max-filesize 524288 \
  --output "$icon_file" "$web_icon_url" || true

cat > "$desktop_file" <<EOF
[Desktop Entry]
Type=Application
Name=Tasks
Comment=Tasks workspace, horizon planning, schedules, goals, and structured projects
Exec=$bin_link
Icon=asodya-tasks
Terminal=false
Categories=Utility;Office;ProjectManagement;
StartupWMClass=tasks
EOF
chmod 0644 "$desktop_file"

if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database "$desktop_dir" >/dev/null 2>&1 || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
  gtk-update-icon-cache -q -t "$HOME/.local/share/icons/hicolor" >/dev/null 2>&1 || true
fi

printf 'Installed Tasks %s into %s\n' "$release_version" "$install_root"
printf 'Launcher linked at %s\n' "$bin_link"
case ":$PATH:" in
  *":$HOME/.local/bin:"*) ;;
  *) printf 'Add %s to your PATH to launch with "tasks".\n' "$HOME/.local/bin" ;;
esac
