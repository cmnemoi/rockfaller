#!/usr/bin/env bash
# Assembles the web version in dist/web: the page, the release SWF and a pinned,
# self-hosted Ruffle (Flash emulator), plus PixiJS from npm for /pixi/, so the pages depend on no CDN.
# Run tools/build-flash.sh client release first.
set -eu

ruffle_version="0.7.1"
ruffle_sha256="ef12edbee135d581a9cd523837d746da30a07a64dbf1cf472d2e472c656f4b5e"

cd "$(dirname "$0")/.."
swf="client/client/bin/flash/bin/rockFallerMobile.swf"
[ -f "$swf" ] || { echo "missing $swf: run tools/build-flash.sh client release" >&2; exit 1; }

site="dist/web"
rm -rf "$site"
mkdir -p "$site/ruffle"
cp web/index.html web/language.mjs web/favicon.ico "$site/"
mkdir -p "$site/img" "$site/font"
cp web/img/bg_game.jpg web/img/ogFb.png "$site/img/"
cp -R web/img/flags "$site/img/"
cp client/client/assets/BenchNine-Regular.ttf "$site/font/"
cp -R client/client/sfx "$site/sfx"  # the game's sounds, for the JS build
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
# The game's assets, under the ids the game asks for (see html5/src/AssetManifest.hx).
mkdir -p "$site/pixi/assets/data" "$site/pixi/assets/assets"
cp -R client/client/assetsWeb/. "$site/pixi/assets/"
cp data/loot.json "$site/pixi/assets/data/"
cp client/client/assets/BenchNine-Regular.ttf client/client/assets/Mouse_Deco.ttf "$site/pixi/assets/assets/"
cp html5/game.html html5/perf-meter.js "$site/pixi/"
cp html5/index.html client/client/assetsWeb/assets1.png client/client/assetsWeb/assets1.xml client/client/assetsWeb/taupinotron.png client/client/assetsWeb/taupinotron.xml "$site/pixi/"

echo "web version in $site"
