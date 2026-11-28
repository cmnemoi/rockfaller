# 60 images par seconde et plus : analyse d'impact et plan

Analyse du 28 novembre 2026, sur le commit `4055a5e`. Suite de l'audit [`html5-performance.md`](html5-performance.md) et de son plan [`html5-performance-plan.md`](html5-performance-plan.md).

## La demande

Le jeu doit afficher au moins 60 images par seconde, et autant que l'écran de l'appareil en permet : 90, 120 ou 144 Hz.

## En bref

**Rendre plus d'images ne suffit pas : il faut que le jeu bouge plus souvent.** La logique avance par pas de 1/30 s, et rien ne bouge entre deux pas. Rendre 60 images par seconde aujourd'hui, c'est montrer chaque image deux fois. Le lot 5 du plan de performance a justement supprimé ces doublons.

Il y a deux façons de faire bouger le jeu plus souvent :

- **A. Faire avancer la logique 60 fois par seconde.** Le jeu y a été préparé à moitié : ses durées suivent `Settings.FPS`, et une ligne commentée `FPS = 60` existe. Mais ses vitesses, ses particules et ses animations sont écrites par pas. Il faudrait reprendre une centaine d'endroits du code partagé, ce qui change le SWF et risque de changer le gameplay. Et cela ne donne que 60, pas 120.
- **B. Interpoler entre deux pas, dans la couche.** La logique reste à 30 pas par seconde, comme Flash. Entre deux pas, chaque image montre les objets à mi-chemin, à la cadence de l'écran : 60, 90, 120 ou 144 Hz. Le code du jeu ne change pas. Le prix : environ 33 ms de latence de plus entre un geste et son affichage, et quelques cas où un objet « téléporté » glisserait au lieu de sauter, à détecter.

**Recommandation : B.** C'est aussi le choix de Kadokadeo, qui interpole ses jeux Flash à 32 pas par seconde ([`flash-port`](https://github.com/eternaltwin/kadokadeo/tree/main/.opencode/skills/flash-port)). Il demande une décision : la règle de parité de [`html5-migration.md`](html5-migration.md) doit admettre des images entre les pas.

## Ce que « 60 images par seconde » veut dire ici

