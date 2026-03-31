# Session Notes

- Par defaut, tout nouvel element a placer va dans la classe 2.
- Si une autre salle est voulue, l'utilisateur la precise explicitement.

- Convention spatiale utilisateur :
- `fond de la classe` = ligne isometrique en haut a droite
- `droite de la classe` = ligne isometrique en bas a droite
- `fond a droite` = bord droit orthogonal, vers le milieu vertical

- Architecture actuelle :
- `g_tScene` contient 3 paires de coordonnees de salle
- `SCENE_ROOM_X/Y` = salle active pour grille, tables, chaises, eleves, camera
- `Render_DrawRoomsToGraphics()` dessine les decors fixes avec `ROOM_1`, `ROOM_2`, `ROOM_3`, pas avec la salle active

- Tables :
- la variante depend de `SCENE_ACTIVE_CLASSROOM`
- `table1.png`, `table2.png`, `table3.png`

- Etat du projet :
- beaucoup d'assets decoratifs ont ete ajoutes dans `src/main.au3`
- avant un nouveau placement, relire le bloc `Render_DrawRoomsToGraphics()`

- Extractions FLA deja faites :
- `docs/autres_images/gfx 5.0`
- `docs/autres_images/gfxfla`
- `docs/autres_images/persos anims`
- `docs/autres_images/gfx/bus`
- `docs/autres_images/gfx/bus stop`
- `copie.fla` n'a pas donne d'images extractibles avec la methode utilisee

- Point de vigilance :
- toujours reprendre sur l'etat reel de `src/main.au3`, pas sur des positions memorisees a la main
