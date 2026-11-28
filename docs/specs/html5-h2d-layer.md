# La couche h2d sur PixiJS

Cette spec a déménagé avec son code dans le fork de `h3d` : [`cmnemoi/h3d`, `docs/h2d-on-pixijs.md`](https://github.com/cmnemoi/h3d/blob/rockfaller/docs/h2d-on-pixijs.md) (branche `rockfaller`). Ses tests unitaires y sont aussi : `tests/H2dTest.hx`.

Les règles gardent leurs identifiants (`html5.h2d::*`, `html5.h2d.color::*`, `html5.h2d.interactive::*`…). Dans Rockfaller, les tests Playwright de la page de démo et de la page du jeu les vérifient encore de bout en bout, et `tools/H2dCheck.hx` garde les deux règles qui dépendent de `mt`, jusqu'au dépôt `mt` (voir [`packaging.md`](packaging.md)).
