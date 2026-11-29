# Rockfaller Journey

[![Continuous Integration](https://github.com/cmnemoi/rockfaller/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/cmnemoi/rockfaller/actions/workflows/ci.yml)
[![Continuous Deployment](https://github.com/cmnemoi/rockfaller/actions/workflows/cd.yml/badge.svg?branch=main)](https://github.com/cmnemoi/rockfaller/actions/workflows/cd.yml)

**Rockfaller Journey** is a puzzle game made by Motion-Twin in 2015. You turn groups of rocks to match them, and you dig down to the centre of the Earth.

The game was made in Flash, and its server is gone. This project brings it back to life from the sources in [Motion-Twin's web games archive](https://github.com/motion-twin/WebGamesArchives). It now runs in any browser, phones included, without Flash.

**Play it here: https://rockfaller.cmnemoi.com/**

## What works

- All 180 levels are playable. The level data was lost with the server, so the levels were rebuilt from a video of a full playthrough.
- The special mechanics of the later worlds are back: lava, water, fog and geysers.
- Your progress (unlocked levels and best scores) stays in your browser. You can install the game as an app and play it offline.

## What does not work yet

- Some gold levels may have a little less gold than in the original game.
- The level editor does not compile.

## Build the game

You need [mise](https://mise.jdx.dev). It installs every other tool the project uses.

```bash
mise run install   # get the libraries
mise run serve     # play on http://localhost:8000; the game rebuilds when you change the code
mise run test      # run the tests
```

`mise tasks` lists every task.

## Project layout

```
rockfaller/
├── src/
│   ├── game/      the game itself
│   ├── server/    a small server that runs in the browser, in place of Motion-Twin's
│   ├── html5/     what only the browser version needs
│   ├── flash/     what only the original Flash version needs
│   └── editor/    Motion-Twin's level editor
├── res/           images, sounds, fonts, translations and the 180 levels
├── web/           the web pages around the game
├── test/          unit tests and browser tests
├── tools/         build scripts, and the tools that rebuilt the levels from the video
└── docs/specs/    how each part should behave, and why
```

Motion-Twin's libraries and the PixiJS display layer live in their own repositories: [`cmnemoi/mt`](https://github.com/cmnemoi/mt), [`cmnemoi/h3d`](https://github.com/cmnemoi/h3d/tree/rockfaller), [`cmnemoi/hxsl`](https://github.com/cmnemoi/hxsl/tree/rockfaller) and [`cmnemoi/pixi-haxe`](https://github.com/cmnemoi/pixi-haxe).

## Credits and licence

- **Game:** Motion-Twin. Sources and data under [CC BY-NC-SA 4.0](http://creativecommons.org/licenses/by-nc-sa/4.0/).
- **Levels:** rebuilt from the [“Rockfaller Journey” playlist by Glitch3d](https://www.youtube.com/playlist?list=PLVHaVMlXRNl7CztZj_biaFGHSgDMpAZfT).
- **Fonts:** BenchNine by Vernon Adams (SIL Open Font License). The licences of Mouse Deco and Birmingham are still to be checked.

This repository keeps the same licence, CC BY-NC-SA 4.0: no commercial use.
