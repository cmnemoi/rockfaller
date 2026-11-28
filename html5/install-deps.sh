#!/usr/bin/env bash
# Installs the pinned haxelibs of the JS build into html5/.haxelib ($HAXELIB_PATH, set by html5/mise.toml).
set -eu

: "${HAXELIB_PATH:?run through mise in html5/ so HAXELIB_PATH points to html5/.haxelib}"
mkdir -p "$HAXELIB_PATH"

haxelib install perf.js 1.1.8 --always # pixijs's only dependency, pinned before it pulls the latest

# cmnemoi's fork of Kadokadeo's PixiJS 6 externs, 0.1.0: what h3d's PixiJS layer reads (docs/specs/packaging.md).
haxelib git pixijs https://github.com/cmnemoi/pixi-haxe.git acae97876199d46000266231234f4310ce686b1e --always

# CastleDB, for the game's data.cdb; the same version as the Flash build.
haxelib install castle 1.6.1 --always
