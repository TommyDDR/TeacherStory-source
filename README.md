# Teacher Story - Codex Agent Project

This project contains everything needed to configure an AI coding agent (Codex-style)
to build the game **Teacher Story** in AutoIt.

## Goal
Create an isometric, turn-based classroom management game using:
- AutoIt
- GDI+ (_GDIPlus_*)
- Double buffering for performance

## Structure
- AGENTS.md → Instructions for the coding agent
- GAME_SPEC.md → Full game design
- TASKS.md → Step-by-step roadmap
- /assets → Game assets (to be filled)
- /src → Source code

## Usage
1. Plug this repo into your coding agent (Codex / similar)
2. Start with TASKS.md
3. Let the agent implement step by step

## Publier une version

`tools/publish_release.ps1` fait tout : contrôles, tests, build, tag et
publication. Dès que la release publique existe, le launcher des joueurs propose
la mise à jour. Prérequis et procédure complète : [RELEASING.md](RELEASING.md).

### Avant de publier

1. Merger dans `main` les pull requests à inclure.
2. Avoir un arbre propre, sans modification non commitée (au besoin,
   `git stash push <fichier>` avant, `git stash pop` après).
3. Si le schéma de `savegame.db` a changé, vérifier que sa migration est écrite
   (« Database Rule » de [AGENTS.md](AGENTS.md)).
4. Vérifier que `tools/release/save_integrity.key` est présent. Ne jamais le
   remplacer : une nouvelle clé rendrait illisibles les sauvegardes des joueurs.

### Essai à blanc (facultatif)

Contrôles, tests et build, sans rien publier. Possible depuis une branche.

```powershell
powershell -ExecutionPolicy Bypass -File tools\publish_release.ps1 -Version x.y.z -DryRun
```

### Publication

À lancer dans un terminal interactif, avec une version supérieure à toutes
celles déjà publiées :

```powershell
git checkout main
git pull
powershell -ExecutionPolicy Bypass -File tools\publish_release.ps1 -Version x.y.z -Notes "Texte FR" -NotesEn "English text" -NotesEs "Texto ES"
```

Le script :

1. contrôle le dépôt : `main` propre et égal à `origin/main`, version jamais
   publiée ;
2. lance Au3Check, puis les tests en x86 et en x64 ;
3. construit le paquet et vérifie qu'il ne contient aucune source ;
4. demande de **retaper la version** : c'est la dernière occasion d'annuler ;
5. pousse le tag `vx.y.z`, crée la release privée, puis la release publique ;
6. vérifie que `latest.json` annonce la nouvelle version.

Sans `-Notes`, les notes reprennent les titres des pull requests mergées depuis
la version précédente. Sans `-NotesEn` ou `-NotesEs`, les joueurs de ces langues
voient les notes en français.

**Irréversible** : une version publiée ne se republie jamais, et supprimer la
release publique ne ramène pas en arrière les joueurs déjà mis à jour. Une
version défectueuse se corrige en publiant vite la suivante.

### Worker des rapports de bug

Il se déploie à part, avec `npx wrangler deploy` depuis `worker/` : voir
[worker/README.md](worker/README.md).
