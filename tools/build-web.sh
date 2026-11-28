#!/usr/bin/env bash
# Assembles the web version in dist/web: the page, the release SWF and a pinned,
# self-hosted Ruffle (Flash emulator), plus PixiJS from npm for /pixi/, so the pages depend on no CDN.
# Run tools/build-flash.sh client release first.
set -eu

ruffle_version="0.7.1"
ruffle_sha256="ef12edbee135d581a9cd523837d746da30a07a64dbf1cf472d2e472c656f4b5e"

cd "$(dirname "$0")/.."
swf="bin/flash/bin/rockFallerMobile.swf"
[ -f "$swf" ] || { echo "missing $swf: run tools/build-flash.sh client release" >&2; exit 1; }

site="dist/web"
rm -rf "$site"
mkdir -p "$site/ruffle"
cp web/flash/index.html web/flash/language.mjs web/flash/favicon.ico "$site/"
mkdir -p "$site/img" "$site/font"
cp web/flash/img/bg_game.jpg web/flash/img/ogFb.png "$site/img/"
cp -R web/flash/img/flags "$site/img/"
cp res/fonts/BenchNine-Regular.ttf "$site/font/"
cp -R res/sfx "$site/sfx"  # the game's sounds, for the JS build
cp "$swf" "$site/rockfaller.swf"

archive="$(mktemp)"
trap 'rm -f "$archive"' EXIT
curl -sSLf -o "$archive" \
  "https://github.com/ruffle-rs/ruffle/releases/download/v$ruffle_version/ruffle-$ruffle_version-web-selfhosted.zip"
echo "$ruffle_sha256  $archive" | shasum -a 256 -c - >/dev/null
unzip -q "$archive" -d "$site/ruffle"
rm -f "$site"/ruffle/*.map
# Without their .map files, the scripts must not point to them: browsers and Vite would ask for them.
sed -i.bak '/^\/\/# sourceMappingURL=/d' "$site"/ruffle/*.js && rm -f "$site"/ruffle/*.bak

mkdir -p "$site/pixi"
# PixiJS 6.0.2 for the JS build (/pixi/), from npm (package.json, checked by package-lock.json): run `npm ci` first.
pixi="node_modules/pixi.js/dist/browser/pixi.min.js"
[ -f "$pixi" ] || { echo "missing $pixi: run npm ci (mise run install)" >&2; exit 1; }
sed '/^\/\/# sourceMappingURL=/d' "$pixi" > "$site/pixi/pixi.min.js"
# The game's assets, under the ids the game asks for (see src/html5/AssetManifest.hx).
mkdir -p "$site/pixi/assets/data" "$site/pixi/assets/assets"
cp -R res/atlases/. "$site/pixi/assets/"
cp res/data/loot.json "$site/pixi/assets/data/"
cp res/fonts/BenchNine-Regular.ttf res/fonts/Mouse_Deco.ttf "$site/pixi/assets/assets/"
cp web/pixi/game.html web/pixi/perf-meter.js "$site/pixi/"
cp web/pixi/index.html res/atlases/assets1.png res/atlases/assets1.xml res/atlases/taupinotron.png res/atlases/taupinotron.xml "$site/pixi/"

echo "web version in $site"
