# Packaging : bibliothèques à part, dépendances déclarées, image du site

Décisions du 28 novembre 2026, prises en entretien. Ce document est le plan ; chaque étape écrira ses règles dans la spec concernée avant ses tests.

## Pourquoi

- Les bibliothèques Motion-Twin (`client/mt`, 319 fichiers), la couche h2d sur PixiJS (`html5/src`) et nos ajouts aux externs PixiJS vivent dans ce dépôt, ou en contournement (`untyped`). Elles ne sont ni versionnées, ni réutilisables, ni testées à part.
- La version HTML5 ne modifie pas `h3d` : elle masque 19 de ses fichiers par l'ordre du classpath. Quatre sont des copies modifiées (`Sprite`, `Interactive`, `Scene`, `Timer`), qui dérivent sans diff lisible.
- Les dépendances s'installent par deux scripts bash (`tools/install-deps.sh`, `html5/install-deps.sh`) et des `curl` vérifiés par SHA-256 (`tools/build-web.sh`).
- Le site n'est déployé que sur GitHub Pages ; il doit tourner sur le VPS, comme les autres jeux.

## Décisions

| # | Sujet | Décision |
|---|---|---|
| 1 | Conteneur | Une image qui **sert** le site, pour le VPS. Un devcontainer en secours ; mise reste l'outil local. Eternaltwin n'utilise pas de conteneurs (Ansible maison [katal](https://gitlab.com/eternaltwin/katal), systemd) : l'image est pour le VPS seulement. |
| 2 | Bibliothèques Haxe | **haxelib**, en déclaratif : plus de scripts bash. lix ne gère pas Haxe 3, et Eternaltwin utilise haxelib. |
| 3 | Bibliothèques JS | PixiJS 6.0.2 par npm maintenant. Ruffle par npm en 0.8.0, après vérification de la version Flash ; d'ici là, son téléchargement épinglé reste. |
| 4 | `h3d` | Un **vrai fork**, changements dans les fichiers, avec `#if pixijs` là où Flash et JS diffèrent. Il sert aux deux builds. Sur ton GitHub : le fork [`cmnemoi/h3d`](https://github.com/cmnemoi/h3d) de `delahee/h3d` existe déjà ; une branche part du commit `59f9205` utilisé aujourd'hui. |
| 5 | Contenu du fork `h3d` | **La couche entière** : les fichiers `h2d`, `h3d`, `hxd` remplacés, plus le rendu PixiJS (`PixiRenderer`, `ColorMatrixBatch`). Il dessine un jeu `h2d` avec PixiJS, sans rien de Rockfaller. |
| 6 | Dépendance aux bibliothèques | Une **étiquette** par livraison, résolue en commit dans le manifeste du jeu. Pas de publication sur haxelib.org. |
| 7 | Image | `Dockerfile` en deux étapes : construction (Haxe 3.2.1, Haxe 4.3.7, Neko, Node ; linux/amd64), puis service. Publiée sur ghcr.io par la CI. Même modèle que [`monster-hotel`](https://github.com/cmnemoi/monster-hotel). |
| 8 | Serveur | Le VPS de [`my-vps`](https://github.com/cmnemoi/my-vps) : Podman rootless, Caddy pour le HTTPS. L'image sert en HTTP sur le port 8080 du conteneur (`nginx-unprivileged`) ; la CI copie le `compose.prod.yaml` et lance `pull` puis `up` par SSH. |
| 9 | Bibliothèques Motion-Twin | Un dépôt **`mt`** sur ton GitHub : `client/mt` importé tel quel, puis nos changements comme commits. Pas de dépôt `mt` commun réutilisable : nos changements l'auraient divergé. |
| 10 | Cales JS | Les cales `mt` (`mt.Assets`, `mt.audio`) et `openfl` (`Assets`, `Lib`, `URLRequest`) vont dans `mt`, sous `#if js`, à côté de leur version Flash. `FlashDefaults` va dans le fork `h3d`, appliqué par son `extraParams.hxml`. |
| 11 | Externs PixiJS | Un fork de [`pixi-haxe`](https://gitlab.com/eternaltwin/kadokadeo/pixi-haxe) (celui de Kadokadeo) sur ton GitHub, avec ce qui nous manque (`BatchPluginFactory`, `Matrix.set`…), pour retirer nos `untyped`. À proposer ensuite à Kadokadeo. |
| 12 | Versions | **SemVer pour les bibliothèques**, à partir de `0.1.0` ; **CalVer pour le jeu** (`2026.11.0`). |
| 13 | Tests et specs | Ils suivent le code dans les nouveaux dépôts, avec leur CI. Les tests des bibliothèques passent sur un **vrai framework**, [utest](https://lib.haxe.org/p/utest/), en Haxe 4 (Node et `--interp`). Rockfaller garde les tests du jeu et les tests Playwright de bout en bout. |
| 14 | GitHub Pages | **Retiré** quand le VPS tourne. |
| 15 | Domaine | `rockfaller.cmnemoi.com`, port local 8190 dans `apps.yml` (8170 et 8180 sont pris par emush et site). |
| 16 | Ordre | Celui des étapes ci-dessous. |

## Architecture visée

```
cmnemoi/pixi-haxe  (externs PixiJS 6, fork de Kadokadeo)          SemVer
cmnemoi/hxsl       (fork de ncannasse/hxsl, à hxsl 2.0.6)          SemVer
        ▲
cmnemoi/h3d        (fork de delahee/h3d : Stage3D + couche PixiJS) SemVer
        ▲            FlashDefaults par extraParams.hxml
cmnemoi/mt         (bibliothèques Motion-Twin + cales JS mt, openfl) SemVer
        ▲
cmnemoi/rockfaller (le jeu, ses ressources, ses tests de bout en bout) CalVer
                     manifeste : toutes les versions, épinglées en commits
```

- Les bibliothèques déclarent leurs dépendances par nom dans `haxelib.json`. Seul le manifeste du jeu épingle toutes les versions, dépendances indirectes comprises : haxelib ne sait pas bien épingler une dépendance git depuis une bibliothèque.
- Pour travailler sur une bibliothèque et le jeu ensemble : `haxelib dev h3d ../h3d`. La CI utilise toujours la version épinglée.
- Les deux builds lisent les mêmes bibliothèques. Tout changement d'une bibliothèque garde le SWF de Rockfaller identique octet pour octet.

## Étapes

Chaque étape : ses règles d'abord, puis ses tests, puis le code. Le SWF reste identique, `mise run test` et `mise run test:site` passent, et le site reste en ligne.

### 1. Le fork de `pixi-haxe` — fait

[`cmnemoi/pixi-haxe`](https://github.com/cmnemoi/pixi-haxe) `0.1.0` (commit `acae978`), épinglé par `html5/install-deps.sh` jusqu'à l'étape 4. `PixiRenderer`, `ColorMatrixBatch` et `Engine` n'ont plus de `untyped` ni de `Dynamic` sur PixiJS, sauf deux contrats internes de PixiJS : le prototype du greffon, où `packInterleavedGeometry` se remplace, et les champs privés du sprite qu'il lit.

- Dépôt `cmnemoi/pixi-haxe`, avec l'historique de Kadokadeo, au commit `57a718ce` utilisé aujourd'hui.
- Ajouts : `BatchPluginFactory`, `Matrix.set`, et les autres membres de PixiJS 6.0.2 que Rockfaller lit en `untyped`.
- Étiquette `0.1.0`. Rockfaller l'épingle à la place du dépôt GitLab, et retire ses `untyped`.
- Vérification : le build JS compile sans `untyped` sur PixiJS ; les tests de Rockfaller passent.

### 2. Le fork de `h3d` — fait

[`cmnemoi/h3d`](https://github.com/cmnemoi/h3d/tree/rockfaller), branche `rockfaller`, `0.1.0` (commit `49aba50`), épinglé par les deux scripts d'installation jusqu'à l'étape 4.
- Les 19 fichiers sont des changements du fork, sous `#if (js || interp)` : des blocs fins pour `Sprite`, `Interactive` et `Timer`, les deux versions entières pour les autres. Les fins de ligne CRLF d'origine sont gardées : le diff ne montre que nos ajouts.
- Le rendu PixiJS est dans `h2d.pixi`. `FlashDefaults.install()` est appelé par `extraParams.hxml` ; il ne fait rien en Flash ni sous Haxe 3.
- 68 tests utest (`tests/H2dTest.hx`) tournent dans la CI du fork ; les 2 qui dépendent de `mt` sont passés dans `mt` à l'étape 3.
- Le SWF de Rockfaller reste identique octet pour octet (`b6745166…`).
- `0.1.1` (commit `ef899e5`) : les deux corrections d'API Flash que `tools/build-flash.sh` appliquait à chaque build (`Stage3dDriver`, `DrawProfiler`).
- `0.2.0` (commit `44bb1bb`) : les images entre deux pas (`../performance/16-interpolated-frames.md`). Seul le build JS la prend : le build Flash reste sur `0.1.1`, à 30 images par seconde.
- Ajout au plan, dans le même esprit : [`cmnemoi/hxsl`](https://github.com/cmnemoi/hxsl/tree/rockfaller) `0.1.0` (commit `466c46d`), fork de `ncannasse/hxsl` depuis `71a0e548`, le commit identique à `hxsl` 2.0.6 de haxelib. Il porte `Shader.invalidate` et `Shader.clone`, que le build ajoutait aussi à la volée. `build-flash.sh` ne modifie plus aucune bibliothèque, et le SWF reste identique.
- Le haxelib de Haxe 3 lit ses options avant la commande : `haxelib --never git hxsl …` évite qu'il propose de passer `format` en 3.8.0.
- Écart au plan : `pixijs` n'est pas une dépendance déclarée du fork, car le build Flash la réclamerait aussi. Un projet JS ajoute `-lib pixijs` lui-même.


Avant `mt` : la SpriteLib de `mt` utilise `h2d`, et les tests de `mt` en JS ont besoin de `FlashDefaults`.


- Branche `rockfaller` de `cmnemoi/h3d`, depuis `59f9205`. Les 19 fichiers masqués deviennent des changements dans les fichiers du fork, sous `#if pixijs` là où Flash et JS diffèrent. `PixiRenderer` et `ColorMatrixBatch` y entrent. `FlashDefaults` aussi, par `extraParams.hxml`. Dépend de `pixi-haxe`.
- `H2dCheck` et la spec `../migration/06-h2d-layer.md` y passent ; les tests réécrits avec utest.
- Étiquette `0.1.0`. Rockfaller l'épingle, et ses deux builds le lisent.

### 3. Le dépôt `mt` — fait

[`cmnemoi/mt`](https://github.com/cmnemoi/mt) `0.1.1` (commit `dde1841`), épinglé par les deux scripts d'installation jusqu'à l'étape 4.
- L'historique de `client/mt` est gardé (`git subtree split`, 13 commits), puis tout passe sous `src/mt`.
- Les cales JS : `mt.Assets` garde sa version Flash à côté de la version JS ; `mt.audio` et `mt.AssetStore` (l'ancien `AssetStore` de `html5/src`) sont nouveaux. Les cales `openfl` sont dans `js/`, que `mt.Setup.install()` (appelé par `extraParams.hxml`) met dans le classpath des builds JS seulement : à côté du vrai OpenFL du build Flash, elles masqueraient ses classes.
- Tests utest : `tests-interp.hxml` (atlas, SpriteLib : 32 assertions) et `tests-js.hxml` (ressources, sons dont 4 asynchrones, et les 2 tests de couche venus de `H2dCheck` : 28 assertions), dans la CI de `mt`. Trois atlas du jeu servent de fixtures. Rockfaller ne garde que `ProtocolCheck`, `ProgressCheck` et `BootCheck`.
- Licence : CC BY-NC-SA 4.0, comme le jeu.
- `mt` ne déclare pas `h3d` comme dépendance : haxelib cherche les dépendances sur lib.haxe.org, où notre fork n'existe pas.
- **Le SWF change d'empreinte : `8bae0922…`.** Avec `-lib mt`, OpenFL place la bibliothèque avant les sources du jeu, et Haxe émet les classes dans un autre ordre. Preuve que le contenu est le même : avec `mt/src` remis à la place qu'avait `client/mt` dans le classpath, le SWF redevient identique octet pour octet (`b6745166…`), et les deux SWF ont exactement les mêmes chaînes. `8bae0922…` est la nouvelle référence.


- Dépôt `cmnemoi/mt` : l'historique de `client/mt` (filtré depuis ce dépôt, pour garder les commits), et un `haxelib.json`.
- Les cales JS `mt` et `openfl` de `html5/src` y entrent, sous `#if js`.
- Les tests qui portent sur `mt` (`SpriteLibCheck`, `AtlasCheck`, `SoundCheck`, `AssetCheck`) y passent, réécrits avec utest. Sa CI les lance en Haxe 4.
- Essai d'abord : utest et la bibliothèque `mt` compilent-ils encore avec Haxe 3.2.1 pour le build Flash ? Si utest ne le peut pas, les tests restent en Haxe 4 seulement ; le code de `mt` doit, lui, compiler dans les deux.
- Étiquette `0.1.0`. Rockfaller l'épingle et retire `client/mt`.

### 4. Le manifeste de Rockfaller — fait

- `deps/flash.hxml` et `deps/js.hxml` (depuis : `libs-flash.hxml` et `libs-js.hxml` à la racine, installés dans un seul `.haxelib` ; voir [`13-repository-layout.md`](13-repository-layout.md)) listent toutes les bibliothèques de chaque build : version haxelib, ou dépôt git et commit (`-lib h3d:git:URL#commit`). `mise run install` les installe avec `haxelib install … --always --skip-dependencies` : chaque manifeste donne toutes les versions, dépendances indirectes comprises.
- Essai réussi : le haxelib de Haxe 4 remplit aussi le dépôt du build Flash, et Haxe 3.2.1 le lit. Un seul outil installe les deux builds. haxelib prend le `.haxelib` du dossier où il tourne : la tâche se place à la racine pour Flash, dans `html5/` pour JS.
- `tools/install-deps.sh` et `html5/install-deps.sh` disparaissent. Les clés de cache de la CI suivent les manifestes.
- PixiJS 6.0.2 vient de npm (`package.json`, vérifié par `package-lock.json`). `build-web.sh` le copie depuis `node_modules`, sans `curl` ; le fichier servi est identique à l'ancien, octet pour octet.
- Vérifié sur une installation partie de zéro : SWF `8bae0922…`, tous les tests verts.


- Un manifeste haxelib déclaratif par build (`-lib nom:version`, et les dépôts git épinglés par commit), lu par `haxelib install`. Les scripts `install-deps.sh` disparaissent.
- Essai d'abord : le haxelib de Haxe 4 peut-il installer aussi les bibliothèques du build Flash, dans `.haxelib` (le format du dépôt local est le même) ? Sinon, le build Flash garde une liste déclarative pour le haxelib de Haxe 3.
- PixiJS 6.0.2 par npm, copié depuis `node_modules` ; le `curl` de PixiJS disparaît.

### 5. L'image et le déploiement — fait

Dans ce dépôt :
- `Dockerfile` en trois étapes : `tools` (mise, Haxe 3.2.1, Haxe 4.3.7, Neko, Node, puis les bibliothèques de `deps/*.hxml` et npm), `build` (`mise run web`), puis le service par `nginx-unprivileged` sur le port 8080. Linux x86-64 seulement, comme Haxe 3.2.1 et Neko 2.1.
- `compose.prod.yaml`, comme celui de `monster-hotel` : le service `website`, l'image `ghcr.io/cmnemoi/rockfaller:${IMAGE_TAG}`, le port 8080 exposé.
- `.github/workflows/cd.yml` (« Continuous Deployment ») : `Build` construit l'image et la publie sur ghcr.io (étiquettes `sha-…` et `main`), `Deploy` la déploie par SSH. Sur une pull request, l'image est construite mais ni publiée ni déployée.

Fait le 28 novembre 2026, sur le PC qui a les accès Ansible :
- `my-vps` (commit `0ca5e06`, pas encore poussé) : l'appli `rockfaller` dans `group_vars/all/main.yml` (`rockfaller.cmnemoi.com`, port 8190, service `website`, port de conteneur 8080), sa clé de déploiement `files/ssh/deploy/rockfaller.pub`, et la ligne du plan d'adressage. `ansible-lint` passe ; `apps.yml --check` ne change que `rockfaller`.
- Le DNS de `rockfaller.cmnemoi.com` pointe déjà vers le VPS.
- Dépôt `cmnemoi/rockfaller` : secrets `VPS_HOST`, `VPS_PORT`, `VPS_USER` (`rockfaller`) et `VPS_SSH_KEY` (la clé privée de déploiement, effacée du poste).

Puis, par toi : `apps.yml` et `bootstrap.yml` appliqués (le rôle `ssh` de `bootstrap.yml` ajoute l'utilisateur de l'appli à `AllowUsers` de sshd : à refaire pour toute nouvelle appli), et `my-vps` poussé.

Le site tourne sur https://rockfaller.cmnemoi.com depuis le 28 novembre 2026. nginx ne connaît ni `.mjs` ni `.webmanifest`, et le navigateur refuse un module servi sous un autre type. Les scripts sont donc en `.js` (`package.json` déclare `"type": "module"`) et le manifeste en `.json` : nginx sert tout avec ses types d'origine, sans configuration.

### 6. Le devcontainer — fait

`.devcontainer/devcontainer.json` part de l'étape `tools` du `Dockerfile`, en linux/amd64. Le dossier de travail est monté par-dessus la copie de l'image : `postCreateCommand` relance `mise run install`, qui remplit ses `.haxelib` et `node_modules`.


- `.devcontainer/` sur l'étape de construction de l'image.

### 7. Le retrait de GitHub Pages — fait

`.github/workflows/ci.yml` (« Continuous Integration ») installe, teste, construit et lance les tests de bout en bout ; il ne déploie plus sur GitHub Pages. Le site Pages reste en ligne avec sa dernière version tant qu'il n'est pas désactivé dans les réglages du dépôt.


## Hors périmètre

- Publier les bibliothèques sur haxelib.org.
- Les proposer à Eternaltwin ou à Kadokadeo : après, une fois stables.
- Ruffle 0.8.0 : après vérification de la version Flash.
