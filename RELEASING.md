# Publier une version de Teacher Story

Les joueurs installent et mettent à jour le jeu depuis le dépôt **public**
[TeacherStory-releases](https://github.com/TommyDDR/TeacherStory-releases),
qui ne contient aucune source : seulement les paquets compilés, leur empreinte
et le manifest `latest.json` lu par le launcher. Tout est produit par le
workflow `.github/workflows/release.yml` de ce dépôt privé.

## Une fois pour toutes

1. **Double authentification** activée sur le compte GitHub : quiconque peut
   pousser un tag ici ou publier dans TeacherStory-releases fait exécuter son
   code chez tous les joueurs.
2. **Secret `RELEASES_TOKEN`** : jeton *fine-grained*
   (Settings → Developer settings → Personal access tokens → Fine-grained tokens) :
   - *Repository access* : **Only select repositories** → `TeacherStory-releases` ;
   - *Permissions* → *Repository permissions* → **Contents : Read and write** ;
   - expiration : un an au plus, noter la date de renouvellement.

   Puis, sans le coller ailleurs :

   ```
   gh secret set RELEASES_TOKEN --repo TommyDDR/TeacherStory
   ```

## Publier

1. `main` à jour, CI verte.
2. Tag **annoté** : son message devient les notes de version affichées par le
   launcher (« Mettre à jour / Plus tard »). Sans message, les notes reprennent
   les titres des PR mergées depuis la version précédente.

   ```
   git checkout main
   git pull
   git tag -a v0.2.0 -m "Nouveautés de la version..."
   git push origin v0.2.0
   ```

3. Suivre le run *Release* dans l'onglet Actions. Il refuse un tag qui ne
   pointe pas sur `main` ou une version déjà publiée, rejoue Au3Check et les
   tests, construit le paquet (`tools/build_release.ps1`), vérifie qu'il ne
   contient aucune source, puis publie :
   - la release **privée** `v0.2.0` ici : paquet + scripts fusionnés ;
   - la release **publique** `v0.2.0` : paquet, `.sha256`, `latest.json`.
     Dès qu'elle existe, les launchers des joueurs proposent la mise à jour.

Les versions suivent `x.y.z` et ne font que croître : une version publiée ne se
republie jamais. Une version défectueuse se corrige en publiant vite la
suivante ; supprimer la release publique ne ramène pas en arrière les joueurs
déjà mis à jour (le launcher n'installe jamais une version plus ancienne).

## Essai à blanc

Actions → *Release* → *Run workflow* → version `x.y.z`. Tout est construit et
contrôlé, rien n'est publié ; le paquet et les scripts fusionnés sont dans les
artefacts du run (30 jours).

En local, sans GitHub :

```
powershell -ExecutionPolicy Bypass -File tools\build_release.ps1 -Version 0.2.0 -Notes "..."
```

Pour tester une mise à jour de bout en bout sur sa machine : `-BaseUrl` vers le
dossier `dist`, et dans l'installation à mettre à jour un `launcher.ini` :

```
[update]
manifest_url=C:\chemin\vers\dist\latest.json
```

## Retrouver la ligne d'un crash

Une erreur fatale AutoIt cite un numéro de ligne (`Line 12345`). Il désigne la
ligne du **script fusionné** de la version concernée, attaché à la release
privée correspondante : `TeacherStory-x.y.z-stripped.au3` pour le jeu,
`TeacherStory-x.y.z-launcher-stripped.au3` pour le launcher. Ces fichiers sont
le code source complet : ils ne quittent jamais ce dépôt privé.

## Mettre à jour SciTE4AutoIt3 dans la CI

Le workflow télécharge l'installeur de SciTE4AutoIt3 (qui fournit Au3Stripper)
et refuse une empreinte différente de `SCITE_SHA256`. Si une nouvelle version
sort, le run échoue avec l'empreinte reçue : vérifier la publication sur
autoitscript.com, mettre à jour `SCITE_SHA256` dans `release.yml` sur une
branche, lancer l'essai à blanc sur cette branche (*Run workflow* → choix de la
branche), puis merger.
