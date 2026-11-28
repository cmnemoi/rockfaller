#!/usr/bin/env bash
# Installs the pinned haxelibs into the project-local repo ($HAXELIB_PATH, set by mise.toml).
set -eu

: "${HAXELIB_PATH:?run through mise so HAXELIB_PATH points to the project repo}"
mkdir -p "$HAXELIB_PATH"

for lib in openfl:3.6.1 lime:2.9.1 castle:1.6.1 format:3.2.1; do
  haxelib install "${lib%%:*}" "${lib##*:}" --always
done
haxelib set format 3.2.1 --always # castle pulls a newer format that breaks hxsl
# cmnemoi's fork of hxsl 2.0.6, 0.1.0: Shader.invalidate and Shader.clone, which h3d calls.
haxelib --never git hxsl https://github.com/cmnemoi/hxsl.git 466c46dec694a53259fbce8db00e42809262cba4 # --never: keeps format 3.2.1 current
# cmnemoi's fork of delahee/h3d, 0.1.1: unchanged for Flash but two hxsl fixes, h2d drawn by PixiJS in JS (docs/specs/packaging.md).
haxelib git h3d https://github.com/cmnemoi/h3d.git ef899e5c096933424cac563c587f6e77323ec30b --always
# cmnemoi/mt 0.1.1: Motion-Twin's mt libraries, with the JS build's shims (docs/specs/packaging.md).
haxelib git mt https://github.com/cmnemoi/mt.git dde184180130861d1fe785a02a6591ecedecd7c9 --always
