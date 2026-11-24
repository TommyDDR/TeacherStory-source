# Fichiers de langue

Le jeu se joue en français, en anglais et en espagnol. Le joueur choisit sa
langue avec les drapeaux de la rangée du bas du hub, à gauche de la zone de
jeu. Le
changement est immédiat.

Le français est la langue de référence. Tout texte absent d'une autre langue
s'affiche en français : une traduction incomplète ne casse donc rien.

## Contenu d'un dossier `lang/<code>/`

| Fichier | Contenu | Format |
|---|---|---|
| `ui.txt` | Interface, dialogues, tutoriel | `Cle=texte`, une entrée par ligne |
| `random.txt` | Phrases tirées au hasard (cours, répliques) | `groupe:` puis une entrée par ligne indentée |
| `data.txt` | Noms et descriptions des skills, objets, états, assistants, etc. | `table.id.colonne=texte`, le texte français en commentaire au-dessus |

Le français n'a pas de `data.txt` : ses données sont dans le seed
(`src/SaveSchema.au3`).

## Ce qui vient de l'original

`tools/convert_resources.py` génère la première partie de `ui.txt` et de
`random.txt` à partir des textes du jeu d'origine (`docs/textes/`). Le relancer
ne perd rien : la section `# ENTREES MANUELLES` de `ui.txt`, la section
`# GROUPES MANUELS` de `random.txt` et les traductions déjà faites sont
gardées.

```
python tools/convert_resources.py          # fr, en et es
python tools/convert_resources.py en       # une seule langue
```

## Traduire

1. Afficher ce qui reste à traduire :

   ```
   python tools/audit_l10n_coverage.py        # résumé en + es
   python tools/audit_l10n_coverage.py en -v  # liste détaillée
   ```

2. Clés d'interface : recopier la ligne de `lang/fr/ui.txt` dans la section
   `# ENTREES MANUELLES` de la langue, puis traduire le texte après le `=`.
   Groupe de tirage absent : le recopier dans la section `# GROUPES MANUELS`
   de `random.txt`.
3. Données : remplir la valeur vide après le `=` dans `data.txt`.
4. Relancer l'audit. Il doit finir sans « jetons différents du français ».

### À garder tels quels

- `::nom::` : valeur insérée par le jeu (prénom, nombre…). Mêmes jetons que le
  français, dans l'ordre voulu par la langue.
- `{xp}`, `{budget}`, `{life}`… : icônes dans le texte.
- `%groupe%` (dans `random.txt`) : renvoi vers un autre groupe de tirage.
- `[0xRRGGBB]` : couleur du texte qui suit. `**texte**` : gras.
- `|` : séparateur entre titre et corps d'une popup, ou entre lignes.

### À éviter

Les polices du jeu n'ont ni guillemets typographiques (`‘ ’ “ ”`), ni
caractère de points de suspension (`…`), ni `º`, ni fractions (`¼`). Utiliser
`'`, `"`, `...`, `°` (« n.° ») et des chiffres.

## Textes du launcher

Le launcher doit fonctionner sans le dossier du jeu : il ne lit pas `lang/`, ses
textes (`Launcher_*` et `BugReport_*` de `ui.txt`) sont embarqués dans l'exe.
Après en avoir changé un, régénérer `launcher/LauncherTextsData.au3` :

```
"C:\Program Files (x86)\AutoIt3\AutoIt3.exe" tools\dump_launcher_texts.au3
```

Le test `tests/test_launcher_texts.au3` échoue tant que ce fichier n'est pas à
jour.

## Après une modification du seed

Une colonne traduisible ajoutée ou retirée dans `src/SaveSchema.au3`
(`$SAVE_L10N_COLUMNS`), ou une ligne de donnée ajoutée, demande de régénérer
les `data.txt`. Les traductions déjà saisies sont gardées :

```
"C:\Program Files (x86)\AutoIt3\AutoIt3.exe" tools\dump_l10n_data.au3
```

Le test `tests/test_languages.au3` échoue tant que les `data.txt` ne
correspondent plus au seed.
