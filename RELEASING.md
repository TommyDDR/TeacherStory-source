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

## Avant de publier

1. Merger dans `main` les pull requests à inclure.
2. Avoir un arbre propre, sans modification non commitée (au besoin,
   `git stash push <fichier>` avant, `git stash pop` après).
3. Si le schéma de `savegame.db` a changé, vérifier que sa migration est écrite
   (« Database Rule » de [AGENTS.md](AGENTS.md)).
4. Vérifier que `tools/release/save_integrity.key` est présent. Ne jamais le
   remplacer : une nouvelle clé rendrait illisibles les sauvegardes des joueurs.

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
   aucune source ; le build échoue si `assets\` contient un fichier que le jeu
   ne charge jamais (`tools/check_assets.ps1`, lançable seul : il liste ces
   fichiers) ;
4. demande de **retaper la version** pour confirmer, puis :
   - pose et pousse le tag annoté `v0.2.0` (message = notes de version) ;
   - crée la release **privée** `v0.2.0` ici : paquet + scripts fusionnés ;
   - crée la release **publique** `v0.2.0` : paquet, `.sha256`, `latest.json`.
     Dès qu'elle existe, les launchers des joueurs proposent la mise à jour ;
   - vérifie que le manifest publié annonce bien la nouvelle version.

Notes de version (affichées par le launcher, « Mettre à jour / Plus tard ») :
`-Notes`, sinon les titres des PR mergées depuis la version précédente.
`-NotesEn` et `-NotesEs` les remplacent pour les joueurs en anglais et en
espagnol ; sans elles, ils voient les notes en français.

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

## Rapports de crash

Quand le jeu plante, le launcher le détecte (erreur fatale AutoIt sur la sortie
du jeu, lancé avec `/ErrorStdOut`, ou code de sortie non nul) et propose au
joueur d'envoyer un rapport, avec quelques mots facultatifs sur ce qu'il
faisait et un contact.

Le rapport est un zip créé dans `%LOCALAPPDATA%\TeacherStory\reports\`, nommé
`TeacherStory-crash-<version>-<AAAAMMJJ-HHMMSS>.zip`, puis envoyé au serveur
des rapports (voir [Réception des rapports](#réception-des-rapports)) :

- `report.json` : version du jeu et du launcher, Windows, langue, horodatage, code de
  sortie, message d'erreur, texte et contact du joueur (format décrit en tête
  de `src/BugReport.au3`) ;
- `game.log` et son archive `game.1.log`, `launcher.log` ;
- `savegame.db` (et `savegame.db-wal` s'il existe) si le joueur a coché la case.

Ni le message ni les journaux ne contiennent de chemin complet : le dossier du
profil Windows y est remplacé par `%USERPROFILE%`. Pour rejouer une sauvegarde
reçue, la copier avec son `-wal` à la racine du dépôt (après avoir mis la
sienne de côté).

Le message d'un crash ressemble à :

```
"TeacherStoryGame.exe" (41234) : ==> Variable used without being declared.:
```

Un code de sortie sans message (`0xC0000005`, par exemple) est un crash natif
(DLL, mémoire) ou un jeu tué par le joueur : `game.log` dit ce qui précédait.

## Signalements en jeu

Sans crash, le joueur signale un bug par **F12** ou par le bouton « Signaler un
bug », à gauche des boutons Musique / Sons. Le jeu se met en pause pendant la
saisie, puis l'envoi. Le rapport est créé dans le même dossier, nommé
`TeacherStory-player-<version>-<AAAAMMJJ-HHMMSS>.zip`, puis envoyé de la même
façon :

- `report.json` : mêmes clés qu'un crash, plus la description et le contact
  laissés par le joueur, et l'état du jeu au moment de l'appui (scène, écran,
  mission, cours, tour, FPS) ;
- `screenshot.png` : le backbuffer du jeu tel qu'il était affiché, jamais une
  capture de l'écran ;
- `game.log`, `game.1.log`, `launcher.log` ;
- `savegame.db` si le joueur a coché la case : copie cohérente faite par
  SQLite (journal WAL compris, pas de `-wal` à part), sans enregistrer la
  partie en cours. Elle se rejoue seule à la racine du dépôt.

## Réception des rapports

Avant l'envoi, le joueur voit la liste de ce qui partira et confirme par
« Envoyer le rapport ». Le jeu ou le launcher poste alors le zip au Worker
Cloudflare des rapports ([worker/README.md](worker/README.md)), qui :

- range le zip dans un bucket R2 privé, 180 jours ;
- crée dans ce dépôt une issue avec le label `bug-joueur` : titre tiré de la
  description (`Crash : ...` pour un crash), corps avec versions, Windows,
  scène, mission, message d'erreur, texte du joueur et lien de téléchargement
  du zip, protégé par un jeton.

Envoyé, le zip est supprimé du poste du joueur, qui reçoit une référence de
8 caractères, la même que dans l'issue. Si l'envoi échoue (pas de connexion,
délai dépassé, trop d'envois, plus de 10 Mo, serveur en panne, rapport refusé),
la fenêtre reste ouverte et propose de réessayer ; un rapport trop gros peut
partir sans la sauvegarde. À la fermeture, le zip reste dans `reports\`, le
dossier s'ouvre et le joueur peut l'envoyer lui-même. Un envoi annulé supprime
le zip. Le journal note le code HTTP ou l'erreur réseau de chaque échec.

Les issues sont créées au nom du propriétaire du jeton GitHub du Worker, qui
n'en est donc pas notifié : les suivre avec le filtre `label:bug-joueur`.

## Retrouver la ligne d'un crash

Le numéro entre parenthèses n'est **pas** la ligne du script fusionné de la
version (`TeacherStory-x.y.z-stripped.au3`) : Aut2Exe compile le script sans
ses lignes vides, ses commentaires ni ses `#pragma`, et une instruction coupée
par ` _` n'y compte que pour une ligne. L'écart varie d'un endroit à l'autre
(52 lignes vers le milieu du script de la 0.1.1). Pour retrouver la ligne :

```
powershell -ExecutionPolicy Bypass -File tools\crash_line.ps1 -Version 0.2.0 -Line 41234
```

Le script prend le script fusionné dans `build\stripped\`, sinon le télécharge
depuis la release privée `v0.2.0`, rejoue la numérotation d'Aut2Exe et affiche
la ligne fautive, sa fonction et quelques lignes autour. `-Launcher` vise le
script du launcher, `-Script <chemin>` un script quelconque.

Les scripts fusionnés sont attachés à la release privée de chaque version :
`TeacherStory-x.y.z-stripped.au3` pour le jeu,
`TeacherStory-x.y.z-launcher-stripped.au3` pour le launcher. Ce sont le code
source complet : ils ne quittent jamais ce dépôt privé.
