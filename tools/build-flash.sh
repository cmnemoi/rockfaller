#!/usr/bin/env bash
# Builds the Flash version (project.xml), outside the site. It needs Haxe 3.2.1 and Neko 2.1, which mise.toml pinned until commit 85a79df,
# and the libraries of libs-flash.hxml.
set -eu

project="${1:-client}"
mode="${2:-release}"

case "$project" in
  client) dir="."; asset_dir="res/atlases"; output="rockFallerMobile.swf" ;;
  editor|levelEditor) dir="src/editor"; asset_dir="../../res/atlases"; output="levelEditor.swf" ;;
  *) echo "usage: $0 [client|editor] [debug|release]" >&2; exit 2 ;;
esac

cd "$(dirname "$0")/../$dir" || exit 1
while IFS= read -r image; do
  image="${image#imagePath=\"}"
  image="${image%\"}"
  [ -f "$asset_dir/$image" ] || { echo "missing asset: $asset_dir/$image" >&2; exit 1; }
done < <(grep -h -o 'imagePath="[^"]*"' "$asset_dir"/*.xml || true)
if ! haxelib list | grep -q '^format:.*3.2.1'; then
  haxelib install format 3.2.1
fi

# h3d and hxsl come from cmnemoi's forks, which carry the fixes this build used to patch in (docs/specs/project/12-packaging.md).

args=(haxelib run openfl update project.xml flash)
[ "$mode" = debug ] && args+=( -debug )
"${args[@]}"

python3 - "bin/flash/obj/assets.swf" <<'PY'
from pathlib import Path
import sys
import zlib

path = Path(sys.argv[1])
data = path.read_bytes()
if data[:3] == b"CWS":
    path.write_bytes(b"FWS" + data[3:8] + zlib.decompress(data[8:]))
PY

hxml="bin/flash/haxe/$mode.hxml"
out="bin/flash/bin/$output"
rm -f "$out"
haxe -D no-swf-compress "$hxml"

signature="$(LC_ALL=C head -c 3 "$out")"
[ "$signature" = "FWS" ] || [ "$signature" = "CWS" ]
