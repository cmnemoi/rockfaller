# La version PixiJS par défaut, installable et hors ligne

Décisions du 28 novembre 2026, prises en entretien. Inspiré de la PWA de Kadokadeo ([PR #55](https://github.com/eternaltwin/kadokadeo/pull/55)), adapté à un jeu sans serveur.

## Pourquoi

- La version PixiJS tourne sur téléphone, de façon fluide ; la version Flash ne tourne que dans Ruffle, lourd et lent sur mobile.
- Rockfaller n'a pas de serveur : la progression vit dans le `localStorage`. Une fois installé, le jeu peut tourner entièrement hors ligne. Kadokadeo, lui, a besoin de son serveur pour les scores, et ne met en cache que ses fichiers statiques.
- Safari efface les données d'un site après 7 jours sans visite, sauf s'il est installé sur l'écran d'accueil ([WebKit](https://webkit.org/blog/10218/full-third-party-cookie-blocking-and-more/)). Installer le jeu protège la sauvegarde.

## Décisions

| # | Sujet | Décision |
|---|---|---|
| 1 | Flash | Retiré en trois temps : (a) PixiJS passe à `/`, Flash à `/flash/` ; (b) le site ne construit plus Flash ; (c) un seul `mise.toml` et un seul `build.hxml`, pour le JS. `project.xml`, `src/flash` et les `#if flash` des bibliothèques restent : on doit pouvoir relancer Flash si besoin. |
| 2 | Sauvegardes Ruffle | Lues une fois et converties, sur `rockfaller.cmnemoi.com`. GitHub Pages est désactivé : pas de redirection depuis l'ancienne adresse. |
| 3 | Adresses | Le jeu à `/`. `/pixi/game.html` redirige vers `/`, avec ses paramètres. La démo `/pixi/` n'est construite que pour les tests. |
| 4 | Hors ligne | Le service worker met tout le jeu en cache à l'installation. Écrit à la main, sans Workbox : le site n'est pas construit par Vite. |
| 5 | Affichage | Plein écran, repli `standalone`. Portrait. Le canevas garde ses proportions (640 × 768) dans les zones sûres. |
| 6 | Extras | `navigator.storage.persist()`, Wake Lock en partie, bouton « Installer » (et instructions sur iPhone), captures pour la fenêtre d'installation. Pas de raccourcis ni de partage. |
| 7 | Manifeste | `lang: fr`, « Rockfaller Journey », nom court « Rockfaller », couleur `#05060b` (la nuit de la page d'origine). Les icônes sont celles de Motion-Twin, retrouvées dans l'historique (`assets/img/iOS`). |

## Règles

### Adresses

`{#pwa::game-at-root}`
Le jeu PixiJS s'ouvre à `/`. La version Flash a été jouable à `/flash/` jusqu'à l'étape (b) : le site ne la construit plus.

`{#pwa::old-address-redirects}`
`/pixi/game.html?lang=en` ouvre `/?lang=en` : les liens déjà partagés gardent leur langue.

`{#pwa::language-chosen}`
Le jeu choisit sa langue comme le faisait la page Flash : celle de l'adresse (`?lang=`), puis le dernier choix fait par l'adresse, puis la première langue du navigateur que le jeu connaît, puis l'anglais. L'application installée, qui s'ouvre sur `/`, garde ainsi la langue du joueur.

### Sauvegardes Ruffle

`{#pwa::ruffle-save-migrated}`
Ruffle garde le `SharedObject` `rockfaller` (chemin `/`) dans le `localStorage`, sous la clé `<hôte>//rockfaller`, en base64 d'un fichier LSO en AMF3. Le jeu y écrit une seule chaîne, `progress`, le même JSON que la version PixiJS. Au lancement :

- une sauvegarde PixiJS existe : elle gagne, la sauvegarde Ruffle n'est pas lue ;
- sinon, la chaîne `progress` de la sauvegarde Ruffle devient la sauvegarde PixiJS ;
- pas de sauvegarde Ruffle, ou illisible : le jeu démarre à zéro, sans erreur, et la sauvegarde Ruffle reste intacte.

### Application installable

`{#pwa::installable}`
La page déclare un manifeste valide : `id`, `start_url` et `scope` à `/`, icônes 192 et 512 px (`any` et `maskable`), `apple-touch-icon`. Chrome peut l'installer.

`{#pwa::offline}`
Après une première visite, le jeu se lance et se joue sans réseau. Le service worker met en cache, à son installation, la liste des fichiers du site écrite au build avec leur empreinte. Les requêtes `Range` passent au réseau.

`{#pwa::update-between-games}`
Une nouvelle version se télécharge en fond. Elle s'applique au lancement suivant, jamais en pleine partie : le service worker n'appelle pas `skipWaiting` de lui-même. L'ancien cache est supprimé quand la nouvelle version prend la main.

`{#pwa::original-page}`
La page est celle de Motion-Twin, comme pour la version Flash : fond de nuit, menu (Jouer, Code source, Licence), drapeaux des six langues au-dessus du jeu, pied de page. Le canevas du jeu prend la place du lecteur Ruffle, aux mêmes proportions (640 × 768). Un drapeau recharge le jeu dans sa langue.

`{#pwa::fits-the-screen}`
Dans le navigateur, la page garde la mise en page d'origine, sur téléphone aussi : le jeu prend la largeur de la page, sans défilement horizontal. Installée, l'application ne montre que les drapeaux et le jeu, le plus grand possible hors zones sûres, sans « tirer pour rafraîchir ».

`{#pwa::install-button}`
Quand le navigateur propose l'installation (`beforeinstallprompt`), un bouton discret « Installer » apparaît dans un coin, par-dessus le jeu. Sur iPhone et iPad, hors application installée, un texte explique « Partager, puis Sur l'écran d'accueil ». L'offre part dès que le joueur touche le jeu, et revient au lancement suivant ; plus jamais une fois l'application installée, ou une fois fermée par sa croix.

`{#pwa::screenshots}`
La fenêtre d'installation montre les captures d'origine de Motion-Twin (`www/img/screens`, retrouvées dans l'historique) : cinq en portrait, et une composition de trois en paysage pour les ordinateurs. Le service worker ne les garde pas : elles ne servent qu'en ligne.

`{#pwa::save-kept}`
Le jeu demande `navigator.storage.persist()` au lancement. Un refus ou une absence de cette API ne change rien au jeu. Il ne garde pas l'écran allumé : l'appareil le gère, comme pour toute autre page.

## Étapes

1. PixiJS à `/`, Flash à `/flash/`, redirection de `/pixi/game.html`. Le jeu choisit sa langue. — fait
2. Migration des sauvegardes Ruffle. — fait
3. Le site ne construit plus Flash ni Ruffle ; la démo sort du site déployé. — fait
4. Un seul `mise.toml` (Haxe 4) et `build.hxml`. — fait
5. Manifeste et icônes. — fait
6. Service worker hors ligne, mise à jour entre deux parties. — fait
7. Affichage plein écran et zones sûres. — fait
8. Bouton « Installer », `persist()`, Wake Lock, captures. — fait
