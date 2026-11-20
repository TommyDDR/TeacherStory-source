#include-once
#include "..\src\ForumRules.au3"
#include "..\src\Localization.au3"
#include "_assert.au3"
#include "_db.au3"

; Forum de l'ecole alimente par la partie (issue #1265).
;
; Contrat teste :
;
;   1. LE TIRAGE : evenement tire au poids (poids nul jamais tire), modele tire
;      parmi ceux de l'evenement en evitant les derniers utilises tant qu'il en
;      reste un autre ; un modele a cle vide vaut pour toute cle.
;   2. LE CLASSEMENT : un fil seulement si James gagne une place ; cle « first »
;      pour la premiere place.
;   3. LES ASTUCES : debloquees au niveau ET au nombre de missions requis.
;   4. LA SAUVEGARDE : valeurs d'un fil serialisees puis relues a l'identique ;
;      elagage au-dela du maximum.
;   5. LA BASE : chaque evenement a un modele, chaque modele a au moins un
;      message, chaque auteur existe, chaque cle i18n existe ; tables du forum
;      dans la sauvegarde.

Func Test_ForumRules()
    _Test_Section("Forum de l'ecole (#1265)")

    ; --- 1. Tirage ------------------------------------------------------------
    Local $aWeights[4] = [10, 0, 30, 60]
    _eq(ForumRules_PickWeighted($aWeights, 0), 0, "poids : tirage au plus bas, premier poids positif")
    _eq(ForumRules_PickWeighted($aWeights, 0.0999), 0, "poids : fin de la premiere tranche")
    _eq(ForumRules_PickWeighted($aWeights, 0.1), 2, "poids : poids nul saute")
    _eq(ForumRules_PickWeighted($aWeights, 0.9999), 3, "poids : tirage au plus haut, dernier")
    Local $aZero[2] = [0, 0]
    _eq(ForumRules_PickWeighted($aZero, 0.5), -1, "poids tous nuls : aucun evenement")

    Local $aIds[3] = [4, 7, 9]
    Local $aRecent[2] = [4, 9]
    _eq(ForumRules_PickTemplate($aIds, $aRecent, 0), 7, "modele : les recents sont ecartes")
    _eq(ForumRules_PickTemplate($aIds, $aRecent, 0.99), 7, "modele : seul restant, quel que soit le tirage")
    Local $aAllRecent[3] = [4, 7, 9]
    _eq(ForumRules_PickTemplate($aIds, $aAllRecent, 0.99), 9, "modele : tous recents, tirage parmi tous")
    Local $aNoIds[0], $aNoRecent[0]
    _eq(ForumRules_PickTemplate($aNoIds, $aNoRecent, 0.5), -1, "aucun modele : -1")

    _ok(ForumRules_TemplateMatches("record_beaten", "max_asleep", "record_beaten", "max_asleep"), "modele a cle : meme cle")
    _ok(Not ForumRules_TemplateMatches("record_beaten", "max_asleep", "record_beaten", "max_beaten"), "modele a cle : autre cle refusee")
    _ok(ForumRules_TemplateMatches("level_up", "", "level_up", ""), "modele sans cle : evenement seul")
    _ok(Not ForumRules_TemplateMatches("level_up", "", "mission_done", ""), "modele d'un autre evenement refuse")

    ; --- 2. Classement --------------------------------------------------------
    _ok(ForumRules_IsPlaceGained(4, 2), "place gagnee : 4e puis 2e")
    _ok(Not ForumRules_IsPlaceGained(2, 2), "place inchangee : pas de fil")
    _ok(Not ForumRules_IsPlaceGained(1, 3), "place perdue : pas de fil")
    _eq(ForumRules_GetPlaceKey(1), $FORUM_PLACE_KEY_FIRST, "premiere place : cle first")
    _eq(ForumRules_GetPlaceKey(3), $FORUM_PLACE_KEY_UP, "autre place : cle up")

    ; Evenements non tires (issue #1319) : les durables restent notes.
    _ok(ForumRules_IsEventKeptPending($FORUM_EVENT_ITEM_UNLOCKED), "objet debloque non tire : garde")
    _ok(ForumRules_IsEventKeptPending($FORUM_EVENT_RECORD_BEATEN), "record non tire : garde")
    _ok(ForumRules_IsEventKeptPending($FORUM_EVENT_LEVEL_UP), "niveau non tire : garde")
    _ok(Not ForumRules_IsEventKeptPending($FORUM_EVENT_RANKING_PLACE), "place gagnee : perimee apres sa mission")
    _ok(Not ForumRules_IsEventKeptPending($FORUM_EVENT_MONTH_WON), "fin de mois : perimee apres sa mission")
    _ok(Not ForumRules_IsEventKeptPending($FORUM_EVENT_MISSION_DONE), "mission finie : perimee apres sa mission")

    ; --- 3. Astuces -----------------------------------------------------------
    _ok(ForumRules_IsTipUnlocked(0, 0, 1, 0), "astuce de depart : debloquee")
    _ok(Not ForumRules_IsTipUnlocked(0, 3, 9, 2), "astuce a 3 missions : bloquee a 2")
    _ok(ForumRules_IsTipUnlocked(0, 3, 1, 3), "astuce a 3 missions : debloquee a 3")
    _ok(Not ForumRules_IsTipUnlocked(5, 0, 4, 10), "astuce au niveau 5 : bloquee au niveau 4")

    ; --- 4. Sauvegarde --------------------------------------------------------
    Local $mParams[]
    $mParams["worst"] = "Kévin"
    $mParams["class"] = "4e B"
    $mParams["value"] = "14,5/20"
    Local $sSaved = ForumRules_SerializeParams($mParams)
    Local $mBack = ForumRules_ParseParams($sSaved)
    _eq(UBound(MapKeys($mBack)), 3, "valeurs relues : trois cles")
    _eq($mBack["worst"] & "|" & $mBack["class"] & "|" & $mBack["value"], "Kévin|4e B|14,5/20", "valeurs relues a l'identique")
    _eq(StringLeft($sSaved, 5), "class", "serialisation triee par cle")
    _eq(UBound(MapKeys(ForumRules_ParseParams(""))), 0, "texte vide : aucune valeur")
    _eq(ForumRules_GetPruneCount(30, 30), 0, "elagage : rien sous le maximum")
    _eq(ForumRules_GetPruneCount(31, 30), 1, "elagage : le plus ancien au-dela")

    ; --- 5. Base --------------------------------------------------------------
    _Test_OpenSharedSeededDb()
    _eq(_Test_Scalar("SELECT COUNT(*) FROM forum_events e WHERE NOT EXISTS (SELECT 1 FROM forum_templates t WHERE t.event = e.event)"), 0, _
            "chaque evenement a au moins un modele")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM forum_templates t WHERE NOT EXISTS (SELECT 1 FROM forum_events e WHERE e.event = t.event)"), 0, _
            "chaque modele vise un evenement connu")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM forum_templates t WHERE NOT EXISTS (SELECT 1 FROM forum_template_posts p WHERE p.template_id = t.id)"), 0, _
            "chaque modele a au moins un message")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM forum_template_posts p WHERE p.author_id <> 0 AND NOT EXISTS (SELECT 1 FROM ranking_teachers r WHERE r.id = p.author_id)"), 0, _
            "auteur de chaque message connu")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM forum_tips p WHERE p.author_id <> 0 AND NOT EXISTS (SELECT 1 FROM ranking_teachers r WHERE r.id = p.author_id)"), 0, _
            "auteur de chaque astuce connu")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM forum_templates WHERE event = 'record_beaten' AND event_key NOT IN " & _
            "('in_time_streak', 'shortest_mission', 'best_class_average', 'max_beaten', 'max_asleep')"), 0, "records des modeles connus")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM forum_tips WHERE min_level = 0 AND min_missions = 0") > 0, True, _
            "au moins une astuce des le depart")

    L10n_Init("fr")
    Local $aKeys[0]
    _Test_ColumnValues("SELECT title_key FROM forum_templates UNION ALL SELECT text_key FROM forum_template_posts" & _
            " UNION ALL SELECT title_key FROM forum_tips UNION ALL SELECT text_key FROM forum_tips", $aKeys)
    Local $sMissing = ""
    For $i = 0 To UBound($aKeys) - 1
        If Not L10n_Has($aKeys[$i]) Then $sMissing &= " " & $aKeys[$i]
    Next
    _ok(UBound($aKeys) > 0 And $sMissing = "", "cles i18n du forum presentes" & ($sMissing = "" ? "" : " (manquantes :" & $sMissing & ")"))

    _eq(_Test_Count("save.forum_threads"), 0, "sauvegarde neuve : aucun fil")
    _eq(_Test_Count("save.forum_tips_read"), 0, "sauvegarde neuve : aucune astuce lue")
    _eq(_Test_Count("save.forum_pending"), 0, "sauvegarde neuve : aucun evenement en attente")
EndFunc
