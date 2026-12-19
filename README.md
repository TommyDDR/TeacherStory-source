# Teacher Story

Portage en AutoIt du jeu Teacher Story : gestion de classe au tour par tour,
en vue isométrique, rendu GDI+ avec double buffering.

Le jeu est en français, anglais et espagnol.

## Jouer

Télécharger le launcher depuis les
[releases](https://github.com/TommyDDR/TeacherStory-releases/releases/latest).
Il installe le jeu et le met à jour automatiquement.

## Lancer depuis les sources

1. Installer [AutoIt](https://www.autoitscript.com/site/autoit/downloads/)
   3.3.16 ou plus récent, et de préférence l'éditeur SciTE4AutoIt3 proposé sur
   la même page.
2. Cloner le dépôt.
3. Ouvrir `src/main.au3` avec SciTE et lancer avec F5, ou faire un clic droit
   sur `src/main.au3` > Run Script.

Les DLL SQLite (x86 et x64) sont fournies dans `src/`. La sauvegarde
(`savegame.db`) est créée au premier lancement.

## Tests

Lancer `tests/run_all.au3` avec AutoIt.

## Organisation

- `src/` : code du jeu (point d'entrée `main.au3`)
- `assets/` : images, sons, polices
- `lang/` : textes fr / en / es (voir [lang/README.md](lang/README.md))
- `tests/` : tests automatisés
- `tools/` : outils de build, de release et de traduction
- `launcher/` : launcher et mise à jour automatique
- `worker/` : réception des rapports de bug, un Cloudflare Worker (voir
  [worker/README.md](worker/README.md))

Publier une version : voir [RELEASING.md](RELEASING.md).

## Licence

Assets : voir [assets/LICENSE.txt](assets/LICENSE.txt) (CC BY-NC-SA 4.0).
