# Mécaniques des niveaux : lave, brouillard, geysers

Feature spec. Suite de la reconstruction des niveaux depuis la vidéo (`tools/levels`).

## Pourquoi

`levels.json` vient d'une partie filmée. L'extraction lit l'image de départ de chaque niveau : elle trouve les roches, les trous, la glace, les bulles et l'or. Elle ne trouve pas trois mécaniques du jeu (`TypeGP` dans `src/server/Common.hx`) :

- **la lave** (`TGMagma`) : une colonne de lave monte dans une colonne tirée au hasard et y reste 3 tours. Elle n'apparaît qu'après le premier coup ;
- **le brouillard** (`TGPattern`) : des nuages couvrent des cases et empêchent d'y jouer. Ils passent d'une zone à la suivante à chaque tour ;
- **les geysers** (`TGGeyser`) : un jet d'eau part d'un bord, sur une ligne, et pousse toute la ligne à chaque tour.

Le jeu a des tutoriels pour la lave (niveau 36) et le brouillard (niveau 96). Il n'en a pas pour les geysers.

`TGBombCiv` et `TGFreeze` ne changent rien au jeu : `SpecialManager.INIT` les ignore. Les bombes à compte à rebours sont des roches placées (`TRBombCiv`), déjà extraites.

## Règles

### La lave se compte, elle ne se place pas

`{#levels.mechanics::magma-count}`

Un niveau a autant d'entrées `TGMagma` que de colonnes de lave visibles en même temps, au plus, pendant toute la partie filmée. Le jeu tire la colonne au hasard : sa position n'est pas extraite. Jusqu'au niveau 120, le jeu ramène ce nombre à 1 (`SpecialManager.MAGMA`).

Une colonne de lave remplit les lignes 6 à 9 d'une colonne, en orange vif, et rien au-dessus de la ligne 5 (`Magma.nextStep`). Le brouillard est orange lui aussi, mais plus pâle, et il n'a pas cette forme : il ne compte pas comme de la lave. Jusqu'à 3 colonnes de lave côte à côte comptent chacune.

### Le brouillard garde ses zones et leur ordre

`{#levels.mechanics::fog-phases}`

Chaque zone de brouillard est un ensemble de cases. La zone `z = 0` couvre la grille au départ. Après chaque tour, le jeu passe à la zone suivante, puis revient à 0 après la dernière (`SpecialManager.PATTERN`). L'extraction écrit chaque case de chaque zone, avec son numéro `z`, dans l'ordre du cycle du jeu.

- Une zone se découvre quand elle reste la même pendant au moins 1,5 s. Les explosions, les combos et le curseur passent plus vite.
- Le cycle part de la première zone montrée. Chaque zone est suivie de celle qui vient le plus souvent après elle dans la vidéo. Une zone vue une seule fois hors du cycle n'en fait pas partie : la première apparition d'une zone peut être ratée (niveau 98).
- Une case appartient à une zone si elle est dans le brouillard sur au moins la moitié des images de cette zone, et pas plus souvent dans une autre zone. Les nuages mettent environ 3 s à s'effacer : ils traînent sur la zone suivante.
- Les cases d'or vides sont jaunes, pas orange (teinte 21 contre 8 à 10) : elles ne sont pas du brouillard.
- Les écrans posés sur la grille assombrie (trésor déterré, victoire) ne comptent pas : la grille y perd les 4 cinquièmes de sa netteté habituelle.

### Les geysers se lisent sur l'image de départ

`{#levels.mechanics::geysers}`

Un geyser au repos montre un demi-cercle d'eau sur le bord gauche ou droit, à la hauteur de sa ligne. L'extraction écrit une entrée `{y, isLeft}` par demi-cercle trouvé sur l'image de départ.

### Chaque niveau se vérifie à l'œil

`{#levels.mechanics::reviewed}`

L'extraction produit, pour chaque niveau qui a une mécanique, une planche d'images (`review_mechanics.py`) : chaque zone de brouillard, le plus de lave visible, et le départ avec ses geysers, les cases détectées entourées, et l'ordre des zones dans la vidéo. Une erreur se corrige dans `overrides.json`, avec la raison (`why`).

Revue du 29 novembre 2026 : les 93 niveaux avec une mécanique ont été vérifiés. 10 corrections : faux brouillard aux niveaux 67 et 85, zones complétées aux niveaux 100, 108, 110, 118, 136 et 143. Les zones des niveaux 163 et 175 viennent d'une lecture de la vidéo à l'œil : au 163, le brouillard est pâle sur la glace ; au 175, il partage les 4 lignes du bas avec la lave.

## Refaire l'extraction

Dans `tools/levels`, avec les vidéos (`download_videos.sh`, 2,8 Go) :

1. `segment_video.py` découpe chaque vidéo en parties.
2. `scan_mechanics.py` lit chaque partie gagnée pour la lave et le brouillard (15 min).
3. `review_mechanics.py` dessine les planches à vérifier.
4. `build_levels.py` écrit `res/data/levels.json`, avec les corrections de `overrides.json`.

## Critères d'acceptation

- Étant donné la partie du niveau 36, alors le niveau a une entrée `TGMagma`.
- Étant donné une image du niveau 96 avec du brouillard sur les colonnes 0 à 3, alors aucune colonne de lave n'est comptée, et les 40 cases de ces colonnes sont dans le brouillard.
- Étant donné les zones vues dans l'ordre A, B, A, B, alors le niveau a deux zones : A avec `z = 0`, et B avec `z = 1`.
- Étant donné les zones vues dans l'ordre A, B, A, puis C, B, A trois fois, alors le cycle est A, C, B.
- Étant donné une zone vue une fois, après le dernier cycle, alors elle ne compte pas.
- Étant donné une zone vue pendant 1 s seulement, alors elle ne compte pas.
- Étant donné une case de la zone précédente qui reste dans le brouillard au début de la zone suivante, alors elle reste dans la zone précédente seulement.
- Étant donné des cases d'or vides pendant la chute des roches (niveau 51), alors elles ne sont pas du brouillard.
- Étant donné l'écran du trésor du niveau 17 au milieu de la partie, alors il ne crée aucune zone.
- Étant donné l'image de départ du niveau 155, alors le niveau a quatre geysers, un côté sur deux : lignes 3 et 5 à droite, lignes 4 et 6 à gauche.
- Étant donné l'image de départ d'un niveau du premier monde, alors le niveau n'a aucun geyser.

## Hors périmètre

- La colonne où la lave monte : le jeu la tire au hasard.
- Les parties perdues : seule la partie gagnée de chaque niveau est lue. Elle montre déjà toutes les zones de brouillard, car elles reviennent à chaque cycle.
- Une zone de brouillard qui n'apparaît jamais dans la partie filmée, par exemple si le niveau est gagné avant. Elle reste inconnue.
