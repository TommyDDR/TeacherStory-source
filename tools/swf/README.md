# Lecture du bytecode de l'original

Les regles de l'original (Solver, eleve, prof, donnees) ne se lisent fiablement
que dans le bytecode : le decompile `.as` de `docs/swf_extracted/` melange les
cas des `switch` qui partagent un corps, et tronque certaines fonctions.

- `abcdump.py` : desassembleur AVM2. `list` (classes et methodes), `dump <classe> [methode|index]`
  (pseudo-code a `goto`, tables de saut exactes, membres d'enum nommes d'apres `docs/wiki/textes.json`),
  `raw` (p-code brut). La classe `*` vise tout le SWF.
- `abcopt.py <swf> <index...>` : valeurs par defaut des parametres optionnels.
- `dump_all.sh` : regenere `docs/swf_extracted/pcode/` (hors depot, comme le SWF).

Exemple : `python tools/swf/abcdump.py docs/swf_extracted/swf-extracted/client.fr-deobfu.swf dump "logic.Teacher" 4904`

Les identifiants sont obfusques ; la suite donne ceux qui reviennent partout.
Les numeros `[method N]` sont stables.

## Conventions du pseudo-code

- `Lnnn:` étiquette (adresse), `goto Lnnn`, `switch (x.index) { case a, b: goto L… }` : la table de saut réelle.
- `this`, `arg1…` paramètres, `L5…` variables locales, `s0…` valeurs laissées sur la pile entre deux blocs (ternaires, `&&`, `||`).
- `tNNN = …` : valeur figée (résultat d'appel dupliqué, ou `i++` dont on garde l'ancienne valeur).
- `SState.21<Discute>` : membre d'enum, index et nom lus dans `docs/wiki/textes.json`.
- `<function #N>` : fonction locale, imprimée à la suite de la méthode.

## Solver (`logic.xU~`, Solver.txt)

| Identifiant | Sens |
|---|---|
| `\x08#uG` | le prof (logic.Teacher) |
| `Xme_\x01` | liste des élèves |
| `XS;6` | effets en cours (enum `'\x0cb5`, voir plus bas) |
| `lines`, `p\x0e\x7ft\x03` | rangs et colonnes qui portent une table, triés ; `lines[0]` = premier rang |
| `\x14vp!\x03` | places de la salle `{x, j}` |
| `6\x10`\x12\x03` | assistant du cours ; `\x125I\x12(h)` : est-ce lui ? |
| `\x1fwnD\x03` | chouchou `{élève, action}` |
| `$'7y\x03` | dernier élève qui a blessé le prof (Contre attaque) |
| `O\x0eJ|` | élèves battus par l'action en cours (Peggy, Nuke) |
| `M\mE\x02`, `H\x15UE\x01()` | rang courant de l'assistant qui avance |
| `\x14\x1aC(log)` | ajoute un log (`L0g\x08\x02.N`) : pas de règle dedans |
| `random(n)` | 0 à n−1 ; `I\x14\x18(\x03([poids…])` index tiré au poids ; `^UVT\x03(liste)` élément tiré sur son champ `8rO0` |
| `;(\x1ee(élève, dist=1, filtre)` | voisins à distance ordinale ≤ dist (diagonales comprises) |
| `Hrq~\x03(rang, colonne)` | élèves présents d'un rang ou d'une colonne |
| `\x20qS-\x02(place)` | élève assis à cette place |
| méthode 4783 `%\x0ewO` | exécution d'une action du prof (une étiquette par skill) |
| méthode 4779 `\x13+'H` | action d'un élève |
| méthode 4753 `n\x01hi` | tour des états et des effets |
| méthode 4781 `0;!d` | déroulé d'un tour en classe |
| méthode 4788 `t\x13\x06X` | plus aucun élève actif : en remet un en jeu |
| méthode 4793 `ZN8i` | fin de cours |
| méthode 4795 `e-q\x17` | action gratuite : le prof rejoue |

Effets `'\x0cb5` : `.0(élève, tours, _)` Exercice ; `.1(élève, tours)` au coin ; `.2(élève, TAction, tours)` Réfléchis (24), Réconfort (64) ; `.3(élève, état, ancienneté)` minuterie d'état ; `.4(élève|null, liste)` action en plus (Supersonique) ou « rejouez » ; `.6(élève, attentifAuRetour, tours)` sorti de la classe ; `.7(élève, tours)` nouvel élève ; `.8(élève, tours)` main levée ; `.9(objet, tours, pv)` assistant étranger.

