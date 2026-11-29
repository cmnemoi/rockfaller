# Rockfaller Journey

Remise en route de **Rockfaller Journey** (Motion-Twin, 2015), un jeu de puzzle en Flash, à partir des sources publiées dans les [archives de jeux web de Motion-Twin](https://github.com/motion-twin/WebGamesArchives).

Le serveur d'origine n'existe plus. Le jeu tourne donc hors-ligne : un faux serveur local répond à sa place, et les 180 niveaux ont été reconstruits à partir d'une vidéo de partie.

**Jouer dans le navigateur :** https://rockfaller.cmnemoi.com/, la version HTML5 (Haxe 4 et [PixiJS](https://pixijs.com)). Le site ne sert plus la version Flash d'origine ; le build Flash reste dans le dépôt (`project.xml`).

## État

- Les 180 niveaux sont jouables. 22 niveaux à gélatine ont peut-être moins de cases de gélatine que dans le jeu d'origine.
- La progression (niveaux débloqués et meilleurs scores) est sauvegardée dans le stockage local du navigateur. Celle de la version Flash (Ruffle) est reprise au premier lancement.
- Les mécaniques propres à certains niveaux sont reconstruites depuis toute la partie filmée, et vérifiées à l'œil : l'eau (46 niveaux), la lave (52 entrées), le brouillard (38 niveaux) et les geysers (29 niveaux). Les zones de brouillard des niveaux 163 et 175 sont approchées ([`docs/specs/level-mechanics.md`](docs/specs/level-mechanics.md)).
- Les effets (lasers des bombes, éclats, eau, lave) viennent du SWF de la version mobile : l'archive n'avait pas `fx.png` ni `fx2.png`. Ce SWF les garde en 4 bits par canal (`tools/atlases/extract_mobile_atlases.py`).
- L'éditeur de niveaux ne compile pas.

## Construire le jeu

Prérequis : [mise](https://mise.jdx.dev). Il installe Haxe 4.3.7, Neko 2.4.1 et Node (`mise.toml`).

```bash
mise run install   # bibliothèques Haxe (libs.hxml, dans .haxelib/) et npm
mise run test      # tests unitaires (test.hxml) et de l'extraction des niveaux
mise run web       # construit le site dans dist/web
mise run test:site # tests de bout en bout (Playwright, Chrome), après mise run web
mise run serve     # sert le site sur http://localhost:8000, et recompile la version HTML5 à chaque changement
```

`mise tasks` liste toutes les tâches. `tools/levels/test_segment_video.py` demande les vidéos (`tools/levels/download_videos.sh`, 2,8 Go). Avec les vidéos, `tools/levels/scan_mechanics.py` lit chaque partie pour la lave et le brouillard (15 min), `review_mechanics.py` dessine les planches à vérifier, puis `build_levels.py` écrit `levels.json`.

Le site est déployé sur un VPS par une image Docker (`Dockerfile`, `.github/workflows/cd.yml`).

## Organisation

| Chemin | Contenu |
|---|---|
| `build.hxml`, `demo.hxml` | Le jeu, et la page de démo que les tests de bout en bout pilotent. |
| `test.hxml` | Tests unitaires (utest). |
| `libs.hxml` | Bibliothèques, versions épinglées. |
| `project.xml`, `libs-flash.hxml`, `src/flash` | Le build Flash d'origine, gardé pour le relancer au besoin : `tools/build-flash.sh`, avec Haxe 3.2.1 et Neko 2.1 (le `mise.toml` du commit `85a79df`). |
| `src/game` | Le jeu, partagé par les deux builds (HTML5 et Flash). |
| `src/server` | Faux serveur, protocole, progression. |
| `src/flash`, `src/html5` | Ce qui est propre à chaque build. |
| `src/editor` | L'éditeur de niveaux de Motion-Twin (avec son `project.xml`). |
| `res` | Ressources : atlas, sons, traductions, polices, données (dont `levels.json`, les 180 niveaux). |
| `test/unit`, `test/e2e` | Tests unitaires et de bout en bout. |
| `web` | Les pages servies telles quelles : `web/game` à `/`, `web/pixi` (l'ancienne adresse du jeu) à `/pixi/`, `web/demo` (la démo que pilotent les tests, hors du site déployé) à `/demo/`. |
| `tools` | Scripts de build, reconstruction des niveaux à partir de la vidéo, des atlas de polices, sonde de performance. |
| `docs/specs` | Specs et plans. |

Les bibliothèques de Motion-Twin et la couche PixiJS vivent dans leurs dépôts : [`cmnemoi/mt`](https://github.com/cmnemoi/mt), [`cmnemoi/h3d`](https://github.com/cmnemoi/h3d/tree/rockfaller), [`cmnemoi/hxsl`](https://github.com/cmnemoi/hxsl/tree/rockfaller) et [`cmnemoi/pixi-haxe`](https://github.com/cmnemoi/pixi-haxe).

## Crédits et licence

- **Jeu :** Motion-Twin. Sources et données sous licence [CC BY-NC-SA 4.0](http://creativecommons.org/licenses/by-nc-sa/4.0/).
- **Niveaux :** reconstruits à partir de la playlist [« Rockfaller Journey » de Glitch3d](https://www.youtube.com/playlist?list=PLVHaVMlXRNl7CztZj_biaFGHSgDMpAZfT).
- **Polices :** BenchNine (Vernon Adams, SIL Open Font License). La licence de Mouse Deco et de Birmingham reste à vérifier.

Ce dépôt reste sous la même licence, CC BY-NC-SA 4.0 : pas d'usage commercial.
