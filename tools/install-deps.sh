#!/usr/bin/env bash
# Installs the pinned haxelibs into the project-local repo ($HAXELIB_PATH, set by mise.toml).
set -eu

: "${HAXELIB_PATH:?run through mise so HAXELIB_PATH points to the project repo}"
mkdir -p "$HAXELIB_PATH"

for lib in openfl:3.6.1 lime:2.9.1 hxsl:2.0.6 castle:1.6.1 format:3.2.1; do
  haxelib install "${lib%%:*}" "${lib##*:}" --always
done
haxelib set format 3.2.1 --always # castle pulls a newer format that breaks hxsl
# cmnemoi's fork of delahee/h3d, 0.1.0: unchanged for Flash, h2d drawn by PixiJS in JS (docs/specs/packaging.md).
haxelib git h3d https://github.com/cmnemoi/h3d.git 49aba50172eabf2d7aee199482997e66af8232d8 --always
