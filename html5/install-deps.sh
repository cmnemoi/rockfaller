#!/usr/bin/env bash
# Installs the pinned haxelibs of the JS build into html5/.haxelib ($HAXELIB_PATH, set by html5/mise.toml).
set -eu

: "${HAXELIB_PATH:?run through mise in html5/ so HAXELIB_PATH points to html5/.haxelib}"
mkdir -p "$HAXELIB_PATH"

haxelib install perf.js 1.1.8 --always # pixijs's only dependency, pinned before it pulls the latest

# cmnemoi's fork of Kadokadeo's PixiJS 6 externs, 0.1.0: what h3d's PixiJS layer reads (docs/specs/packaging.md).
haxelib git pixijs https://github.com/cmnemoi/pixi-haxe.git acae97876199d46000266231234f4310ce686b1e --always

# cmnemoi's fork of h3d, 0.1.1: h2d drawn by PixiJS; the same commit as the Flash build's. It declares hxsl, which
# the JS build does not compile.
haxelib git hxsl https://github.com/cmnemoi/hxsl.git 466c46dec694a53259fbce8db00e42809262cba4 --always
haxelib git h3d https://github.com/cmnemoi/h3d.git ef899e5c096933424cac563c587f6e77323ec30b --always

# cmnemoi/mt 0.1.1: Motion-Twin's mt libraries and the JS shims (mt.Assets, mt.audio, openfl); the Flash build's commit.
haxelib git mt https://github.com/cmnemoi/mt.git dde184180130861d1fe785a02a6591ecedecd7c9 --always

# CastleDB, for the game's data.cdb; the same version as the Flash build.
haxelib install castle 1.6.1 --always