## Prof (`logic.Teacher`, Teacher.txt)

| Identifiant | Sens |
|---|---|
| `\x06~7\x13\x03` / `\x18w\x0eX\x03` | self-control / maximum ; `S[bN(n)` l'ajuste |
| `j3` / `b0'{\x03` | temps du cours restant / maximum ; `!j;(n)` l'ajuste |
| `&Q\x01O` | budget ; `d!RK\x03(coût, …)` paie |
| `\x05\x12\x08Z\x03` | niveau (même nom sur un élève et sur une attaque) |
| `}j0\x15\x01` | bonus de dégâts `[Twinoïde, Nuke]` ; `su\x1c\x12()` somme |
| `!O\x15a\x01` | compteur du bonus de note à 0,5 (Coup de pouce, Pichenette) |
| `+!U\x1e\x01` | actions connues `{A;Y: données, CN: recharge}` |
| `v\x12vH\x01(TComp)` | a-t-il cette compétence ? |
| méthode 4904 `^Ne]\x02(action, avecBonus, param)` | dégâts de base → `{4!X dégâts, Y5U critique %, EQv résistance %, JV% type}` |
| méthode 4897 `c\x1ez(attaque, dégâts, élève)` | le prof reçoit un coup |
| méthode 4894 `zj1K\x01` | tirage de la main |
| méthode 4878 `9\x10bV\x03` | recharges |
| méthode 4877 `\x07\x19H\x15` | usage d'un objet |

Type de dégâts `\x20O(\x1e\x01` : 0 normal, 3 à travers l'ennui (1 et 2 inutilisés).

## Élève (`_St`, St.txt)

| Identifiant | Sens |
|---|---|
| `\x11A(f` | {life} restants ; `\x09L0%\x01` ennui ; `\x17)\x07W\x01` ennui maximum |
| `mP]=` | note ; `C\x010W` battu (>0) ou exclu (−2) ; `\x0dx[R()` : battu ? |
| `\x15\x17gA` | place `{x, j}` ; `%?F!\x01()` rang et colonne ordinaux |
| `^Wr;\x03` | hostile ; `c(]L\x01(b)` le change ; `G\x1ehe\x03()` hostile ou Enervé |
| `` `Y4% `` | initiative (20 au départ, le plus bas agit) |
| `s@\x20\x0f\x02` | recharge d'attaque (jamais décrémentée) |
| `%hk` | hors de la classe (retard, sortie, exclusion) ; `|^-\x1d\x03` au coin |
| `\x1c_k|\x01` | main levée ; `J)+-\x01` la lève ; `O\x12^%\x03(répondu)` la baisse |
| `JKvK\x03` | états ; `q7XL\x02(e)` a-t-il ; `p\x189\x0a\x01(e)` pose ; `BQ\x14T\x03(e)` retire |
| `;Lu&\x01(n=1, critiques=false)` | retire n états négatifs (les plus récents) |
| `y\x09WZ\x02(n)` / `\x08\x09kK\x02(n)` | retire / ajoute de l'ennui |
| `\x19,l+(mainLevéeAdmise)` | actif : présent, sans Endormi, Tétanisé, KO, Invisible, Travail personnel |
| `T\x7f;X()` | ciblable : présent et non Invisible |
| `v]\x09-\x03()` | voisins de table |
| `*\x0ez(\x02()` | marque l'élève comme visé par l'action (affichage) |
| méthode 4836 `c\x1ez(dégâts, sansRésistance)` | l'élève reçoit un coup |
| méthode 4824 `k\x1c\x0a`` | effet de ses états sur le coup reçu |
| méthode 4850 `\x1c7y4\x01(attaque, n)` | dégâts de son attaque sur le prof |
| méthode 4849 `\x7fR*\x1e\x02` | {life} rendus à un autre élève ; `Ro\x09y\x02` les applique |
| méthode 4852 `2\x19\x1fw` | choix de l'attaque et de sa cible |
| méthode 4866 `[\x0d\x0fE` | l'attaque est-elle possible ? |
| méthode 4864 `\x03A(\x15\x03` | défaite : note, états |

## Données (`logic.Data`, Data.txt)

`\x1b;rZ\x03(caractère)` table d'attaques pondérée ; `\x0a'u@\x01` actions du chouchou ; `be1k\x02(attaque)` condition sur la cible ; `]Y&+\x02(état)` attaques données par un état ; `Z^\x1a\x10\x02` soin des objets ; `\x08\x14Jt\x01` états qui rendent inactif. Constantes : chercher `Data.` dans `_all.txt`.
