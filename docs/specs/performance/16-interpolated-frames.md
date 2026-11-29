# Images interpolées

Décision du 29 novembre 2026 : le jeu garde ses 30 pas par seconde, et l'écran reçoit des images à sa propre fréquence. Entre deux pas, la couche h2d dessine chaque tuile entre sa place au pas précédent et sa place au pas en cours.

## Pourquoi

Le jeu avance par pas de 1/30 s, et la boucle ne dessine qu'une image par pas (`html5.h2d::loop-at-stage-rate`). À 60 Hz ou 120 Hz, le mouvement reste à 30 images par seconde.

Passer la logique à 60 pas par seconde demandait de diviser par 2 chaque vitesse comptée par pas dans le code partagé : particules, popups, délais. Interpoler ne touche que la couche h2d, et donne 60, 120 ou 144 images par seconde.

## Ce qui change

- Chaque commande de dessin garde aussi la place de sa tuile au pas précédent : sa matrice et son alpha.
- Entre deux pas, la couche dessine chaque commande entre ces deux places, selon le temps écoulé depuis le pas.
- La texture, la découpe, la couleur et le mode de fusion restent ceux du pas en cours : une animation image par image reste à 30.
- L'image a un pas de retard : 33 ms. À l'instant d'un pas, la couche dessine la place du pas précédent, puis va vers la nouvelle.

## Le propriétaire d'une tuile

`{#html5.h2d::placement-follows-its-owner}`

Une commande retrouve sa place précédente chez son propriétaire : l'élément de batch pour un `SpriteBatch` non statique, le drawable sinon. Un drawable qui dessine plusieurs tuiles (texte, `TileGroup`, batch statique) les numérote dans l'ordre de dessin.

L'ordre des commandes ne suffit pas : retirer une particule du milieu d'un batch décale toutes les suivantes. Chacune glisserait vers la place de sa voisine.

### Critères d'acceptation (Node)

- Étant donné un bitmap dessiné à x = 10, puis à x = 20 au pas suivant, alors sa commande va de 10 à 20.
- Étant donné un batch de deux éléments dont on retire le premier, alors le second garde sa propre place précédente.

## Ce qui ne glisse pas

`{#html5.h2d::new-or-jumping-tile-snaps}`

Une tuile qui n'était pas dessinée au pas précédent apparaît à sa place, sans glisser. Une tuile qui bouge de plus d'un quart de la largeur de l'écran en un pas saute aussi : c'est un objet replacé ou réutilisé, pas un mouvement.

Le quart de l'écran est un réglage : à revoir si un mouvement rapide saute, ou si un objet réutilisé glisse.

### Critères d'acceptation (Node)

- Étant donné un bitmap ajouté à la scène, alors sa première commande part de sa place actuelle.
- Étant donné un bitmap déplacé de la moitié de l'écran en un pas, alors sa commande part de sa nouvelle place.

## La boucle dessine entre deux pas

`{#html5.h2d::draw-between-steps}`

La boucle du jeu tourne toujours 30 fois par seconde (`html5.h2d::loop-at-stage-rate`). Aux autres rafraîchissements, `hxd.System` demande à `h3d.Engine` une image entre deux pas, avec la part écoulée de l'intervalle : de 0 à 1. Le jeu ne voit rien : son code ne change pas.

Si aucune commande ne bouge entre les deux pas, la couche ne redessine pas : un écran immobile reste à 30 images par seconde, et la batterie ne paie pas pour rien.

### Critères d'acceptation (Node, horodatages simulés)

- Étant donné un écran à 120 Hz, alors en une seconde la boucle tourne 30 fois, et les images entre deux pas sont 90, aux parts 0,25, 0,5 et 0,75.
- Étant donné un écran à 60 Hz, alors les images entre deux pas sont 30, à la part 0,5.
- Étant donné un écran à 30 Hz, alors il n'y a aucune image entre deux pas.
- Étant donné une scène où rien ne bouge, alors aucune image entre deux pas n'est dessinée.

## Budgets

`html5.perf::no-identical-frame` (`10-budgets.md`) change : à 60 Hz, un écran où quelque chose bouge rend 60 images par seconde ; un écran immobile en rend 30. Une image entre deux pas ne construit pas de commandes : elle ne fait que mélanger deux matrices par commande, et n'alloue rien.

## Risques

- Coût : 2 rendus PixiJS de plus par pas à 60 Hz, 4 à 120 Hz. À mesurer avec `?perf` sur un téléphone modeste.
- Latence : 33 ms de plus entre un geste et l'image.
- Une rotation de plus d'un quart de tour en un pas se mélange mal : la matrice se tasse au milieu. Les tweens du jeu tournent sur plusieurs pas.

## Lots

Les trois lots sont faits : `cmnemoi/h3d` `0.2.0`, épinglé par `libs.hxml` seulement. Le build Flash reste sur `0.1.1`, à 30 images par seconde. Mesures : `08-audit.md`.

1. Les commandes gardent leur place précédente (`placement-follows-its-owner`, `new-or-jumping-tile-snaps`). Le rendu ne change pas encore.
2. La boucle et le moteur dessinent entre deux pas (`draw-between-steps`).
3. Le jeu prend le nouveau commit du fork ; les budgets et l'audit suivent.
