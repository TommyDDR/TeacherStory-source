#include-once
#include "..\src\ProgressionModel.au3"
#include "..\src\CollectionItemsDb.au3"
#include "_assert.au3"
#include "_db.au3"

; Tests d'integration sur les donnees de seed : la base temporaire fraiche est
; ouverte et seedee par _db.au3 (partagee avec les autres suites DB), puis on
; verifie l'integrite des tables seedees et la logique de progression.
; Couvre ce qui n'etait valide qu'en jouant (1139 INSERT).

; Nombre d'objets de collection dont le PNG (colonne `asset`) manque sur le
; disque : une faute de frappe laisserait sinon un bilan de cours sans image.
Func _Test_CountMissingItemAssets()
    Local $aAssets[0]
    If _Test_ColumnValues("SELECT asset FROM collection_items ORDER BY id", $aAssets) < 0 Then
        Return -1
    EndIf
    Return _Test_CountMissingFiles($aAssets, $COLLECTION_ITEM_ASSET_DIR)
EndFunc

; Nombre d'icones manquantes sur le disque pour la colonne $sColumn de $sTable.
; Les chemins stockes sont relatifs a assets\ ("images/skills/passive/0.png").
Func _Test_CountMissingIcons($sTable, $sColumn)
    Local $aAssets[0]
    If _Test_ColumnValues("SELECT " & $sColumn & " FROM " & $sTable & " ORDER BY id", $aAssets) < 0 Then
        Return -1
    EndIf
    Return _Test_CountMissingFiles($aAssets, "assets/")
EndFunc

; Nombre de plages [$sMin,$sMax] de $sTable qui se chevauchent. Les resolveurs
; (Mission_GetClassSizeRuleIndex, tirage pondere des notes) prennent la PREMIERE
; plage qui matche : un chevauchement rend la seconde inatteignable.
Func _Test_CountOverlappingRanges($sTable, $sMin, $sMax)
    Return _Test_Scalar("SELECT COUNT(*) FROM " & $sTable & " a JOIN " & $sTable & " b" & _
            " ON a." & $sMin & " < b." & $sMin & " AND a." & $sMax & " >= b." & $sMin)
EndFunc

; Nombre de trous entre deux plages consecutives (chaque plage doit commencer
; juste apres la fin de la precedente).
Func _Test_CountRangeGaps($sTable, $sMin, $sMax)
    Return _Test_Scalar("SELECT COUNT(*) FROM " & $sTable & " a WHERE a." & $sMin & " > (SELECT MIN(" & $sMin & ") FROM " & $sTable & ")" & _
            " AND NOT EXISTS (SELECT 1 FROM " & $sTable & " b WHERE b." & $sMax & " = a." & $sMin & " - 1)")
EndFunc

