# Publier une version de Teacher Story

Les joueurs installent et mettent à jour le jeu depuis le dépôt **public**
[TeacherStory-releases](https://github.com/TommyDDR/TeacherStory-releases),
qui ne contient aucune source : seulement les paquets compilés, leur empreinte
et le manifest `latest.json` lu par le launcher.

Les versions se publient **depuis ce poste**, avec `tools/publish_release.ps1`
et l'authentification `gh` de la machine : les minutes GitHub Actions du dépôt
privé ne sont pas disponibles, et aucun jeton n'est à créer.

## Prérequis

- AutoIt et SciTE4AutoIt3 (Au3Stripper) installés, `gh` authentifié avec les
  droits d'écriture sur les deux dépôts (`gh auth status`).
- **Double authentification** activée sur le compte GitHub : quiconque peut
  publier dans TeacherStory-releases fait exécuter son code chez tous les
  joueurs.

## Essai à blanc

```
powershell -ExecutionPolicy Bypass -File tools\publish_release.ps1 -Version 0.2.0 -DryRun
```

Tout est contrôlé et construit, rien n'est publié ni tagué : paquet dans
`dist\`, scripts fusionnés dans `build\stripped\`. Possible depuis une branche
ou un arbre modifié (le script le signale).

## Publier

```
git checkout main
git pull
powershell -ExecutionPolicy Bypass -File tools\publish_release.ps1 -Version 0.2.0 -Notes "Nouveautés..."
```

Le script :

1. refuse une branche autre que `main`, un arbre non propre, un `main` différent
   de `origin/main`, une version déjà taguée ou publiée, ou inférieure à la
   dernière publiée ;
2. rejoue Au3Check (jeu et launcher) et la suite de tests en x86 et en x64 ;
3. construit le paquet (`tools/build_release.ps1`) et vérifie qu'il ne contient
   aucune source ;
4. demande de **retaper la version** pour confirmer, puis :
   - pose et pousse le tag annoté `v0.2.0` (message = notes de version) ;
   - crée la release **privée** `v0.2.0` ici : paquet + scripts fusionnés ;
   - crée la release **publique** `v0.2.0` : paquet, `.sha256`, `latest.json`.
     Dès qu'elle existe, les launchers des joueurs proposent la mise à jour ;
   - vérifie que le manifest publié annonce bien la nouvelle version.

Notes de version (affichées par le launcher, « Mettre à jour / Plus tard ») :
`-Notes`, sinon les titres des PR mergées depuis la version précédente.

Les versions suivent `x.y.z` et ne font que croître : une version publiée ne se
republie jamais. Une version défectueuse se corrige en publiant vite la
suivante ; supprimer la release publique ne ramène pas en arrière les joueurs
déjà mis à jour (le launcher n'installe jamais une version plus ancienne).

## Tester une mise à jour en local

Construire deux versions, la seconde avec `-BaseUrl` vers le dossier `dist` :

```
powershell -ExecutionPolicy Bypass -File tools\build_release.ps1 -Version 0.2.1 -Notes "Test" -BaseUrl C:\dev\codex\TeacherStory\dist
```

puis, dans l'installation à mettre à jour, un `launcher.ini` :

```
[update]
manifest_url=C:\dev\codex\TeacherStory\dist\latest.json
```

## Retrouver la ligne d'un crash

Une erreur fatale AutoIt cite un numéro de ligne (`Line 12345`). Il désigne la
ligne du **script fusionné** de la version concernée, attaché à la release
privée correspondante : `TeacherStory-x.y.z-stripped.au3` pour le jeu,
`TeacherStory-x.y.z-launcher-stripped.au3` pour le launcher. Ces fichiers sont
le code source complet : ils ne quittent jamais ce dépôt privé.
