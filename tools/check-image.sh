#!/usr/bin/env bash
# Checks that the site's image serves its pages, each with the type a browser needs (docs/specs/packaging.md, step 5).
# Usage: tools/check-image.sh <image>
set -eu
image="${1:?usage: $0 <image>}"
port=8089

container="$(docker run -d -p "$port:8080" "$image")"
trap 'docker rm -f "$container" > /dev/null' EXIT
for attempt in $(seq 1 30); do curl -sf "http://localhost:$port/" > /dev/null && break; sleep 1; done

wasm="$(docker exec "$container" sh -c 'cd /usr/share/nginx/html && ls ruffle/*.wasm | head -1')"
failed=0
# A module script or a WebAssembly file served with another type is refused by the browser.
while read -r path expected; do
  type="$(curl -s -o /dev/null -w '%{http_code} %{content_type}' "http://localhost:$port/$path")"
  case "$type" in
    "200 $expected"*) echo "ok   $path: $type" ;;
    *) echo "FAIL $path: got $type, expected 200 $expected"; failed=1 ;;
  esac
done <<LIST
index.html text/html
language.mjs text/javascript
pixi/game.html text/html
pixi/game.js application/javascript
pixi/pixi.min.js application/javascript
ruffle/ruffle.js application/javascript
$wasm application/wasm
rockfaller.swf application/x-shockwave-flash
LIST
exit "$failed"
