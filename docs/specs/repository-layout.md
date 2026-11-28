# Organisation du dépôt

Décisions du 28 novembre 2026, prises en entretien après un audit de la racine.

## Pourquoi

La racine mélangeait le jeu (`client/client/src`), le serveur hors ligne (`src/com`), les points d'entrée JS (`html5/src`), les ressources (`client/client/assetsWeb`, `sfx`, `lang`, `data`), des pages (`web`, `html5/*.html`), des tests dans quatre endroits, et du code mort (`www`, `assets`, une copie périmée de `Data.hx` dans le classpath Flash, une source `src/mobile` qui n'existe pas).

## Cible

```
project.xml        build Flash (OpenFL), ex-client/client/application.xml + include.xml
js.hxml            build JS (Haxe 4)
demo.hxml          la page de démo PixiJS (/demo/), que les tests de bout en bout pilotent
test.hxml          tests unitaires du jeu (utest)
libs-flash.hxml    bibliothèques du build Flash, versions épinglées (ex-deps/flash.hxml)
libs-js.hxml       bibliothèques du build JS (ex-deps/js.hxml)
mise.toml          point d'entrée : mise run build, web, test, test:site, serve, perf
mise.haxe4.toml    Haxe 4.3.7 et Neko 2.4.1 pour le build JS et les tests, chargés par mise -E haxe4
src/
  game/            le jeu, partagé par les deux builds (ex-client/client/src)
  server/          serveur hors ligne, protocole, progression (ex-src/com)
  flash/           ce qui est propre au build Flash
  html5/           points d'entrée et progression du build JS (ex-html5/src)
  editor/          l'éditeur de niveaux Flash (ex-client/levelEditor)
res/
  atlases/         ex-client/client/assetsWeb
  sfx/  lang/  fonts/
  data/            levels.json, data.cdb, loot.json, goals.* (gardés pour plus tard)
test/
  unit/            tests du jeu (ex-tools/*Check.hx, avec utest ; web/language.test.mjs)
  e2e/             tests Playwright (ex-html5/test)
web/
  flash/           la page Flash (ex-web)
  pixi/            les pages PixiJS (ex-html5/*.html, perf-meter.js)
tools/             scripts de build, pipeline d'extraction des niveaux (avec ses tests), polices, sonde de performance
docs/
```

Les deux builds partagent un seul dépôt haxelib, `.haxelib` à la racine : les bibliothèques qu'ils ont en commun y sont aux mêmes versions.

Un seul `build.hxml` qui lancerait les deux builds n'est pas possible : Flash et JS utilisent deux versions de Haxe.

## Supprimé

`www/` (ancien site de Motion-Twin ; ses deux images utiles vont dans `web`), `assets/` (icônes des stores, jaquette, copie d'une police), la source `src/mobile` absente, `docs/PLAN.md`, `docs/STUB_PLAN.md`, `docs/AUDIT_CODEBASE.md`. Tout reste dans l'historique git.

`client/Data.hx` n'est pas mort : il définit la classe `Data` du paquet racine, que `DataManager` importe, alors que `Main` et `PreloaderH2D` utilisent sa copie `data.Data`. Il suit le jeu dans `src/game` ; fusionner les deux est un autre chantier.

## Règles du déplacement

- Un dossier par commit ; tests verts avant et après.
- Le SWF garde exactement les mêmes chaînes qu'avant ; son empreinte peut changer avec l'ordre des classes.
- Le site déployé ne change pas.