| | Aujourd'hui | Avec A | Avec B |
|---|---|---|---|
| Pas de logique par seconde | 30 | 60 | 30 |
| Images rendues par seconde | 30 | 60 | celle de l'écran : 60, 90, 120 ou 144 |
| Images où quelque chose a bougé | 30 | 60 | celle de l'écran |
| Animations image par image de la SpriteLib | 30 | 30 (ralenties de moitié pour garder leur vitesse) | 30 (elles changent d'image à chaque pas) |
| Latence d'un geste jusqu'à l'écran | jusqu'à 1 pas (33 ms) | jusqu'à 1 pas (17 ms) | jusqu'à 2 pas (67 ms) |

Les animations image par image (la taupe, le grappin, les effets dessinés) sont dessinées à 30 images par seconde dans le SWF. Aucune des deux voies ne les rend plus fluides : il n'existe pas d'image intermédiaire. Ce qui gagne en fluidité, c'est tout ce qui se déplace, tourne, grandit ou s'efface : les pierres qui tournent et tombent, les particules, les fenêtres qui glissent, le défilement de la carte, les bulles du tutoriel.

## Mesures de départ

- **Téléphone Android de test, Chrome** : 30 images par seconde partout. L'image la plus longue dure 35 à 36 ms. Le JavaScript prend 2 à 7 ms par image, pas de logique compris. 5 à 6 appels GPU par image, aucun changement de cible.
- **Apple M5, Chrome** : 1,7 à 2,5 ms de JavaScript par image, pas compris.
- Le GPU n'est plus une limite : 5 à 9 appels par image, et une image de 640 × 768 pixels.

Ce qui manque : le coût d'une image **rendue sans pas de logique**, sur téléphone. C'est le premier lot du plan.

## Voie A : la logique à 60 pas par seconde

### Ce qui suit déjà la cadence

- Les durées : `Settings.FPS` apparaît 230 fois dans le code du jeu (`FX.hx` 57 fois, `TutoManager` 29, `Game` 15…). Exemple : `delayer.addFrameBased(…, Settings.FPS / 4)`.
- Les tweens `Tweenie` : leurs durées sont en millisecondes, converties par la cadence du processus (`baseFps`).
- `application.xml` garde en commentaire `fps="60"`, à côté de `fps="30"`. Le jeu a donc tourné à 60 images par seconde pendant son développement.

### Ce qui ne la suit pas

- **Les particules** : dans `FX.hx`, 34 des 53 réglages de particules sont écrits par pas (`dx`, `dy`, `gy`, `frict`, `dr`, `ds`, `fadeOutSpeed`). À 60 pas, une particule vivrait le même temps, mais irait deux fois plus loin, et sa gravité, ajoutée à chaque pas, l'accélérerait quatre fois plus. `mt.deepnight.HParticle` sait intégrer selon le temps (option `HPartTMod`), mais il faut alors changer ses appels dans le jeu (`p.update(true)` devient `p.update(tmod)`).
- **Une soixantaine d'incréments en dur**, dans 14 fichiers : `Rock` (11), `RegenManager` (10), `FX` (10), `LootEarned` (6), `ModuleGoal` (4)… Chacun est à lire : certains sont des mouvements par pas, d'autres non.
- **Les animations de la SpriteLib** avancent d'une image par pas (`AnimManager`, `curFrameCpt += genSpeed * speed`). Elles joueraient deux fois trop vite, à ralentir partout.
- **La cadence des processus** (`Process.baseFps`) vient de la scène Flash en Flash, et vaut 30 en dur dans le build JS.

### Impact

- **Code partagé** : une centaine d'endroits du jeu et de `mt`, à modifier dans les deux builds. Le SWF change ; la règle « SWF identique octet pour octet » ne tient plus, ou chaque changement passe sous `#if js`.
- **Risque sur le gameplay** : moyen à élevé. Un réglage oublié change la vitesse d'un effet, ou un délai du tutoriel. Seule une comparaison image par image avec Ruffle le verrait.
- **Cadence obtenue** : 60, pas plus. 120 pas par seconde doubleraient encore le coût de la logique.
- **Coût** : grand, avec une longue revue visuelle.

## Voie B : interpoler entre deux pas, dans la couche

### Le principe

La logique avance toujours de 30 pas par seconde. À chaque pas, la couche garde les commandes de dessin de ce pas et du précédent. Entre deux pas, à chaque rafraîchissement de l'écran, elle montre les commandes à mi-chemin :

```
pas k-1          pas k            pas k+1
  │───────────────│────────────────│
                  ↑ à 25 %, 50 %, 75 % du pas suivant :
                    l'image montre le pas k-1 → k, à 25 %, 50 %, 75 %
```

Interpoler, c'est montrer l'état entre deux pas déjà calculés. L'image a donc un pas de retard sur la logique : c'est la latence en plus (33 ms). Extrapoler, c'est-à-dire deviner le pas suivant, éviterait ce retard, mais ferait dépasser les objets qui s'arrêtent. C'est écarté.

### Où le faire : les commandes de dessin

L'interpolation se fait sur les commandes de dessin (`RenderContext`), pas sur les sprites du jeu.

- La logique et les tests de clic lisent toujours l'état réel : rien n'écrit dans `x`, `y` ou `rotation`. Kadokadeo a noté le piège inverse, quand le jeu relisait des valeurs interpolées.
- Le parcours de la scène ne se fait qu'une fois par pas. Une image entre deux pas ne coûte que l'interpolation des commandes et le rendu de PixiJS.

Chaque commande connaît sa **source** : le drawable, ou l'élément de lot (une particule), et son rang dans cette source (une lettre d'un texte). Une commande du pas k se compare à celle de la même source au pas k-1 :

