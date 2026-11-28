#!/usr/bin/env bash
# Assembles the web version in dist/web: the PixiJS game at the root, with PixiJS from npm, and the Flash
# version under /flash/, with the release SWF and a pinned, self-hosted Ruffle, so the pages depend on no CDN.
# Run tools/build-flash.sh client release first.
set -eu

ruffle_version="0.7.1"
ruffle_sha256="ef12edbee135d581a9cd523837d746da30a07a64dbf1cf472d2e472c656f4b5e"

cd "$(dirname "$0")/.."
swf="bin/flash/bin/rockFallerMobile.swf"
[ -f "$swf" ] || { echo "missing $swf: run tools/build-flash.sh client release" >&2; exit 1; }

site="dist/web"
rm -rf "$site"
mkdir -p "$site"

# The PixiJS game, at the root.
# PixiJS 6.0.2, from npm (package.json, checked by package-lock.json): run `npm ci` first.
pixi="node_modules/pixi.js/dist/browser/pixi.min.js"
[ -f "$pixi" ] || { echo "missing $pixi: run npm ci (mise run install)" >&2; exit 1; }
sed '/^\/\/# sourceMappingURL=/d' "$pixi" > "$site/pixi.min.js"
cp web/game/index.html web/game/language.mjs web/game/perf-meter.js web/flash/favicon.ico "$site/"
# The game's assets, under the ids the game asks for (see src/html5/AssetManifest.hx).
mkdir -p "$site/assets/data" "$site/assets/assets"
cp -R res/atlases/. "$site/assets/"
cp res/data/loot.json "$site/assets/data/"
cp res/fonts/BenchNine-Regular.ttf res/fonts/Mouse_Deco.ttf "$site/assets/assets/"
cp -R res/sfx "$site/sfx"

# The demo page the end-to-end tests drive, and the game's former address, under /pixi/.
mkdir -p "$site/pixi"
cp web/pixi/index.html web/pixi/game.html res/atlases/assets1.png res/atlases/assets1.xml res/atlases/taupinotron.png res/atlases/taupinotron.xml "$site/pixi/"

# The Flash version, under /flash/, with a pinned, self-hosted Ruffle.
flash="$site/flash"
mkdir -p "$flash/ruffle" "$flash/img" "$flash/font"
cp web/flash/index.html web/game/language.mjs web/flash/favicon.ico "$flash/"
cp web/flash/img/bg_game.jpg web/flash/img/ogFb.png "$flash/img/"
cp -R web/flash/img/flags "$flash/img/"
cp res/fonts/BenchNine-Regular.ttf "$flash/font/"
cp "$swf" "$flash/rockfaller.swf"

archive="$(mktemp)"
trap 'rm -f "$archive"' EXIT
curl -sSLf -o "$archive" \
  "https://github.com/ruffle-rs/ruffle/releases/download/v$ruffle_version/ruffle-$ruffle_version-web-selfhosted.zip"
echo "$ruffle_sha256  $archive" | shasum -a 256 -c - >/dev/null
unzip -q "$archive" -d "$flash/ruffle"
rm -f "$flash"/ruffle/*.map
# Without their .map files, the scripts must not point to them: browsers and Vite would ask for them.
sed -i.bak '/^\/\/# sourceMappingURL=/d' "$flash"/ruffle/*.js && rm -f "$flash"/ruffle/*.bak

echo "web version in $site"