; Noms des actions de chouchou possibles d'un caractere, dans l'ordre de sa liste
; (issue #1197).
Func _Test_PetSkillList($iCharacterId)
    Return _Test_ScalarText("SELECT group_concat(name, ',') FROM (SELECT s.name AS name FROM character_pet_skills p " & _
            "JOIN skills s ON s.id = p.skill_id WHERE p.character_id = " & Int($iCharacterId) & " ORDER BY p.position)")
EndFunc

Func Test_SeedDb()
    _Test_Section("Seed DB")
    _Test_OpenSharedSeededDb()

    ; Integrite du seed : les tables de donnees sont peuplees.
    _ok(_Test_Count("teacher_progression") >= 40, "teacher_progression >= 40 niveaux")
    _ok(_Test_Count("characters") >= 40, "characters >= 40")
    _ok(_Test_Count("items") > 0, "items peuples")
    _ok(_Test_Count("skills") > 0, "skills peuples")
    _ok(_Test_Count("passive_skills") > 0, "passive_skills peuples")
    _ok(_Test_Count("etats") > 0, "etats peuples")
    _ok(_Test_Count("etat_effets") > 0, "etat_effets peuples")
    _ok(_Test_Count("prenoms") > 0, "prenoms peuples")
    _ok(_Test_Count("noms") > 0, "noms peuples")
    _ok(_Test_Count("valeurs") > 0, "valeurs peuples")
    _ok(_Test_Count("student_attacks") > 0, "student_attacks peuples")
    _ok(_Test_Count("character_attacks") > 0, "character_attacks peuples")
    _ok(_Test_Count("assistants") > 0, "assistants peuples")
    _ok(_Test_Count("course_types") > 0, "course_types peuples")

    ; Objets de collection (issue #743) : catalogue complet, codes uniques,
    ; raretes bornees et etiquettes d'evenement connues.
    _eq(_Test_Count("collection_items"), 214, "collection_items = 214 objets (dont 3 assembles, #1401)")
    _eq(_Test_Scalar("SELECT COUNT(DISTINCT code) FROM collection_items"), 214, "collection_items : codes uniques")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM collection_items WHERE rarity < 0 OR rarity > 5"), 0, "collection_items : raretes dans 0..5")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM collection_items WHERE event NOT IN ('', 'xmas', 'craft')"), 0, "collection_items : etiquettes event valides")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM collection_items WHERE name = '' OR desc = ''"), 0, "collection_items : nom et description non vides")
    ; Images (US #781) : chaque objet en a une, aucune n'est partagee, et le
    ; fichier existe reellement sous assets/images/items.
    _eq(_Test_Scalar("SELECT COUNT(*) FROM collection_items WHERE asset = ''"), 0, "collection_items : asset renseigne partout")
    _eq(_Test_Scalar("SELECT COUNT(DISTINCT asset) FROM collection_items"), 214, "collection_items : assets uniques")
    _eq(_Test_CountMissingItemAssets(), 0, "collection_items : images presentes sur le disque")

    ; Modele charge en memoire : meme volume que la table + lookups id/code.
    _ok(CollectionItems_LoadDefinitions(), "CollectionItems_LoadDefinitions() OK")
    _eq(CollectionItems_GetCount(), 214, "modele collection = 214 objets")

    ; Objets assembles (issue #1401) : chaque recette relie des codes du
    ; catalogue, chaque objet 'craft' a des elements et eux seuls en ont, et un
    ; element n'est jamais lui-meme un objet assemble.
    _eq(_Test_Count("collection_item_parts"), 10, "collection_item_parts = 10 elements")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM collection_item_parts p LEFT JOIN collection_items i ON i.code = p.item_code WHERE i.id IS NULL"), 0, "recettes : objet assemble connu")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM collection_item_parts p LEFT JOIN collection_items i ON i.code = p.part_code WHERE i.id IS NULL"), 0, "recettes : elements connus")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM collection_items WHERE event = 'craft' AND code NOT IN (SELECT item_code FROM collection_item_parts)"), 0, "chaque objet assemble a des elements")
    _eq(_Test_Scalar("SELECT COUNT(DISTINCT item_code) FROM collection_item_parts WHERE item_code NOT IN (SELECT code FROM collection_items WHERE event = 'craft')"), 0, "seuls les objets assembles ont des elements")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM collection_item_parts WHERE part_code IN (SELECT code FROM collection_items WHERE event = 'craft')"), 0, "aucun element assemble lui-meme")
    _ok(CollectionItems_IsCraft(CollectionItems_GetIdByCode("chupcol")), "chupcol est un objet assemble")
    _eq(CollectionItems_GetConfiscationPoints(CollectionItems_GetIdByCode("chupcol")), 0, "objet assemble : aucun point d'assistant")
    _eq(CollectionItems_GetConfiscationPoints(CollectionItems_GetIdByCode("chuC")), 3, "element : rarete + 1")
    _eq(CollectionItems_GetIdByCode("dundee"), 1, "lookup par code : dundee -> id 1")
    _eq(CollectionItems_GetIdByCode("code_inexistant"), -1, "lookup par code inconnu -> -1")

    ; Outil de dev (issue #1403) : l'objet force sort de tous les tirages,
    ; jusqu'a sa reception.
    Local $iForced = CollectionItems_GetIdByCode("gortT")
    _ok(CollectionItems_SetForcedNext($iForced), "objet force accepte")
    _ok(Not CollectionItems_SetForcedNext(99999), "objet inconnu refuse")
    _eq(CollectionItems_DrawWeighted(0, 0, ""), $iForced, "tirage borne : objet force, quelle que soit sa rarete")
    _eq(CollectionItems_DrawXmasGift(), $iForced, "cadeau de Noel : objet force")
    CollectionItems_Unlock(CollectionItems_GetIdByCode("dundee"))
    _eq(CollectionItems_GetForcedNext(), $iForced, "autre objet recu : toujours force")
    CollectionItems_Unlock($iForced)
    _eq(CollectionItems_GetForcedNext(), -1, "objet force recu : plus force")
    _ok(CollectionItems_DebugSetOwned($iForced, False) And Not CollectionItems_IsUnlocked($iForced), "debug : objet retire")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM collection_items_unlocked WHERE item_id = " & $iForced), 0, "debug : retrait persiste")
    _ok(CollectionItems_DebugSetOwned($iForced, True) And CollectionItems_IsUnlocked($iForced), "debug : objet possede")
    CollectionItems_DebugSetOwned($iForced, False)
    CollectionItems_DebugSetOwned(CollectionItems_GetIdByCode("dundee"), False)
    ; Debug (issue #1405) : la possession d'un objet assemble suit ses elements.
    Local $iFreemas = CollectionItems_GetIdByCode("freemas")
    Local $iEquer = CollectionItems_GetIdByCode("equer")
    Local $iCompa = CollectionItems_GetIdByCode("compa")
    CollectionItems_DebugSetOwned($iEquer, True)
    _ok(Not CollectionItems_IsUnlocked($iFreemas), "debug : un element sur deux, pas d'objet assemble")
    CollectionItems_DebugSetOwned($iCompa, True)
    _ok(CollectionItems_IsUnlocked($iFreemas), "debug : dernier element coche, objet assemble possede")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM collection_items_unlocked WHERE item_id = " & $iFreemas), 1, "debug : objet assemble persiste")
    _eq(CollectionItems_GetLastCrafted(), -1, "debug : deblocage sans annonce")
    CollectionItems_DebugSetOwned($iFreemas, False)
    _ok(CollectionItems_IsUnlocked($iEquer) And CollectionItems_IsUnlocked($iCompa), "debug : objet assemble decoche, elements intacts")
    CollectionItems_DebugSetOwned($iFreemas, True)
    _ok(CollectionItems_IsUnlocked($iFreemas), "debug : objet assemble recoche seul")
    CollectionItems_DebugSetOwned($iEquer, False)
    _ok(Not CollectionItems_IsUnlocked($iFreemas) And CollectionItems_IsUnlocked($iCompa), "debug : element decoche, objet assemble retire")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM collection_items_unlocked WHERE item_id = " & $iFreemas), 0, "debug : retrait de l'objet assemble persiste")
    CollectionItems_DebugSetOwned($iCompa, False)
    _eq(CollectionItems_GetRarityById(CollectionItems_GetIdByCode("gortT")), 5, "rarete de gortT = 5")
    _eq(CollectionItems_GetEventById(CollectionItems_GetIdByCode("snowBall")), "xmas", "snowBall marque xmas")
    ; Lignes source a tabulation cassee, recollees a la main : le nom ne doit pas
    ; deborder sur la description (cf. issue #743).
    _eq(StringLeft(CollectionItems_GetNameById(CollectionItems_GetIdByCode("mars")), 14), "Barre chocolat", "nom de mars sans debordement")
    _eq(StringLeft(CollectionItems_GetDescById(CollectionItems_GetIdByCode("dollPVT")), 20), "Quand on ouvre cette", "description de dollPVT recollee")

    ; Progression : valeur connue + monotonie de la courbe d'XP.
    _eq(Progression_GetXpRequiredForLevel(1), 10, "xp requis niveau 1 = 10")
    Local $bMono = True, $iPrev = -1, $iBadLvl = 0
    For $lvl = 1 To 20
        Local $iXp = Progression_GetXpRequiredForLevel($lvl)
        If $iXp <= 0 Then ContinueLoop ; -1 = cap / pas de niveau
        If $iPrev >= 0 And $iXp < $iPrev Then
            $bMono = False
            $iBadLvl = $lvl
        EndIf
        $iPrev = $iXp
    Next
    _ok($bMono, "courbe d'XP croissante (niv 1..20)" & ($bMono ? "" : " cassee au niv " & $iBadLvl))
    _ok(Progression_GetHighestLevel() >= 40, "highest level >= 40")

    ; Pool des skills de chouchou par caractere (US #822). Chaque caractere doit
    ; avoir au moins un skill possible (sinon la designation d'un chouchou n'a rien
    ; a tirer), et tous les skills du pool doivent etre des skills de chouchou.
    _eq(_Test_Count("character_pet_skills"), 78, "character_pet_skills = 78 couples")
    ; Liste ORDONNEE (issue #1197) : le tirage est pondere par la position, la
    ; derniere action d'un caractere etant sa rarete. Un trou ou un doublon de
    ; position fausserait les poids sans rien casser de visible.
    _eq(_Test_Scalar("SELECT COUNT(*) FROM (SELECT character_id FROM character_pet_skills GROUP BY character_id " & _
            "HAVING MIN(position) <> 0 OR MAX(position) <> COUNT(*) - 1 OR COUNT(DISTINCT position) <> COUNT(*))"), 0, _
            "character_pet_skills : positions 0..n-1 sans trou par caractere")
    _eq(_Test_PetSkillList(10), "Coup de coude,Electrochoc,Déménageur", "chouchou : Energique gagne Déménageur, en dernier")
    _eq(_Test_PetSkillList(25), "Meneur,Même pas drôle,Volonté de fer", "chouchou : Jovial gagne Volonté de fer, en dernier")
    _eq(_Test_PetSkillList(16), "Chut !,Sonnerie", "chouchou : Gros fan gagne Chut !, en premier")
    _eq(_Test_PetSkillList(39), "Méditation,Valium", "chouchou : Tout mou n'a plus Sonnerie")
    _eq(_Test_PetSkillList(27), "Explications,Volonté de fer,Réconfort", "chouchou : ordre de la liste de Loquace")
    ; « Au coin ! » (issue #1228) : absent des listes de l'original, donne en
    ; dernier (le plus rare) a trois caracteres -- ecart voulu.
    _eq(_Test_ScalarText("SELECT group_concat(character_id, ',') FROM (SELECT character_id FROM character_pet_skills WHERE skill_id = 69 ORDER BY character_id)"), _
            "1,23,41", "chouchou : Applique, Intello et Tres serieux donnent Au coin !")
    _eq(_Test_PetSkillList(1), "Chut !,Au coin !", "chouchou : Applique gagne Au coin !, en dernier")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM characters WHERE id NOT IN (SELECT character_id FROM character_pet_skills)"), 0, "character_pet_skills : tout caractere a un pool")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM character_pet_skills WHERE skill_id NOT IN (SELECT id FROM skills WHERE asset_path LIKE 'images/skills/chouchou/%')"), 0, "character_pet_skills : uniquement des skills de chouchou")

    ; Cooldowns de skills persistes (issue #936) : sans cette table, les INSERT de
    ; Skills_SaveCooldownsToDb echouent en silence et tous les cooldowns (dont
    ; l'action de chouchou) repartent a zero au relancement du jeu.
    _eq(_Test_Scalar("SELECT COUNT(*) FROM save.sqlite_master WHERE type = 'table' AND name = 'skill_cooldowns'"), 1, _
            "table skill_cooldowns creee dans la sauvegarde")
    _eq(_Test_Count("skill_cooldowns"), 0, "skill_cooldowns vide a la creation")

    ; Integrite referentielle du seed : aucun orphelin (FK pointant vers un parent absent).
    _ok(_Test_Orphans("skill_effects", "skill_id", "skills") = 0, "skill_effects.skill_id -> skills (0 orphelin)")
    _ok(_Test_Orphans("skill_unlocks", "skill_id", "skills") = 0, "skill_unlocks.skill_id -> skills (0 orphelin)")
    _ok(_Test_Orphans("skill_availability", "skill_id", "skills") = 0, "skill_availability.skill_id -> skills (0 orphelin)")
    _ok(_Test_Orphans("character_attacks", "character_id", "characters") = 0, "character_attacks.character_id -> characters (0 orphelin)")
    _ok(_Test_Orphans("character_attacks", "attack_id", "student_attacks") = 0, "character_attacks.attack_id -> student_attacks (0 orphelin)")
    _ok(_Test_Orphans("character_pet_skills", "character_id", "characters") = 0, "character_pet_skills.character_id -> characters (0 orphelin)")
    _ok(_Test_Orphans("character_pet_skills", "skill_id", "skills") = 0, "character_pet_skills.skill_id -> skills (0 orphelin)")
    _ok(_Test_Orphans("etat_effets", "etat_id", "etats") = 0, "etat_effets.etat_id -> etats (0 orphelin)")

    ; --- Skills : ensembles de valeurs lus par SkillsLogic ------------------
    ; Une valeur hors ensemble (faute de frappe dans un INSERT) laisse un skill
    ; inutilisable ou invisible sans aucune erreur au demarrage.
    _eq(_Test_Scalar("SELECT COUNT(*) FROM skills WHERE cost < 0 OR cd < 0"), 0, "skills : cost et cd positifs")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM skills WHERE quick NOT IN (0, 1)"), 0, "skills : quick booleen")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM skills WHERE name = '' OR desc = ''"), 0, "skills : nom et description non vides")
    ; Regles de cible et de zone (issue #1212) : SkillsLogic ne connait que ces
    ; trois valeurs, toute autre retombe sur « actif » sans le dire.
    _eq(_Test_Scalar("SELECT COUNT(*) FROM skills WHERE target_rule NOT IN ('active', 'targetable', 'present') OR area_rule NOT IN ('active', 'targetable', 'present')"), 0, "skills : target_rule et area_rule dans l'ensemble connu")
    _eq(_Test_ScalarText("SELECT group_concat(id, ',') FROM (SELECT id FROM skills WHERE target_rule = 'targetable' ORDER BY id)"), "8,20,21", "skills : les Rappels a l'ordre visent un eleve ciblable")
    _eq(_Test_ScalarText("SELECT target_type || '/' || effect_mode || '/' || logic_key FROM skills WHERE id = 63"), "seat/scripted/move_table", "skills : « Déménageur » vise une place")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM skills WHERE target_type NOT IN ('none', 'self', 'student', 'student_pair', 'table', 'column', 'row', 'all_students', 'seat')"), 0, "skills : target_type dans l'ensemble connu")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM skills WHERE effect_mode NOT IN ('direct', 'scripted')"), 0, "skills : effect_mode dans l'ensemble connu")
    ; Un skill scripte doit avoir sa logic_key, sinon SkillsLogic n'a rien a appeler.
    _eq(_Test_Scalar("SELECT COUNT(*) FROM skills WHERE effect_mode = 'scripted' AND (logic_key IS NULL OR logic_key = '')"), 0, "skills : tout skill scripte a une logic_key")
    ; Un skill direct doit avoir au moins un effet a appliquer.
    _eq(_Test_Scalar("SELECT COUNT(*) FROM skills WHERE effect_mode = 'direct' AND id NOT IN (SELECT skill_id FROM skill_effects)"), 0, "skills : tout skill direct a au moins un effet")
    ; `skills.asset_path` n'est pas un chemin charge tel quel : c'est la CLE lue
    ; par SkillsModel_GetAssetIdFromPath, qui la traduit en id d'asset (avec des
    ; alias : unlock.png -> icone add, images/special_actions/ = ancien chemin de
    ; images/skills/special_actions/). Une valeur hors de cet ensemble donne -1,
    ; donc un skill sans icone. On valide donc l'ensemble reconnu, pas le disque.
    _eq(_Test_Scalar("SELECT COUNT(*) FROM skills WHERE asset_path IS NOT NULL AND asset_path <> ''" & _
            " AND asset_path NOT GLOB 'images/skills/active/[0-9]*.png'" & _
            " AND asset_path NOT GLOB 'images/skills/chouchou/[0-9]*.png'" & _
            " AND asset_path NOT IN ('images/skills/active/add.png', 'images/skills/active/unlock.png', 'images/skills/active/lock.png'," & _
            " 'images/skills/off_class/repos.png', 'images/skills/off_class/correct.png'," & _
            " 'images/skills/off_class/redigerCours2.png', 'images/skills/off_class/maladie.png'," & _
            " 'images/skills/special_actions/swap.png', 'images/special_actions/swap.png'," & _
            " 'images/skills/special_actions/ChoosePet.png', 'images/special_actions/ChoosePet.png')"), 0, _
            "skills : asset_path reconnu par SkillsModel_GetAssetIdFromPath")
    ; Un skill de la main de cours ou du chouchou est dessine par son icone : sans
    ; asset_path, la case du HUD reste vide. (Les actions offclass de la salle des
    ; profs sont au contraire des boutons texte : pas d'icone attendue.)
    _eq(_Test_Scalar("SELECT COUNT(*) FROM skills WHERE (asset_path IS NULL OR asset_path = '')" & _
            " AND id IN (SELECT skill_id FROM skill_availability WHERE enabled = 1 AND slot_group IN ('course_skills', 'favorite_actions'))"), 0, _
            "skills : tout skill de la main de cours ou du chouchou a une icone")

    _eq(_Test_Scalar("SELECT COUNT(*) FROM skill_availability WHERE context NOT IN ('in_class', 'event', 'teacher_lounge', 'home')"), 0, "skill_availability : context dans l'ensemble connu")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM skill_availability WHERE availability_mode NOT IN ('random_hand', 'fixed_every_turn', 'event_triggered', 'favorite_granted')"), 0, "skill_availability : availability_mode dans l'ensemble connu")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM skill_availability WHERE slot_group NOT IN ('course_skills', 'course_actions', 'event_actions', 'favorite_actions', 'offclass_skills')"), 0, "skill_availability : slot_group dans l'ensemble connu")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM skill_availability WHERE enabled NOT IN (0, 1)"), 0, "skill_availability : enabled booleen")
    ; Un declenchement par evenement sans trigger_key ne partirait jamais.
    _eq(_Test_Scalar("SELECT COUNT(*) FROM skill_availability WHERE availability_mode = 'event_triggered' AND (trigger_key IS NULL OR trigger_key = '')"), 0, "skill_availability : event_triggered a une trigger_key")

    ; 'default', 'level' et 'choice' sont les trois regles evaluees par
    ; Skills_IsUnlocked ; 'variant' n'a volontairement aucun Case (les variantes
    ; ameliorees d'un skill sont accordees autrement, jamais debloquees seules).
    ; Toute autre valeur laisserait le skill verrouille sans que rien ne le dise.
    _eq(_Test_Scalar("SELECT COUNT(*) FROM skill_unlocks WHERE unlock_type NOT IN ('default', 'level', 'choice', 'variant')"), 0, "skill_unlocks : unlock_type dans l'ensemble connu")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM skill_unlocks WHERE unlock_value < 1"), 0, "skill_unlocks : unlock_value >= 1")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM skill_effects WHERE timing = '' OR target = '' OR effect_type = ''"), 0, "skill_effects : timing, target et effect_type renseignes")
    ; Contrat donnees/code (US #942) : chaque couple (effect_type, target) doit
    ; avoir une branche dans le Switch de Skills_ApplyEffectRowByIndex, seul
    ; aiguillage emprunte a l'execution. Une ligne seedee sans branche tombe en
    ; silence sur « Ligne d'effet non supportee » ($g_sSkillsLastError n'etant
    ; jamais affiche) : le skill s'utilise et l'effet ne se produit pas. C'est ce
    ; qui est arrive a « Sonnerie », dont la ligne 'all_students' +
    ; 'remove_state' etait la seule de la base : elle posait « Attentif » mais ne
    ; retirait jamais « Endormi », et les dormeurs restaient endormis.
    ;
    ; Les effets scriptes (derniere liste) resolvent leur cible eux-memes dans
    ; Skills_ApplyCustomEffect : seul leur type est verifie ici.
    _eq(_Test_Scalar("SELECT COUNT(*) FROM skill_effects WHERE NOT (" & _
            " (effect_type = 'stat' AND target IN ('selected', 'self', 'all_students'))" & _
            " OR (effect_type = 'add_state' AND target IN ('selected', 'self', 'all_students'))" & _
            " OR (effect_type = 'remove_state' AND target IN ('selected', 'all_students'))" & _
            " OR (effect_type IN ('remove_recent_negative', 'remove_recent_negative_then_boredom') AND target = 'selected')" & _
            " OR effect_type IN ('reroll_hand', 'life2_to_self_control', 'advance_to_front'," & _
            " 'exclude', 'transfer_boredom', 'defeat_neighbors_state', 'defeat_grade_bonus', 'defeat_xp_bonus'," & _
            " 'anchor_life', 'clear_negative_then_random_boredom', 'negative_life2_else_life'," & _
            " 'life2_to_self_control_from_boredom', 'math_whiz', 'boredom_state_if_had'," & _
            " 'wake_sleeping_students')" & _
            ")"), 0, "skill_effects : tout couple (effect_type, target) est aiguille par Skills_ApplyEffectRowByIndex")

    ; « Sonnerie » (US #942) : une seule ligne, l'effet scripte qui ne reveille
    ; que les dormeurs. Les deux lignes 'remove_state' + 'add_state' qu'elle
    ; portait rendaient TOUTE la classe attentive.
    _eq(_Test_Scalar("SELECT COUNT(*) FROM skill_effects WHERE skill_id = 56"), 1, "skill_effects : « Sonnerie » n'a qu'une ligne d'effet")
    _eq(_Test_ScalarText("SELECT effect_type FROM skill_effects WHERE skill_id = 56"), "wake_sleeping_students", "skill_effects : « Sonnerie » passe par l'effet scripte")

    ; Passifs : le HUD de choix affiche l'icone et le libelle, une icone absente
    ; laisse une carte vide (cf. SkillChoice).
    _eq(_Test_Scalar("SELECT COUNT(*) FROM passive_skills WHERE name = '' OR desc = '' OR logic_key = '' OR asset_path = ''"), 0, "passive_skills : colonnes renseignees")
    ; -1 est la seule valeur negative admise (sentinelle "tout", cf. le passif
    ; reveal_students niveau 4 qui revele toute la classe).
    _eq(_Test_Scalar("SELECT COUNT(*) FROM passive_skills WHERE value < -1"), 0, "passive_skills : value >= -1")
    _eq(_Test_Scalar("SELECT COUNT(DISTINCT asset_path) FROM passive_skills"), _Test_Count("passive_skills"), "passive_skills : icones non partagees")
    ; Valeurs de l'original (issue #1197) : +2 % de critique par niveau (3
    ; niveaux), +2 % de resistance (6 niveaux), +3 de self-control (5 niveaux).
    _eq(_Test_Count("passive_skills"), 39, "passive_skills = 39 passifs")
    _eq(_Test_ScalarText("SELECT COUNT(*) || '/' || SUM(value) || '/' || MIN(value) FROM passive_skills WHERE logic_key = 'crit_chance_up'"), _
            "3/6/2", "passifs : 3 niveaux de critique a +2 %")
    _eq(_Test_ScalarText("SELECT COUNT(*) || '/' || SUM(value) || '/' || MIN(value) FROM passive_skills WHERE logic_key = 'damage_resist_pct'"), _
            "6/12/2", "passifs : 6 niveaux de resistance a +2 %")
    _eq(_Test_ScalarText("SELECT COUNT(*) || '/' || SUM(value) || '/' || MIN(value) FROM passive_skills WHERE logic_key = 'self_control_max_add'"), _
            "5/15/3", "passifs : 5 niveaux de self-control a +3")
    _eq(_Test_ScalarText("SELECT name FROM passive_skills WHERE id = 3"), "Self-control amélioré", "passifs : « Self-control amélioré »")
    _eq(_Test_ScalarText("SELECT name FROM passive_skills WHERE id = 7"), "Self-control amélioré niv 5", "passifs : dernier niveau de self-control")
    ; Soins de base des trois Batoit (verre, bouteille, jerrican).
    _eq(_Test_ScalarText("SELECT group_concat(heal_base, '/') FROM (SELECT heal_base FROM items WHERE hud_slot = 0 ORDER BY variant)"), _
            "15/20/30", "items : soins de base 15 / 20 / 30")
    _eq(_Test_CountMissingIcons("passive_skills", "asset_path"), 0, "passive_skills : icones presentes sur le disque")

    ; --- Caracteres et attaques d'eleves -----------------------------------
    ; Bornes lues par Data_BuildAvailableCharacterIndexPool (rarete/unicite) et
    ; par le calcul de difficulte d'offre (hostilite moyenne).
    _eq(_Test_Scalar("SELECT COUNT(*) FROM characters WHERE hostility < 1 OR hostility > 5"), 0, "characters : hostilite dans 1..5")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM characters WHERE rare < -1 OR rare > 5"), 0, "characters : rarete dans -1..5")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM characters WHERE uniqu < 1"), 0, "characters : unicite >= 1")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM characters WHERE level < 0"), 0, "characters : niveau d'apparition positif")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM characters WHERE name = '' OR desc = ''"), 0, "characters : nom et description non vides")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM characters WHERE id NOT IN (SELECT character_id FROM character_attacks)"), 0, "characters : tout caractere a au moins une attaque")

    _eq(_Test_Scalar("SELECT COUNT(*) FROM student_attacks WHERE name = ''"), 0, "student_attacks : nom non vide")
    ; Cibles tirees par StudentAttacks_PickTarget (issue #1214) : une valeur hors
    ; de cet ensemble ne vise personne. '' = attaque jamais jouee par un eleve.
    _eq(_Test_Scalar("SELECT COUNT(*) FROM student_attacks WHERE target NOT IN ('', 'teacher', 'self', 'any_active', 'any_active_calm', 'any'," & _
            " 'closest', 'closest_other_sex', 'pass_object', 'neighbour', 'neighbour_any', 'lover')"), 0, _
            "student_attacks : target tiree par StudentAttacks_PickTarget")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM student_attacks WHERE cast_condition NOT IN ('', 'asleep', 'no_love', 'pet_other', 'several_active')"), 0, _
            "student_attacks : cast_condition lue par StudentAttacks_IsAttackFeasible")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM student_attacks WHERE level < 0 OR ultima < 0 OR boredom < 0 OR cooldown < -1"), 0, _
            "student_attacks : niveau, ultima, ennui positifs ; recharge -1 (aucune) ou positive")
    ; Etats infliges / interdits sur la cible : -1 = aucun, sinon la ligne doit exister.
    _eq(_Test_Scalar("SELECT COUNT(*) FROM student_attacks WHERE etat <> -1 AND etat NOT IN (SELECT id FROM etats)"), 0, "student_attacks : etat inflige connu")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM student_attacks WHERE target_not_etat <> -1 AND target_not_etat NOT IN (SELECT id FROM etats)"), 0, _
            "student_attacks : etat interdit sur la cible connu")
    _eq(_Test_Orphans("etat_attacks", "attack_id", "student_attacks"), 0, "etat_attacks.attack_id -> student_attacks (0 orphelin)")
    _eq(_Test_Orphans("etat_attacks", "etat_id", "etats"), 0, "etat_attacks.etat_id -> etats (0 orphelin)")
    ; Cles dispatchees par StudentAttacks_ApplyAttack et StudentAttacks_ResolveEffects :
    ; hors de cet ensemble, aucun Case ne matche et l'attaque retombe sur l'effet
    ; simple (etat et ennui sur sa cible).
    _eq(_Test_Scalar("SELECT COUNT(*) FROM student_attacks WHERE logic_key IS NOT NULL AND logic_key <> ''" & _
            " AND logic_key NOT IN ('attack_raise_hand_question', 'attack_raise_hand_out', 'attack_raise_hand_heal', 'attack_raise_hand_note', 'attack_pass_object', 'malaise_vagal'," & _
            " 'attack_rupture', 'attack_sale_chouchou', 'attack_tornado', 'attack_clone', 'attack_supersonic', 'attack_calomnie', 'attack_aura_debilite'," & _
            " 'attack_concert', 'attack_coup_de_foudre', 'attack_gaz_hilarant', 'attack_ko', 'attack_morphee', 'attack_nuage_gazeux', 'attack_odeur_deplaisante'," & _
            " 'attack_odeurs_cantine', 'attack_papote', 'attack_prendre_exemple', 'attack_punaises', 'attack_redoublants', 'attack_tu_m_expliques')"), 0, _
            "student_attacks : logic_key geree par StudentAttacksLogic")
    ; Calomnie (#1214) vise un eleve non hostile, puis sa table.
    _eq(_Test_ScalarText("SELECT logic_key || ':' || target FROM student_attacks WHERE id = 12"), "attack_calomnie:any_active_calm", _
            "student_attacks : Calomnie vise un eleve non hostile")
    ; Une attaque scriptee sans logic_key ne fait rien.
    _eq(_Test_Scalar("SELECT COUNT(*) FROM student_attacks WHERE type = 'scripted' AND (logic_key IS NULL OR logic_key = '')"), 0, "student_attacks : attaque scriptee avec logic_key")
    ; Formules de degats resolues par StudentAttacks_ResolveDamages : hors de cet
    ; ensemble, aucun Case ne matche et l'attaque n'inflige rien au prof.
    _eq(_Test_Scalar("SELECT COUNT(*) FROM student_attacks WHERE damages_formula NOT IN ('', 'x', 'fixed')"), 0, "student_attacks : damages_formula dans l'ensemble connu")
    ; 'fixed' lit damages_value : a 0 l'attaque ne ferait aucun degat.
    _eq(_Test_Scalar("SELECT COUNT(*) FROM student_attacks WHERE damages_formula = 'fixed' AND damages_value <= 0"), 0, "student_attacks : formule fixed avec une valeur > 0")
    ; Redoublants tourmenteurs (#1214) : la moitie du self-control est un effet a
    ; part, le coup de l'attaque vaut 0.
    _eq(_Test_ScalarText("SELECT logic_key || ':' || damages_formula FROM student_attacks WHERE id = 69"), "attack_redoublants:", _
            "student_attacks : Redoublants tourmenteurs, moitie du self-control a part")

    ; Etats : le type pilote l'affichage (critique = -1), le mode la resolution.
    _eq(_Test_Scalar("SELECT COUNT(*) FROM etats WHERE name = '' OR desc = ''"), 0, "etats : nom et description non vides")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM etats WHERE logic_mode NOT IN ('simple', 'scripted')"), 0, "etats : logic_mode dans l'ensemble connu")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM etat_effets WHERE timing = '' OR effect_type = '' OR target = ''"), 0, "etat_effets : timing, effect_type et target renseignes")

    ; --- Regles de mission -------------------------------------------------
    ; Plages de taille de classe : bornes ordonnees, disjointes et couvrant
    ; 1..40 sans trou (Mission_GetClassSizeRuleIndex prend la premiere qui matche).
    _eq(_Test_Scalar("SELECT COUNT(*) FROM mission_class_size_rules WHERE level_min > level_max OR student_min > student_max"), 0, "mission_class_size_rules : bornes ordonnees")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM mission_class_size_rules WHERE level_min < 1 OR student_min < 1"), 0, "mission_class_size_rules : niveaux et effectifs >= 1")
    _eq(_Test_Scalar("SELECT MIN(level_min) FROM mission_class_size_rules"), 1, "mission_class_size_rules : couverture des le niveau 1")
    _eq(_Test_Scalar("SELECT MAX(level_max) FROM mission_class_size_rules"), 40, "mission_class_size_rules : couverture jusqu'au niveau 40")
    _eq(_Test_CountOverlappingRanges("mission_class_size_rules", "level_min", "level_max"), 0, "mission_class_size_rules : plages disjointes")
    _eq(_Test_CountRangeGaps("mission_class_size_rules", "level_min", "level_max"), 0, "mission_class_size_rules : aucun trou entre les plages")

    ; Poids des notes de depart : plages disjointes et sans trou, poids > 0, et
    ; somme a 100 (le tirage pondere suppose un total de 100).
    _eq(_Test_Scalar("SELECT COUNT(*) FROM mission_base_grade_weights WHERE note_min > note_max OR weight < 1"), 0, "mission_base_grade_weights : bornes ordonnees et poids > 0")
    _eq(_Test_CountOverlappingRanges("mission_base_grade_weights", "note_min", "note_max"), 0, "mission_base_grade_weights : plages disjointes")
    _eq(_Test_CountRangeGaps("mission_base_grade_weights", "note_min", "note_max"), 0, "mission_base_grade_weights : aucun trou entre les plages")
    _eq(_Test_Scalar("SELECT SUM(weight) FROM mission_base_grade_weights"), 100, "mission_base_grade_weights : somme des poids = 100")

    ; Types de cours : les 3 ids attendus par $COURSE_TYPE_* (MissionModel).
    _eq(_Test_Count("course_types"), 3, "course_types = 3 lignes")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM course_types WHERE id NOT IN (0, 1, 2) OR name = ''"), 0, "course_types : ids 0..2 et noms non vides")

    ; Assistants : le roster de la salle des profs est indexe par roster_index.
    _eq(_Test_Count("assistants"), 8, "assistants = 8 lignes")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM assistants WHERE name = '' OR description = ''"), 0, "assistants : nom et description non vides")
    _eq(_Test_Scalar("SELECT MIN(roster_index) FROM assistants"), 0, "assistants : roster_index demarre a 0")
    _eq(_Test_Scalar("SELECT MAX(roster_index) FROM assistants"), 7, "assistants : roster_index contigu jusqu'a 7")
    ; Nom court : insere dans « Engager ::sname:: pour le cours suivant » et dans
    ; le message « deja engage » (issue #1198).
    _eq(_Test_Scalar("SELECT COUNT(*) FROM assistants WHERE short_name = ''"), 0, "assistants : nom court non vide")
    _eq(_Test_ScalarText("SELECT short_name FROM assistants WHERE roster_index = 0"), "le surveillant", "assistants : nom court de Dwayne")
    _eq(_Test_Scalar("SELECT COUNT(DISTINCT short_name) FROM assistants"), 8, "assistants : noms courts distincts")

    ; « Changer les assistants » (issue #1198) : propose en salle des profs et a la
    ; maison, sans icone de skill (son bouton vit dans la rangee des assistants).
    _eq(_Test_Scalar("SELECT COUNT(*) FROM skills s JOIN skill_availability a ON a.skill_id = s.id " & _
            "WHERE s.logic_key = 'offclass_change_assistants' AND a.enabled = 1 " & _
            "AND a.context IN ('teacher_lounge', 'home') AND a.slot_group = 'offclass_skills'"), 2, _
            "changer les assistants : disponible en salle des profs et a la maison")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM skills WHERE logic_key = 'offclass_change_assistants' " & _
            "AND asset_path IS NOT NULL"), 0, "changer les assistants : pas d'icone dans la rangee des skills")
EndFunc