| Cas | Ce que montre l'image |
|---|---|
| Même source aux deux pas | La matrice (a, b, c, d, tx, ty) et l'alpha, à mi-chemin |
| Source nouvelle au pas k | L'état du pas k (pas de point de départ) |
| Source disparue au pas k | Rien |
| Découpe ou texture changée (image d'animation, lettre changée) | La découpe du pas k, à la position interpolée |
| Saut de plus de N pixels en un pas (téléportation) | L'état du pas k, sans glissement |
| Retournement (le déterminant change de signe) | L'état du pas k, sans écrasement « papier » |
| Couleur, mode de mélange | Ceux du pas k |

Ces règles reprennent les pièges notés par Kadokadeo : sprites recréés, téléportations, retournements ([pitfalls.md](https://github.com/eternaltwin/kadokadeo/blob/main/.opencode/skills/flash-port/references/pitfalls.md)). Interpoler la matrice terme à terme raccourcit à peine un objet qui tourne : une pierre tourne d'environ 15° par pas, et 0,9 % de taille en moins à mi-chemin ne se voit pas.

### La boucle

`hxd.System` appelle toujours la boucle du jeu 30 fois par seconde (lot 5 du plan de performance). Entre deux appels, à chaque rafraîchissement de l'écran, il demande à la couche de présenter l'image à la fraction de pas écoulée. Un écran fixe (une fenêtre sans animation) ne change pas d'une image à l'autre : la couche ne redessine pas, et la batterie reste ménagée.

### Coût estimé

| Poste | Estimation | À mesurer au lot 0 |
|---|---|---|
| Image sans pas, sur le M5 | 0,5 à 1,5 ms : interpolation de 800 à 1300 commandes, puis PixiJS | oui |
| Même image, sur le téléphone de test | 1,5 à 4 ms, environ 3 fois le M5 au vu des mesures actuelles | oui |
| Charge à 120 Hz sur le téléphone | 90 images de plus par seconde, soit environ 15 à 35 % d'un cœur | oui |
| GPU | 5 à 9 appels et 0,5 mégapixel par image : sans risque | non |
| Ramasse-miettes | V8 met en boîte chaque nombre flottant écrit dans un champ d'objet (voir le lot 6 du plan de performance). Écrire 1300 matrices 120 fois par seconde produirait environ 15 Mo/s de déchets. Il faut écrire les valeurs interpolées dans des tableaux typés, ou directement dans les sommets de PixiJS | oui |

### Impact

- **Code partagé** : aucun. Tout se passe dans `html5/src`. Le SWF ne change pas.
- **Rendu** : à chaque pas, l'image est celle d'aujourd'hui, donc celle de Flash. Entre deux pas, des images nouvelles, qui n'existent pas en Flash. La règle de parité est à amender.
- **Latence** : un pas de plus, soit 33 ms, entre un toucher et l'affichage de son effet. Pour un jeu de réflexion au tour par tour, c'est peu ; à confirmer en jouant.
- **Risque visuel** : un objet téléporté que le seuil ne détecte pas glisserait pendant un pas. À chercher écran par écran.
- **Cadence obtenue** : celle de l'écran. Un appareil trop lent rend moins d'images, mais chacune reste juste : la fluidité baisse sans à-coups.
- **Batterie** : à 120 Hz, environ 4 fois plus de rendus qu'aujourd'hui pendant les mouvements. Rien de plus sur un écran fixe.

## Voie C, écartée : un pas de logique de durée variable

Faire avancer la logique d'une durée variable à chaque image (le `tmod` de Heaps) donnerait la cadence de l'écran sans latence. Mais tout le code du jeu est écrit par pas fixes, et ses états (machine à états, délais, tutoriel) en dépendent. C'est la voie A en bien plus large.

## Comparaison

| | A : logique à 60 Hz | B : interpolation | C : pas variable |
|---|---|---|---|
| Cadence obtenue | 60 | celle de l'écran | celle de l'écran |
| Code du jeu modifié | une centaine d'endroits | aucun | presque tout |
| SWF | change | identique | change |
| Risque sur le gameplay | moyen à élevé | nul | élevé |
| Risque visuel | vitesses à revoir | glissements à détecter | élevé |
| Latence en plus | aucune (moins qu'aujourd'hui) | 1 pas (33 ms) | aucune |
| Coût | grand | moyen | très grand |

## Décisions à prendre

1. **La voie** : B, recommandée.
2. **La règle de parité** de [`html5-migration.md`](html5-migration.md) : « à chaque pas, l'image est celle de Flash ; entre deux pas, la couche interpole les mouvements ». Recommandé.
3. **La cadence par défaut** : celle de l'écran, recommandée. Avec un réglage dans l'adresse (`?fps=30`, `?fps=60`, `?fps=max`), gardé dans le navigateur. Un réglage dans le menu d'options du jeu demanderait une interface qui n'existe pas en Flash : hors périmètre pour l'instant.
4. **Le seuil de téléportation** : un saut de plus de 64 pixels de jeu en un pas, à ajuster pendant la revue visuelle.

## Plan (voie B)

Même méthode que le plan de performance : les règles dans la spec, puis les tests, puis le code. Les tests de budget comptent des choses exactes, pas des durées. Tout reste dans la couche.

### Lot 0 : mesurer la marge sur téléphone — taille S

- `?fps=max` : la couche montre les commandes du dernier pas à chaque rafraîchissement, sans interpoler. Les images sont identiques, mais leur coût est exactement celui d'une image entre deux pas.
- Le compteur `?perf` sépare les images avec pas et les images sans pas, avec le temps JS de chacune.
- Mesure par toi, sur le téléphone : images par seconde, temps JS d'une image sans pas, image la plus longue, sur la carte et en partie.
- **Point d'arrêt** : si une image sans pas coûte plus de 6 ms sur le téléphone, on vise 60 Hz et non le maximum, ou on passe d'abord par le lot 6.

### Lot 1 : la règle — taille S

- Amender la règle de parité de `html5-migration.md`, selon la décision 2.
- Spec `html5-h2d-layer.md` : `html5.h2d::frames-between-steps`, avec les règles du tableau des cas, la latence et le seuil.
- Spec `html5-performance-budgets.md` : `html5.perf::display-rate` (une image par rafraîchissement pendant un mouvement, aucune sur un écran fixe).

### Lot 2 : des commandes qui connaissent leur source — taille M

- `RenderContext` garde les commandes de deux pas (double tampon, sans allocation), et chaque commande note sa source et son rang.
- Tests Node : une source dessinée aux deux pas retrouve sa commande précédente ; une particule ajoutée ou retirée d'un lot ne décale pas les autres ; un texte qui change de lettres garde le rang de chaque lettre.

### Lot 3 : l'interpolation — taille M

- Une fonction pure : deux listes de commandes et une fraction donnent les commandes à présenter, selon le tableau des cas.
- Tests Node, un par ligne du tableau, plus les bornes : fraction 0 (le pas précédent), fraction 1 (le pas courant), saut juste sous le seuil et juste au-dessus, retournement, rotation de 90° en 6 pas.

### Lot 4 : la boucle — taille S

- `hxd.System` : la boucle du jeu 30 fois par seconde ; entre deux appels, la présentation à la fraction écoulée.
- Tests Node, horodatages simulés : à 120 Hz, 30 pas et 120 présentations par seconde, aux fractions 0, 25, 50 et 75 % ; à 60 Hz, 0 et 50 % ; à 144 Hz, des fractions croissantes entre deux pas ; une erreur dans une présentation n'arrête pas la boucle.

### Lot 5 : la présentation dans PixiJS — taille M

- `PixiRenderer` présente les commandes interpolées à chaque rafraîchissement. Les valeurs interpolées vont dans des tableaux typés, pour ne pas produire de déchets.
- Un écran fixe n'est pas redessiné : si aucune commande n'a bougé depuis la dernière présentation, PixiJS ne rend pas.
- Tests Playwright de budget : en partie, une image par rafraîchissement de Chrome headless ; sur une fenêtre fixe, aucun rendu entre deux pas ; toujours 0 changement de cible, et au plus 30 appels GPU.
- Les tests de parité au pixel restent verts : ils dessinent à l'instant d'un pas.

### Lot 6 : revue visuelle — taille M

- La sonde enregistre, au ralenti, les images entre deux pas, pour : les pierres qui tournent, tombent et réapparaissent ; les particules ; le défilement de la carte ; les fenêtres qui glissent ; les bulles et le projecteur du tutoriel ; la fin de niveau.
- Chaque glissement anormal devient un test, puis une règle de saut ou un seuil ajusté.
- Revue par toi, sur le téléphone, à la cadence de son écran.

### Lot 7 : le réglage de cadence — taille S

- `?fps=30`, `?fps=60`, `?fps=max`, gardé dans `localStorage`. Par défaut : selon la décision 3.
- Test Playwright : avec `?fps=60` sur un écran plus rapide, au plus 60 présentations par seconde.

### Lot 8, en option : les sommets écrits directement — taille M

Si le lot 0 ou le lot 5 montrent trop de temps JS ou de ramasse-miettes : écrire les positions interpolées directement dans les sommets des sprites PixiJS, sans passer par leurs objets `Transform`, qui stockent eux aussi des nombres flottants en boîte. C'est l'équivalent du lot 6b du plan de performance.

### Ordre

```
0 ──► 1 ──► 2 ──► 3 ──► 4 ──► 5 ──► 6 ──► 7
                                └──► 8 (si le lot 0 ou 5 le demande)
```

Le lot 0 peut arrêter ou réorienter le reste. Les lots 2 à 5 n'ont aucun effet visible avant le lot 5.

## Risques

- **Glissements de téléportation** non détectés par le seuil : un objet traverse l'écran en un pas. Parade : la revue du lot 6, et une règle de saut par cas trouvé.
- **Latence** : 33 ms de plus. Parade : la mesurer et la ressentir au lot 6. En dernier recours, `?fps=30` la supprime.
- **Charge et batterie** à 120 Hz sur un téléphone modeste. Parade : le point d'arrêt du lot 0, l'écran fixe non redessiné, et le réglage du lot 7.
- **Ramasse-miettes** : les nombres flottants en boîte de V8, à 120 présentations par seconde. Parade : les tableaux typés du lot 5, puis le lot 8.
- **Commandes mal appariées** : une particule interpolée vers la position d'une autre. Parade : l'appariement par source, testé au lot 2.

## Hors périmètre

- Rendre plus fluides les animations image par image : elles n'ont que les images du SWF.
- La logique à 60 pas par seconde (voie A), sauf si la voie B échoue au lot 0.
- Un réglage de cadence dans le menu d'options du jeu.
