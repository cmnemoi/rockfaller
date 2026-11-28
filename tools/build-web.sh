#!/usr/bin/env bash
# Assembles the web version in dist/web: the PixiJS game at the root, with PixiJS from npm, so the page depends
# on no CDN. The game itself (game.js) is built by build.hxml.
set -eu

cd "$(dirname "$0")/.."

site="dist/web"
rm -rf "$site"
mkdir -p "$site"

# The PixiJS game, at the root.
# PixiJS 6.0.2, from npm (package.json, checked by package-lock.json): run `npm ci` first.
pixi="node_modules/pixi.js/dist/browser/pixi.min.js"
[ -f "$pixi" ] || { echo "missing $pixi: run npm ci (mise run install)" >&2; exit 1; }
sed '/^\/\/# sourceMappingURL=/d' "$pixi" > "$site/pixi.min.js"
cp web/game/index.html web/game/language.mjs web/game/service-worker.mjs web/game/perf-meter.js web/game/favicon.ico web/game/manifest.webmanifest "$site/"
cp -R web/game/icons "$site/icons"
# The game's assets, under the ids the game asks for (see src/html5/AssetManifest.hx).
mkdir -p "$site/assets/data" "$site/assets/assets"
cp -R res/atlases/. "$site/assets/"
cp res/data/loot.json "$site/assets/data/"
cp res/fonts/BenchNine-Regular.ttf res/fonts/Mouse_Deco.ttf "$site/assets/assets/"
cp -R res/sfx "$site/sfx"

# The game's former address.
mkdir -p "$site/pixi"
cp web/pixi/game.html "$site/pixi/"

echo "web version in $site"
