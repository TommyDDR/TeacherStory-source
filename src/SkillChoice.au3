#include-once
#include "SaveDb.au3"
#include "PassiveToggleRules.au3"

; Choix de skill au passage de niveau (issue #240).
; Chaque niveau gagné crée une entrée "en attente" avec 3 propositions tirées
; selon le type lu dans teacher_progression.reward_type. L'écran de choix
; (page plein écran type bilan de cours) s'affiche aux transitions :
; fermeture du bilan de cours, ou clic sur "Aller en cours" en inter-cours.

Global Const $SKILL_CHOICE_TYPE_ACTIVE = "active"
Global Const $SKILL_CHOICE_TYPE_PASSIVE = "passive"

Global Const $SKILL_CHOICE_TITLE_COLOR = $COLOR_BRAND_ORANGE
Global Const $SKILL_CHOICE_TEXT_COLOR = $COLOR_BRAND_TEAL
Global Const $SKILL_CHOICE_ROW_HOVER_BG_COLOR = 0xFFFCE0C4
Global Const $SKILL_CHOICE_ROW_HOVER_BORDER_COLOR = $COLOR_BRAND_ORANGE
Global Const $SKILL_CHOICE_ROW_H = 56
Global Const $SKILL_CHOICE_ROW_GAP = 10
; Ligne proposee : decalage de son texte, place retiree a sa largeur, et description,
; sous le nom. Une description repliee agrandit la ligne (issue #1452).
Global Const $SKILL_CHOICE_ROW_TEXT_X = 60
Global Const $SKILL_CHOICE_ROW_TEXT_TRIM = 70
Global Const $SKILL_CHOICE_ROW_DESC_Y = 30
Global Const $SKILL_CHOICE_ROW_BOTTOM_PAD = 2
; Ecart du haut du contenu a la premiere ligne.
Global Const $SKILL_CHOICE_ROWS_Y = 64
; Hauteur de chaque ligne proposee, mesuree pour la cle $g_sSkillChoiceRowsKey.
Global $g_aSkillChoiceRowH[0]
Global $g_sSkillChoiceRowsKey = ""
Global Const $SKILL_CHOICE_GRID_PANEL_BG_COLOR = 0xFFF3CFD4
Global Const $SKILL_CHOICE_GRID_ICON_SIZE = 40
Global Const $SKILL_CHOICE_GRID_ICON_GAP = 6
Global Const $SKILL_CHOICE_GRID_COLS = 9
Global Const $SKILL_CHOICE_GRID_PANEL_PAD = 12
Global Const $SKILL_CHOICE_SEEN_ALPHA = 0.45
Global Const $SKILL_CHOICE_SCROLL_STEP = 24
Global Const $SKILL_CHOICE_EXTRA_BOTTOM_SCROLL = 50

; $SKILL_CHOICE_DISABLED : passif obtenu mais désactivé par le joueur depuis « Chez
; soi » (issue #1392). Il reste possédé mais ne compte plus dans les totaux.
Global Enum $SKILL_CHOICE_LEVEL = 0, $SKILL_CHOICE_TYPE, $SKILL_CHOICE_PROPOSALS, $SKILL_CHOICE_CHOSEN, $SKILL_CHOICE_CONSERVED_GRADE, _
        $SKILL_CHOICE_DISABLED, $SKILL_CHOICE_MAX
Global $g_aSkillChoices[0][$SKILL_CHOICE_MAX]
; Propositions d'un choix dont le tirage est a refaire (SkillChoice_RepairRemovedPassives) :
; aucun id ne vaut -1, la ligne ne reserve donc aucun passif (SkillChoice_IsSkillReserved).
Global Const $SKILL_CHOICE_PROPOSALS_REDRAW = "-1"

Global Enum $SKILL_CHOICE_CONT_NONE = 0, $SKILL_CHOICE_CONT_MISSION_END, $SKILL_CHOICE_CONT_GO_TO_CLASS, $SKILL_CHOICE_CONT_NEW_MISSION, _
        $SKILL_CHOICE_CONT_HOME_PYJAMA
Global $g_bSkillChoiceActive = False
Global $g_iSkillChoiceContinuation = $SKILL_CHOICE_CONT_NONE
Global $g_iSkillChoiceCurrent = -1
Global $g_iSkillChoiceHoveredCard = -1
Global $g_aSkillChoiceCardRects[0][4]
Global $g_iSkillChoiceScrollY = 0
Global $g_iSkillChoiceMaxScrollY = 0

; Définitions des skills passifs (table passive_skills), chargées à la demande.
Global Enum $PASSIVE_DEF_ID = 0, $PASSIVE_DEF_NAME, $PASSIVE_DEF_DESC, $PASSIVE_DEF_LOGIC_KEY, $PASSIVE_DEF_VALUE, $PASSIVE_DEF_ASSET_PATH, $PASSIVE_DEF_MAX
Global $g_aPassiveSkillDefs[0][$PASSIVE_DEF_MAX]
Global $g_bPassiveSkillDefsLoaded = False

; Cache des totaux de passifs par logic_key (issue #377). SkillChoice_GetPassiveTotal
; est appele plusieurs fois par frame dans le chemin HUD (taille de main, icone
; batoit, slots d'action) : recalculer la somme O(choix x defs) a chaque appel
; faisait passer la frame HUD de 0.10 a 0.74 ms. On memoise les totaux et on ne
; reconstruit qu'a chaque mutation de $g_aSkillChoices (load, choix, debug F1).
Global $g_aPassiveTotalsCache[0][2] ; [logic_key, total]
Global $g_bPassiveTotalsCacheValid = False
; Signature des passifs désactivés (ids triés par ordre des choix), reconstruite
; avec le cache des totaux : entre dans la clé de cache de la page « Chez soi ».
Global $g_sPassiveDisabledSig = ""

; Rendu d'un passif désactivé dans la grille « Chez soi » (issue #1392) : icône
; désaturée et assombrie, barrée d'un trait rouge façon sens interdit.
Global Const $SKILL_CHOICE_DISABLED_BRIGHTNESS = 0.55
Global Const $SKILL_CHOICE_DISABLED_BAR_COLOR = 0xFFE0262C
Global Const $SKILL_CHOICE_DISABLED_BAR_OUTLINE_COLOR = 0xB0000000
Global Const $SKILL_CHOICE_DISABLED_BAR_WIDTH = 4
Global Const $SKILL_CHOICE_DISABLED_BAR_OUTLINE_WIDTH = 7
Global Const $SKILL_CHOICE_DISABLED_BAR_INSET = 5
Global $g_hSkillChoiceDisabledAttributes = 0

; Skills actifs affichés dans "Vos compétences actuelles" : uniquement les
; skills débloquables par choix (les skills de départ sont exclus).
Global $g_aSkillChoiceGridActives[0]
Global $g_bSkillChoiceGridActivesLoaded = False

; === Persistance ============================================================

Func SkillChoice_LoadFromDb()
    ReDim $g_aSkillChoices[0][$SKILL_CHOICE_MAX]
    $g_bSkillChoiceActive = False
    $g_iSkillChoiceContinuation = $SKILL_CHOICE_CONT_NONE
    $g_iSkillChoiceCurrent = -1

    If $g_hSaveDb = 0 Then
        Return
    EndIf

    Local $hQuery = 0
    Local $aRow
    Local $iCount = 0
    If _SQLite_Query($g_hSaveDb, "SELECT level, skill_type, proposals, chosen_skill_id, conserved_grade, disabled FROM teacher_skill_choices WHERE slot = 1 ORDER BY id", $hQuery) <> $SQLITE_OK Then
        Return
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $g_aSkillChoices[$iCount + 1][$SKILL_CHOICE_MAX]
        $g_aSkillChoices[$iCount][$SKILL_CHOICE_LEVEL] = Int(Number($aRow[0]))
        $g_aSkillChoices[$iCount][$SKILL_CHOICE_TYPE] = String($aRow[1])
        $g_aSkillChoices[$iCount][$SKILL_CHOICE_PROPOSALS] = String($aRow[2])
        $g_aSkillChoices[$iCount][$SKILL_CHOICE_CHOSEN] = Int(Number($aRow[3]))
        $g_aSkillChoices[$iCount][$SKILL_CHOICE_CONSERVED_GRADE] = Int(Number($aRow[4]))
        $g_aSkillChoices[$iCount][$SKILL_CHOICE_DISABLED] = Int(Number($aRow[5]))
        $iCount += 1
    WEnd
    _SQLite_QueryFinalize($hQuery)
    SkillChoice_InvalidatePassiveCache()
EndFunc

Func SkillChoice_SaveToDb()
    If $g_hSaveDb = 0 Then
        Return
    EndIf

    ; Ecriture groupee (DELETE + N INSERT) encadree par une transaction (issue
    ; #491). Imbriquee dans la transaction de Save_SaveGame le cas echeant.
    Save_BeginTx()
    Save_Exec("DELETE FROM teacher_skill_choices WHERE slot = 1")
    For $i = 0 To UBound($g_aSkillChoices) - 1
        Save_Exec("INSERT INTO teacher_skill_choices (slot, level, skill_type, proposals, chosen_skill_id, conserved_grade, disabled) VALUES (1, " & _
                Int($g_aSkillChoices[$i][$SKILL_CHOICE_LEVEL]) & ", " & _
                Save_Quote($g_aSkillChoices[$i][$SKILL_CHOICE_TYPE]) & ", " & _
                Save_Quote($g_aSkillChoices[$i][$SKILL_CHOICE_PROPOSALS]) & ", " & _
                Int($g_aSkillChoices[$i][$SKILL_CHOICE_CHOSEN]) & ", " & _
                Int($g_aSkillChoices[$i][$SKILL_CHOICE_CONSERVED_GRADE]) & ", " & _
                Int($g_aSkillChoices[$i][$SKILL_CHOICE_DISABLED]) & ")")
    Next
    Save_CommitTx()
EndFunc

; === Définitions passives ===================================================

Func SkillChoice_EnsurePassiveDefs()
    If $g_bPassiveSkillDefsLoaded Then
        Return
    EndIf
    If $g_hSaveDb = 0 Then
        Return
    EndIf

    Local $hQuery = 0
    Local $aRow
    Local $iCount = 0
    If _SQLite_Query($g_hSaveDb, "SELECT id, name, desc, logic_key, value, asset_path FROM passive_skills ORDER BY id", $hQuery) <> $SQLITE_OK Then
        Return
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $g_aPassiveSkillDefs[$iCount + 1][$PASSIVE_DEF_MAX]
        $g_aPassiveSkillDefs[$iCount][$PASSIVE_DEF_ID] = Int(Number($aRow[0]))
        $g_aPassiveSkillDefs[$iCount][$PASSIVE_DEF_NAME] = String($aRow[1])
        $g_aPassiveSkillDefs[$iCount][$PASSIVE_DEF_DESC] = String($aRow[2])
        $g_aPassiveSkillDefs[$iCount][$PASSIVE_DEF_LOGIC_KEY] = String($aRow[3])
        $g_aPassiveSkillDefs[$iCount][$PASSIVE_DEF_VALUE] = Int(Number($aRow[4]))
        $g_aPassiveSkillDefs[$iCount][$PASSIVE_DEF_ASSET_PATH] = String($aRow[5])
        $iCount += 1
    WEnd
    _SQLite_QueryFinalize($hQuery)
    $g_bPassiveSkillDefsLoaded = True
EndFunc

Func SkillChoice_GetPassiveDefIndex($iPassiveId)
    SkillChoice_EnsurePassiveDefs()
    For $i = 0 To UBound($g_aPassiveSkillDefs) - 1
        If Int($g_aPassiveSkillDefs[$i][$PASSIVE_DEF_ID]) = Int($iPassiveId) Then
            Return $i
        EndIf
    Next
    Return -1
EndFunc

; === Effets des passifs possédés ============================================

; Helper central de lecture des passifs (issue #241) : somme des `value` des
; skills passifs choisis (teacher_skill_choices) pour un logic_key donné.
; Retourne 0 sans skill débloqué : les effets sont alors neutres.
; Marque le cache des totaux de passifs comme perime. A appeler apres toute
; mutation de $g_aSkillChoices (choix d'un skill, chargement, debug F1).
Func SkillChoice_InvalidatePassiveCache()
    $g_bPassiveTotalsCacheValid = False
    ; Les popups de description mettent en cache des valeurs derivees des passifs
    ; (::FREEHEAL:: / ::XPBONUS::, resolus via base + offclass_gain_up) : on les
    ; force a se reconstruire pour ne pas afficher une valeur perimee (issue #545).
    SkillsUi_DisposePopupCache()
    ChezSoi_InvalidateSkillPopupCache()
    ; Toutes les competences possedees : progression infinie (issue #1367).
    Progression_SetEndless(SkillChoice_AreAllSkillsOwned())
EndFunc

; James possede-t-il toutes les competences deblocables (issue #1367) ? Chaque
; competence active a choisir et chaque niveau de passif choisi, et aucun choix
; en attente. Faux tant que la reference n'est pas chargee : une liste vide ne
; doit pas passer pour une collection complete.
Func SkillChoice_AreAllSkillsOwned()
    SkillChoice_EnsureGridActives()
    SkillChoice_EnsurePassiveDefs()
    If UBound($g_aSkillChoiceGridActives) = 0 Or UBound($g_aPassiveSkillDefs) = 0 Then
        Return False
    EndIf
    If SkillChoice_HasPending() Then
        Return False
    EndIf
    For $i = 0 To UBound($g_aSkillChoiceGridActives) - 1
        If Not SkillChoice_IsActiveSkillChosen(Int($g_aSkillChoiceGridActives[$i])) Then
            Return False
        EndIf
    Next
    For $i = 0 To UBound($g_aPassiveSkillDefs) - 1
        If Not SkillChoice_IsPassiveSkillOwned(Int($g_aPassiveSkillDefs[$i][$PASSIVE_DEF_ID])) Then
            Return False
        EndIf
    Next
    Return True
EndFunc

; Reconstruit le cache en une seule passe : somme des `value` par logic_key des
; passifs choisis. Conserve la semantique d'origine (les valeurs negatives, ex.
; reveal_students = -1, sont sommees telles quelles).
Func SkillChoice_RebuildPassiveTotalsCache()
    ReDim $g_aPassiveTotalsCache[0][2]
    $g_sPassiveDisabledSig = ""

    SkillChoice_EnsurePassiveDefs()
    ; Defs indisponibles (DB pas encore prete) : on laisse le cache invalide pour
    ; reessayer au prochain appel, comme le faisait l'ancienne version.
    If Not $g_bPassiveSkillDefsLoaded Then
        Return
    EndIf

    Local $iCacheCount = 0
    For $i = 0 To UBound($g_aSkillChoices) - 1
        If $g_aSkillChoices[$i][$SKILL_CHOICE_TYPE] <> $SKILL_CHOICE_TYPE_PASSIVE Then
            ContinueLoop
        EndIf
        Local $iChosen = Int($g_aSkillChoices[$i][$SKILL_CHOICE_CHOSEN])
        If $iChosen < 0 Then
            ContinueLoop
        EndIf
        ; Passif désactivé par le joueur (issue #1392) : sans effet.
        If Int($g_aSkillChoices[$i][$SKILL_CHOICE_DISABLED]) <> 0 Then
            $g_sPassiveDisabledSig &= $iChosen & ","
            ContinueLoop
        EndIf
        Local $iDefIndex = SkillChoice_GetPassiveDefIndex($iChosen)
        If $iDefIndex < 0 Then
            ContinueLoop
        EndIf

        Local $sKey = String($g_aPassiveSkillDefs[$iDefIndex][$PASSIVE_DEF_LOGIC_KEY])
        Local $iVal = Int($g_aPassiveSkillDefs[$iDefIndex][$PASSIVE_DEF_VALUE])

        Local $iFound = -1
        For $j = 0 To $iCacheCount - 1
            If $g_aPassiveTotalsCache[$j][0] = $sKey Then
                $iFound = $j
                ExitLoop
            EndIf
        Next
        If $iFound >= 0 Then
            $g_aPassiveTotalsCache[$iFound][1] = Int($g_aPassiveTotalsCache[$iFound][1]) + $iVal
        Else
            ReDim $g_aPassiveTotalsCache[$iCacheCount + 1][2]
            $g_aPassiveTotalsCache[$iCacheCount][0] = $sKey
            $g_aPassiveTotalsCache[$iCacheCount][1] = $iVal
            $iCacheCount += 1
        EndIf
    Next

    $g_bPassiveTotalsCacheValid = True
EndFunc

Func SkillChoice_GetPassiveTotal($sLogicKey)
    If Not $g_bPassiveTotalsCacheValid Then
        SkillChoice_RebuildPassiveTotalsCache()
    EndIf

    Local $sKey = String($sLogicKey)
    For $i = 0 To UBound($g_aPassiveTotalsCache) - 1
        If $g_aPassiveTotalsCache[$i][0] = $sKey Then
            Return Int($g_aPassiveTotalsCache[$i][1])
        EndIf
    Next
    Return 0
EndFunc

; Vrai si un passif possédé du logic_key donné porte la valeur spéciale -1
; (ex : reveal_students niv 4 = toutes les infos révélées, sans plafond).
Func SkillChoice_HasPassiveUnlimited($sLogicKey)
    SkillChoice_EnsurePassiveDefs()

    For $i = 0 To UBound($g_aSkillChoices) - 1
        If $g_aSkillChoices[$i][$SKILL_CHOICE_TYPE] <> $SKILL_CHOICE_TYPE_PASSIVE Then
            ContinueLoop
        EndIf
        Local $iChosen = Int($g_aSkillChoices[$i][$SKILL_CHOICE_CHOSEN])
        If $iChosen < 0 Or Int($g_aSkillChoices[$i][$SKILL_CHOICE_DISABLED]) <> 0 Then
            ContinueLoop
        EndIf
        Local $iDefIndex = SkillChoice_GetPassiveDefIndex($iChosen)
        If $iDefIndex < 0 Then
            ContinueLoop
        EndIf
        If String($g_aPassiveSkillDefs[$iDefIndex][$PASSIVE_DEF_LOGIC_KEY]) = String($sLogicKey) And _
                Int($g_aPassiveSkillDefs[$iDefIndex][$PASSIVE_DEF_VALUE]) < 0 Then
            Return True
        EndIf
    Next
    Return False
EndFunc

; Effets appliqués une seule fois, au moment où le passif est choisi (les
; autres effets sont relus dynamiquement via SkillChoice_GetPassiveTotal).
Func SkillChoice_ApplyImmediatePassiveEffect($iPassiveId)
    Local $iDefIndex = SkillChoice_GetPassiveDefIndex($iPassiveId)
    If $iDefIndex < 0 Then
        Return
    EndIf

    If String($g_aPassiveSkillDefs[$iDefIndex][$PASSIVE_DEF_LOGIC_KEY]) = "self_control_max_add" Then
        ; +N self-control max uniquement (le self-control courant ne bouge pas).
        ; La valeur est persistée avec le reste de la scène (hp_max).
        $g_tScene[$SCENE_PROF_HP_MAX] = Int($g_tScene[$SCENE_PROF_HP_MAX]) + Int($g_aPassiveSkillDefs[$iDefIndex][$PASSIVE_DEF_VALUE])
    EndIf
EndFunc

; === Etat des choix =========================================================

Func SkillChoice_HasPending()
    Return (SkillChoice_GetFirstPendingIndex() >= 0)
EndFunc

Func SkillChoice_GetFirstPendingIndex()
    For $i = 0 To UBound($g_aSkillChoices) - 1
        If Int($g_aSkillChoices[$i][$SKILL_CHOICE_CHOSEN]) < 0 Then
            Return $i
        EndIf
    Next
    Return -1
EndFunc

Func SkillChoice_IsActiveSkillChosen($iSkillId)
    For $i = 0 To UBound($g_aSkillChoices) - 1
        If $g_aSkillChoices[$i][$SKILL_CHOICE_TYPE] = $SKILL_CHOICE_TYPE_ACTIVE And _
                Int($g_aSkillChoices[$i][$SKILL_CHOICE_CHOSEN]) = Int($iSkillId) Then
            Return True
        EndIf
    Next
    Return False
EndFunc

Func SkillChoice_IsPassiveSkillOwned($iPassiveId)
    For $i = 0 To UBound($g_aSkillChoices) - 1
        If $g_aSkillChoices[$i][$SKILL_CHOICE_TYPE] = $SKILL_CHOICE_TYPE_PASSIVE And _
                Int($g_aSkillChoices[$i][$SKILL_CHOICE_CHOSEN]) = Int($iPassiveId) Then
            Return True
        EndIf
    Next
    Return False
EndFunc

; === Activation / désactivation des passifs (issue #1392) ===================

; Le passif obtenu $iPassiveId est-il désactivé par le joueur ?
Func SkillChoice_IsPassiveDisabled($iPassiveId)
    For $i = 0 To UBound($g_aSkillChoices) - 1
        If $g_aSkillChoices[$i][$SKILL_CHOICE_TYPE] = $SKILL_CHOICE_TYPE_PASSIVE And _
                Int($g_aSkillChoices[$i][$SKILL_CHOICE_CHOSEN]) = Int($iPassiveId) Then
            Return (Int($g_aSkillChoices[$i][$SKILL_CHOICE_DISABLED]) <> 0)
        EndIf
    Next
    Return False
EndFunc

; Signature des passifs désactivés, pour les clés de cache de rendu.
Func SkillChoice_GetPassiveDisabledSignature()
    If Not $g_bPassiveTotalsCacheValid Then
        SkillChoice_RebuildPassiveTotalsCache()
    EndIf
    Return $g_sPassiveDisabledSig
EndFunc

; Bascule le passif obtenu $iPassiveId (clic dans la grille « Chez soi ») avec
; la règle de chaîne de PassiveToggleRules_GetTargets : désactiver un niveau
; désactive les niveaux supérieurs, activer un niveau active les inférieurs.
; Reporte la variation du self-control max, invalide les caches et sauvegarde.
; Renvoie False si le passif n'est pas possédé.
Func SkillChoice_TogglePassive($iPassiveId)
    If Not SkillChoice_IsPassiveSkillOwned($iPassiveId) Then
        Return False
    EndIf
    Local $iDefIndex = SkillChoice_GetPassiveDefIndex($iPassiveId)
    If $iDefIndex < 0 Then
        Return False
    EndIf

    Local $bDisable = Not SkillChoice_IsPassiveDisabled($iPassiveId)

    ; Chaîne : tous les passifs définis de même logic_key.
    Local $sKey = String($g_aPassiveSkillDefs[$iDefIndex][$PASSIVE_DEF_LOGIC_KEY])
    Local $aChain[0]
    For $i = 0 To UBound($g_aPassiveSkillDefs) - 1
        If String($g_aPassiveSkillDefs[$i][$PASSIVE_DEF_LOGIC_KEY]) = $sKey Then
            ReDim $aChain[UBound($aChain) + 1]
            $aChain[UBound($aChain) - 1] = Int($g_aPassiveSkillDefs[$i][$PASSIVE_DEF_ID])
        EndIf
    Next
    Local $aTargets = PassiveToggleRules_GetTargets($aChain, $iPassiveId, $bDisable)

    Local $iOldSelfControlMax = SkillChoice_GetPassiveTotal("self_control_max_add")
    For $i = 0 To UBound($g_aSkillChoices) - 1
        If $g_aSkillChoices[$i][$SKILL_CHOICE_TYPE] <> $SKILL_CHOICE_TYPE_PASSIVE Then
            ContinueLoop
        EndIf
        Local $iChosen = Int($g_aSkillChoices[$i][$SKILL_CHOICE_CHOSEN])
        For $j = 0 To UBound($aTargets) - 1
            If Int($aTargets[$j]) = $iChosen Then
                $g_aSkillChoices[$i][$SKILL_CHOICE_DISABLED] = ($bDisable ? 1 : 0)
                ExitLoop
            EndIf
        Next
    Next
    SkillChoice_InvalidatePassiveCache()

    Local $iDelta = SkillChoice_GetPassiveTotal("self_control_max_add") - $iOldSelfControlMax
    If $iDelta <> 0 Then
        Local $iHp = Int($g_tScene[$SCENE_PROF_HP])
        Local $iHpMax = Int($g_tScene[$SCENE_PROF_HP_MAX])
        PassiveToggleRules_ApplySelfControlMaxDelta($iHp, $iHpMax, $iDelta)
        $g_tScene[$SCENE_PROF_HP] = $iHp
        $g_tScene[$SCENE_PROF_HP_MAX] = $iHpMax
    EndIf

    Render_InvalidateHudCache()
    Save_SaveGame()
    Return True
EndFunc

; Un skill est réservé s'il a déjà été choisi, ou s'il figure dans les
; propositions d'un choix encore en attente (évite les doublons quand
; plusieurs niveaux sont gagnés d'un coup).
Func SkillChoice_IsSkillReserved($sType, $iSkillId)
    For $i = 0 To UBound($g_aSkillChoices) - 1
        If $g_aSkillChoices[$i][$SKILL_CHOICE_TYPE] <> $sType Then
            ContinueLoop
        EndIf
        If Int($g_aSkillChoices[$i][$SKILL_CHOICE_CHOSEN]) = Int($iSkillId) Then
            Return True
        EndIf
        If Int($g_aSkillChoices[$i][$SKILL_CHOICE_CHOSEN]) < 0 Then
            Local $aProposals = StringSplit($g_aSkillChoices[$i][$SKILL_CHOICE_PROPOSALS], ",", 2)
            For $j = 0 To UBound($aProposals) - 1
                If Int(Number($aProposals[$j])) = Int($iSkillId) Then
                    Return True
                EndIf
            Next
        EndIf
    Next
    Return False
EndFunc

; === Conservation (Grandes vacances) ========================================

; Une compétence (type, id) est-elle conservée ? (conserved_grade > 0)
Func SkillChoice_IsConserved($sType, $iId)
    For $i = 0 To UBound($g_aSkillChoices) - 1
        If $g_aSkillChoices[$i][$SKILL_CHOICE_TYPE] = $sType And _
                Int($g_aSkillChoices[$i][$SKILL_CHOICE_CHOSEN]) = Int($iId) Then
            Return (Int($g_aSkillChoices[$i][$SKILL_CHOICE_CONSERVED_GRADE]) > 0)
        EndIf
    Next
    Return False
EndFunc

; Marque la compétence (type, id) comme conservée au grade $iGrade et persiste.
Func SkillChoice_SetConserved($sType, $iId, $iGrade)
    For $i = 0 To UBound($g_aSkillChoices) - 1
        If $g_aSkillChoices[$i][$SKILL_CHOICE_TYPE] = $sType And _
                Int($g_aSkillChoices[$i][$SKILL_CHOICE_CHOSEN]) = Int($iId) Then
            $g_aSkillChoices[$i][$SKILL_CHOICE_CONSERVED_GRADE] = Int($iGrade)
            SkillChoice_SaveToDb()
            Return True
        EndIf
    Next
    Return False
EndFunc

; Retire les compétences déblocables non conservées (lignes de montée de niveau)
; lors d'un passage de grade : seules subsistent les compétences conservées
; définitivement (conserved_grade > 0). Persiste et invalide le cache des passifs.
; Les propositions d'origine de chaque ligne conservée sont réduites à la seule
; compétence choisie : sinon les skills proposés mais non choisis des années
; passées resteraient marqués « vus » (semi-transparents) alors que James repart
; au niveau 1 et ne devrait connaître que les compétences réellement conservées.
Func SkillChoice_RemoveNonConserved()
    Local $aKept[0][$SKILL_CHOICE_MAX]
    Local $iN = 0
    For $i = 0 To UBound($g_aSkillChoices) - 1
        If Int($g_aSkillChoices[$i][$SKILL_CHOICE_CONSERVED_GRADE]) <= 0 Then
            ContinueLoop
        EndIf
        ReDim $aKept[$iN + 1][$SKILL_CHOICE_MAX]
        For $j = 0 To $SKILL_CHOICE_MAX - 1
            $aKept[$iN][$j] = $g_aSkillChoices[$i][$j]
        Next
        $aKept[$iN][$SKILL_CHOICE_PROPOSALS] = String(Int($aKept[$iN][$SKILL_CHOICE_CHOSEN]))
        $iN += 1
    Next
    $g_aSkillChoices = $aKept
    SkillChoice_SaveToDb()
    SkillChoice_InvalidatePassiveCache()
EndFunc

; Le prérequis de chaîne d'une compétence est-il satisfait pour la conserver ?
; Vrai si la compétence est sans chaîne (actif, ou passif seul de son logic_key)
; ou si c'est le premier tier de sa chaîne ; sinon vrai seulement si le tier
; précédent de la même chaîne (même logic_key, id inférieur immédiat possédé)
; est déjà conservé.
Func SkillChoice_IsChainPrereqConserved($sType, $iId)
    ; Les compétences actives n'ont pas de chaîne de tiers.
    If $sType <> $SKILL_CHOICE_TYPE_PASSIVE Then
        Return True
    EndIf

    SkillChoice_EnsurePassiveDefs()
    Local $iIndex = -1
    For $i = 0 To UBound($g_aPassiveSkillDefs) - 1
        If Int($g_aPassiveSkillDefs[$i][$PASSIVE_DEF_ID]) = Int($iId) Then
            $iIndex = $i
            ExitLoop
        EndIf
    Next
    If $iIndex < 0 Then
        Return True
    EndIf

    ; Tier précédent = passif possédé de même logic_key, d'id immédiatement
    ; inférieur (mêmes définitions ordonnées par id que BuildPassiveCandidates).
    Local $sKey = $g_aPassiveSkillDefs[$iIndex][$PASSIVE_DEF_LOGIC_KEY]
    Local $iPrevId = -1
    For $j = $iIndex - 1 To 0 Step -1
        If $g_aPassiveSkillDefs[$j][$PASSIVE_DEF_LOGIC_KEY] <> $sKey Then
            ContinueLoop
        EndIf
        Local $iCandId = Int($g_aPassiveSkillDefs[$j][$PASSIVE_DEF_ID])
        If SkillChoice_IsPassiveSkillOwned($iCandId) Then
            $iPrevId = $iCandId
            ExitLoop
        EndIf
    Next

    ; Pas de tier précédent possédé : c'est le premier tier détenu -> conservable.
    If $iPrevId < 0 Then
        Return True
    EndIf
    Return SkillChoice_IsConserved($SKILL_CHOICE_TYPE_PASSIVE, $iPrevId)
EndFunc

; === Tirage au passage de niveau ============================================

Func SkillChoice_OnLevelUp($iLevelReached, $sRewardType)
    Local $sType = StringLower(StringStripWS(String($sRewardType), 3))
    If $sType <> "active" And $sType <> "passive" Then
        Return
    EndIf

    Local $sProposals = SkillChoice_DrawProposals($sType)
    If $sProposals = "" Then
        ; Plus rien a debloquer dans le type prevu par le niveau : l'autre type
        ; est propose (issue #1367). Plus rien du tout : pas de choix.
        $sType = ($sType = "active") ? "passive" : "active"
        $sProposals = SkillChoice_DrawProposals($sType)
    EndIf
    If $sProposals = "" Then
        Return
    EndIf

    Local $iCount = UBound($g_aSkillChoices)
    ReDim $g_aSkillChoices[$iCount + 1][$SKILL_CHOICE_MAX]
    $g_aSkillChoices[$iCount][$SKILL_CHOICE_LEVEL] = Int($iLevelReached)
    $g_aSkillChoices[$iCount][$SKILL_CHOICE_TYPE] = ($sType = "active") ? $SKILL_CHOICE_TYPE_ACTIVE : $SKILL_CHOICE_TYPE_PASSIVE
    $g_aSkillChoices[$iCount][$SKILL_CHOICE_PROPOSALS] = $sProposals
    $g_aSkillChoices[$iCount][$SKILL_CHOICE_CHOSEN] = -1
    $g_aSkillChoices[$iCount][$SKILL_CHOICE_CONSERVED_GRADE] = 0
    SkillChoice_InvalidatePassiveCache()
EndFunc

; Tire les propositions d'un choix de type $sType ("active" ou "passive") : trois
; candidats distincts au plus, en liste d'ids separes par des virgules. "" s'il
; n'y a plus rien a proposer.
Func SkillChoice_DrawProposals($sType)
    Local $aCandidates[0]
    If $sType = "active" Then
        SkillChoice_BuildActiveCandidates($aCandidates)
    Else
        SkillChoice_BuildPassiveCandidates($aCandidates)
    EndIf
    If UBound($aCandidates) = 0 Then
        Return ""
    EndIf

    ; Tirage de 3 candidats distincts maximum (Fisher-Yates partiel).
    Local $iPickCount = 3
    If $iPickCount > UBound($aCandidates) Then
        $iPickCount = UBound($aCandidates)
    EndIf

    Local $sProposals = ""
    For $i = 0 To $iPickCount - 1
        Local $iSwap = Random($i, UBound($aCandidates) - 1, 1)
        Local $iPicked = $aCandidates[$iSwap]
        $aCandidates[$iSwap] = $aCandidates[$i]
        $aCandidates[$i] = $iPicked
        If $sProposals <> "" Then
            $sProposals &= ","
        EndIf
        $sProposals &= $iPicked
    Next
    Return $sProposals
EndFunc

; === Passifs retires de la reference ========================================

; Une sauvegarde peut citer un passif qui n'existe plus dans la table de
; reference (issue #1197 : « Self-control amélioré » n'a plus que 5 niveaux),
; comme competence choisie ou comme proposition. A appeler apres le chargement
; des choix ET de l'etat de James :
;   - une proposition disparue est retiree de sa liste ;
;   - un passif choisi disparu rend son choix au joueur, avec un nouveau tirage ;
;   - un choix en attente sans proposition restante est retire lui aussi, et
;     disparait s'il n'y a plus rien a proposer.
; Le self-control maximum, derive des passifs possedes, est alors recalcule.
; Renvoie True si la sauvegarde a ete corrigee (et les choix reecrits).
Func SkillChoice_RepairRemovedPassives()
    SkillChoice_EnsurePassiveDefs()
    If Not $g_bPassiveSkillDefsLoaded Then
        Return False
    EndIf

    Local $bChanged = False
    Local $bOwnedLost = False
    For $i = 0 To UBound($g_aSkillChoices) - 1
        If $g_aSkillChoices[$i][$SKILL_CHOICE_TYPE] <> $SKILL_CHOICE_TYPE_PASSIVE Then
            ContinueLoop
        EndIf

        Local $iChosen = Int($g_aSkillChoices[$i][$SKILL_CHOICE_CHOSEN])
        If $iChosen >= 0 And SkillChoice_GetPassiveDefIndex($iChosen) < 0 Then
            $g_aSkillChoices[$i][$SKILL_CHOICE_CHOSEN] = -1
            $g_aSkillChoices[$i][$SKILL_CHOICE_CONSERVED_GRADE] = 0
            $g_aSkillChoices[$i][$SKILL_CHOICE_PROPOSALS] = $SKILL_CHOICE_PROPOSALS_REDRAW
            $bOwnedLost = True
            $bChanged = True
            ContinueLoop
        EndIf

        Local $sKept = SkillChoice_KeepKnownPassives($g_aSkillChoices[$i][$SKILL_CHOICE_PROPOSALS])
        If $sKept <> String($g_aSkillChoices[$i][$SKILL_CHOICE_PROPOSALS]) Then
            $g_aSkillChoices[$i][$SKILL_CHOICE_PROPOSALS] = ($sKept = "" And $iChosen < 0) ? $SKILL_CHOICE_PROPOSALS_REDRAW : $sKept
            $bChanged = True
        EndIf
    Next
    If Not $bChanged Then
        Return False
    EndIf

    ; Nouveaux tirages, ligne par ligne : chaque tirage voit les propositions des
    ; lignes deja retirees, deux choix ne proposent donc pas le meme passif.
    Local $aKept[0][$SKILL_CHOICE_MAX]
    Local $iKept = 0
    For $i = 0 To UBound($g_aSkillChoices) - 1
        If String($g_aSkillChoices[$i][$SKILL_CHOICE_PROPOSALS]) = $SKILL_CHOICE_PROPOSALS_REDRAW Then
            Local $sDrawn = SkillChoice_DrawProposals("passive")
            ; Plus rien a proposer : le choix disparait.
            If $sDrawn = "" Then
                ContinueLoop
            EndIf
            $g_aSkillChoices[$i][$SKILL_CHOICE_PROPOSALS] = $sDrawn
        EndIf
        ReDim $aKept[$iKept + 1][$SKILL_CHOICE_MAX]
        For $j = 0 To $SKILL_CHOICE_MAX - 1
            $aKept[$iKept][$j] = $g_aSkillChoices[$i][$j]
        Next
        $iKept += 1
    Next
    $g_aSkillChoices = $aKept
    SkillChoice_InvalidatePassiveCache()
    SkillChoice_SaveToDb()

    If $bOwnedLost Then
        ; Meme derivation qu'au passage de grade (GrandesVacances) ; le
        ; self-control courant ne depasse pas son nouveau maximum.
        $g_tScene[$SCENE_PROF_HP_MAX] = $TEACHER_BASE_SELF_CONTROL_MAX + SkillChoice_GetPassiveTotal("self_control_max_add")
        If $g_tScene[$SCENE_PROF_HP] > $g_tScene[$SCENE_PROF_HP_MAX] Then
            $g_tScene[$SCENE_PROF_HP] = $g_tScene[$SCENE_PROF_HP_MAX]
        EndIf
        ; Ecrit tout de suite, avec les choix : sans cela, un arret du jeu avant
        ; la prochaine sauvegarde laisserait l'ancien maximum, que plus rien ne
        ; corrigerait (les choix, eux, sont deja repares).
        Save_Exec("UPDATE teacher SET hp_max = " & Int($g_tScene[$SCENE_PROF_HP_MAX]) & _
                ", hp = " & Int($g_tScene[$SCENE_PROF_HP]) & " WHERE slot = 1")
    EndIf
    Log_Info("Sauvegarde : passifs retires de la reference corriges")
    Return True
EndFunc

; Liste d'ids $sIds (separes par des virgules) reduite aux passifs qui existent
; encore, dans le meme ordre.
Func SkillChoice_KeepKnownPassives($sIds)
    Local $sKept = ""
    Local $aIds = StringSplit(String($sIds), ",", 2)
    For $i = 0 To UBound($aIds) - 1
        Local $sId = StringStripWS($aIds[$i], 8)
        If $sId = "" Then
            ContinueLoop
        EndIf
        If SkillChoice_GetPassiveDefIndex(Int(Number($sId))) < 0 Then
            ContinueLoop
        EndIf
        If $sKept <> "" Then
            $sKept &= ","
        EndIf
        $sKept &= $sId
    Next
    Return $sKept
EndFunc

Func SkillChoice_BuildActiveCandidates(ByRef $aCandidates)
    ReDim $aCandidates[0]
    If $g_hSaveDb = 0 Then
        Return
    EndIf

    Local $hQuery = 0
    Local $aRow
    If _SQLite_Query($g_hSaveDb, "SELECT skill_id FROM skill_unlocks WHERE unlock_type = 'choice' AND enabled = 1 ORDER BY skill_id", $hQuery) <> $SQLITE_OK Then
        Return
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        Local $iSkillId = Int(Number($aRow[0]))
        If SkillChoice_IsSkillReserved($SKILL_CHOICE_TYPE_ACTIVE, $iSkillId) Then
            ContinueLoop
        EndIf
        ReDim $aCandidates[UBound($aCandidates) + 1]
        $aCandidates[UBound($aCandidates) - 1] = $iSkillId
    WEnd
    _SQLite_QueryFinalize($hQuery)
EndFunc

Func SkillChoice_BuildPassiveCandidates(ByRef $aCandidates)
    ReDim $aCandidates[0]
    SkillChoice_EnsurePassiveDefs()

    For $i = 0 To UBound($g_aPassiveSkillDefs) - 1
        Local $iPassiveId = Int($g_aPassiveSkillDefs[$i][$PASSIVE_DEF_ID])
        If SkillChoice_IsSkillReserved($SKILL_CHOICE_TYPE_PASSIVE, $iPassiveId) Then
            ContinueLoop
        EndIf

        ; Un "niv N" n'est proposable que si tous les niveaux précédents de la
        ; même chaîne (même logic_key, ids inférieurs) sont déjà possédés.
        Local $bBlocked = False
        For $j = 0 To $i - 1
            If $g_aPassiveSkillDefs[$j][$PASSIVE_DEF_LOGIC_KEY] <> $g_aPassiveSkillDefs[$i][$PASSIVE_DEF_LOGIC_KEY] Then
                ContinueLoop
            EndIf
            If Not SkillChoice_IsPassiveSkillOwned(Int($g_aPassiveSkillDefs[$j][$PASSIVE_DEF_ID])) Then
                $bBlocked = True
                ExitLoop
            EndIf
        Next
        If $bBlocked Then
            ContinueLoop
        EndIf

        ReDim $aCandidates[UBound($aCandidates) + 1]
        $aCandidates[UBound($aCandidates) - 1] = $iPassiveId
    Next
EndFunc

; === Ecran de choix =========================================================

Func SkillChoice_IsActive()
    Return $g_bSkillChoiceActive
EndFunc

Func SkillChoice_Open($iContinuation)
    ; Fermeture du jeu en cours de cinematique (fast-forward, issue #571) :
    ; impossible de presenter un choix au joueur. On refuse l'ouverture pour
    ; laisser la continuation (transition de scene) se derouler ; le choix
    ; reste pending en base et sera repropose au prochain point de passage
    ; apres rechargement.
    If TeacherCutscene_IsSkippingToEnd() Then
        Return False
    EndIf

    Local $iPending = SkillChoice_GetFirstPendingIndex()
    If $iPending < 0 Then
        Return False
    EndIf

    $g_bSkillChoiceActive = True
    $g_iSkillChoiceContinuation = $iContinuation
    $g_iSkillChoiceCurrent = $iPending
    $g_iSkillChoiceHoveredCard = -1
    $g_iSkillChoiceScrollY = 0
    ReDim $g_aSkillChoiceCardRects[0][4]
    Return True
EndFunc

Func SkillChoice_Close()
    $g_bSkillChoiceActive = False
    $g_iSkillChoiceCurrent = -1
    $g_iSkillChoiceHoveredCard = -1
    ReDim $g_aSkillChoiceCardRects[0][4]
    RenderOutGameUi_DisposeCacheLayer($OUT_UI_CACHE_SKILL_CHOICE)

    ; La transition interceptée reprend là où elle s'était arrêtée. Le choix de
    ; skill (level-up) est désormais ouvert APRÈS la cinématique de James : la
    ; continuation ne relance donc pas l'animation, elle enchaîne directement sur
    ; la transition finale (cours suivant / nouvelles offres de mission).
    Local $iContinuation = $g_iSkillChoiceContinuation
    $g_iSkillChoiceContinuation = $SKILL_CHOICE_CONT_NONE
    ; Derniere competence debloquee (issue #1367) : la fete passe d'abord, la
    ; continuation reprend a sa fin.
    If Celebration_TryStartFirstTime($iContinuation) Then Return
    SkillChoice_RunContinuation($iContinuation)
EndFunc

; Suite d'une transition interrompue par le choix de skill (ou par la fete qui
; le suit, issue #1367).
Func SkillChoice_RunContinuation($iContinuation)
    Switch $iContinuation
        Case $SKILL_CHOICE_CONT_MISSION_END
            MissionEnd_Continue()
        Case $SKILL_CHOICE_CONT_GO_TO_CLASS
            Scene_SetActiveScene($SCENE_TYPE_SCHOOL)
        Case $SKILL_CHOICE_CONT_NEW_MISSION
            Home_FinalizeNewMission()
        Case $SKILL_CHOICE_CONT_HOME_PYJAMA
            ; « Partager son experience » a la maison (issue #1365) : le passage
            ; en pyjama qui suit l'action reprend apres le choix.
            Home_StartPyjamaTransition()
    EndSwitch
EndFunc

Func SkillChoice_UpdateHover($iMouseX, $iMouseY)
    $g_iSkillChoiceHoveredCard = -1
    For $i = 0 To UBound($g_aSkillChoiceCardRects) - 1
        If HitTest_PointInRectWH($iMouseX, $iMouseY, $g_aSkillChoiceCardRects[$i][0], $g_aSkillChoiceCardRects[$i][1], $g_aSkillChoiceCardRects[$i][2], $g_aSkillChoiceCardRects[$i][3]) Then
            $g_iSkillChoiceHoveredCard = $i
            Return
        EndIf
    Next
EndFunc

Func SkillChoice_HandleClick($iMouseX, $iMouseY)
    If Not $g_bSkillChoiceActive Then
        Return False
    EndIf
    If $g_iSkillChoiceCurrent < 0 Or $g_iSkillChoiceCurrent >= UBound($g_aSkillChoices) Then
        SkillChoice_Close()
        Return True
    EndIf

    For $i = 0 To UBound($g_aSkillChoiceCardRects) - 1
        If HitTest_PointInRectWH($iMouseX, $iMouseY, $g_aSkillChoiceCardRects[$i][0], $g_aSkillChoiceCardRects[$i][1], $g_aSkillChoiceCardRects[$i][2], $g_aSkillChoiceCardRects[$i][3]) Then
            Local $aProposals = StringSplit($g_aSkillChoices[$g_iSkillChoiceCurrent][$SKILL_CHOICE_PROPOSALS], ",", 2)
            If $i >= UBound($aProposals) Then
                ExitLoop
            EndIf
            $g_aSkillChoices[$g_iSkillChoiceCurrent][$SKILL_CHOICE_CHOSEN] = Int(Number($aProposals[$i]))
            If $g_aSkillChoices[$g_iSkillChoiceCurrent][$SKILL_CHOICE_TYPE] = $SKILL_CHOICE_TYPE_PASSIVE Then
                SkillChoice_ApplyImmediatePassiveEffect(Int(Number($aProposals[$i])))
            EndIf
            SkillChoice_InvalidatePassiveCache()

            ; Le choix du skill valide le passage de niveau (issue #379) : le
            ; niveau monte et l'XP redescend maintenant, pas au remplissage de la
            ; barre. Enchaîne un éventuel niveau suivant en recréant un pending.
            Teacher_ValidateLevelUp()

            Local $iNextPending = SkillChoice_GetFirstPendingIndex()
            If $iNextPending >= 0 Then
                $g_iSkillChoiceCurrent = $iNextPending
                $g_iSkillChoiceHoveredCard = -1
                $g_iSkillChoiceScrollY = 0
                ReDim $g_aSkillChoiceCardRects[0][4]
            Else
                SkillChoice_Close()
            EndIf
            ExitLoop
        EndIf
    Next
    Return True
EndFunc

; === Rendu ==================================================================

Func SkillChoice_BuildCacheKey()
    ; Le survol n'est volontairement PAS dans la cle : il est dessine hors
    ; cache par SkillChoice_DrawHoverOverlay, changer de ligne survolee ne
    ; reconstruit donc plus la page entiere (issue #563).
    Local $sKey = "skill-choice|" & RenderOutGameUi_BuildLayoutCacheKey() & "|" & $g_iSkillChoiceCurrent & "|" & $g_iSkillChoiceScrollY & "|"
    If $g_iSkillChoiceCurrent >= 0 And $g_iSkillChoiceCurrent < UBound($g_aSkillChoices) Then
        $sKey &= $g_aSkillChoices[$g_iSkillChoiceCurrent][$SKILL_CHOICE_LEVEL] & "|" & _
                $g_aSkillChoices[$g_iSkillChoiceCurrent][$SKILL_CHOICE_TYPE] & "|" & _
                $g_aSkillChoices[$g_iSkillChoiceCurrent][$SKILL_CHOICE_PROPOSALS]
    EndIf
    Return $sKey
EndFunc

; Bas de la page en pixels ecran : le contenu est agrandi par le zoom de la
; fenetre (issue #1340). Elle dépasse l'écran : la page est alors défilable à la
; molette, comme le choix de mission.
Func SkillChoice_ComputePageBottom()
    Return ZoomedPage_ToPageY(SkillChoice_ComputeContentBottom())
EndFunc

; Bas du contenu de la page, en coordonnees de base (x1).
Func SkillChoice_ComputeContentBottom()
    SkillChoice_EnsureGridActives()
    SkillChoice_EnsurePassiveDefs()
    SkillChoice_EnsureRowHeights()

    Local $iTotalCount = UBound($g_aSkillChoiceGridActives) + UBound($g_aPassiveSkillDefs)
    Local $iStep = $SKILL_CHOICE_GRID_ICON_SIZE + $SKILL_CHOICE_GRID_ICON_GAP
    Local $iGridRows = Int(($iTotalCount + $SKILL_CHOICE_GRID_COLS - 1) / $SKILL_CHOICE_GRID_COLS)
    Local $iGridH = 0
    If $iGridRows > 0 Then
        $iGridH = ($iGridRows * $iStep) - $SKILL_CHOICE_GRID_ICON_GAP
    EndIf

    Local $iContentTop = $OUT_UI_PAPER_MARGIN_TOP + $OUT_UI_CONTENT_Y
    Local $iRowsBottom = $iContentTop + $SKILL_CHOICE_ROWS_Y + SkillChoice_GetRowsHeight(UBound($g_aSkillChoiceRowH))
    ; 16 = marge avant le titre du panneau (26), puis le panneau et la marge basse.
    Return $iRowsBottom + 16 + 26 + $iGridH + (2 * $SKILL_CHOICE_GRID_PANEL_PAD) + $OUT_UI_PAPER_BOTTOM_PAD + 20
EndFunc

; Largeur du contenu de la page, en x1 (resserree a la largeur de la fenetre).
Func SkillChoice_GetContentW()
    Return $OUT_UI_PAPER_W - (2 * $OUT_UI_PAPER_PAD_X)
EndFunc

; Mesure la hauteur des lignes proposees, une fois par choix, largeur et langue.
Func SkillChoice_EnsureRowHeights()
    If $g_iSkillChoiceCurrent < 0 Or $g_iSkillChoiceCurrent >= UBound($g_aSkillChoices) Then
        ReDim $g_aSkillChoiceRowH[0]
        $g_sSkillChoiceRowsKey = ""
        Return
    EndIf
    Local $iW = SkillChoice_GetContentW()
    Local $sType = String($g_aSkillChoices[$g_iSkillChoiceCurrent][$SKILL_CHOICE_TYPE])
    Local $sKey = $g_iSkillChoiceCurrent & "|" & $sType & "|" & $g_aSkillChoices[$g_iSkillChoiceCurrent][$SKILL_CHOICE_PROPOSALS] & _
            "|" & $iW & "|" & L10n_Locale()
    If $sKey == $g_sSkillChoiceRowsKey Then Return

    Local $hGfx = $g_tEngine[$ENGINE_LOGICAL_GFX]
    Local $aProposals = StringSplit($g_aSkillChoices[$g_iSkillChoiceCurrent][$SKILL_CHOICE_PROPOSALS], ",", 2)
    ReDim $g_aSkillChoiceRowH[UBound($aProposals)]
    Local $sName = "", $sDesc = "", $iAsset = -1
    For $i = 0 To UBound($aProposals) - 1
        $g_aSkillChoiceRowH[$i] = $SKILL_CHOICE_ROW_H
        If $hGfx = 0 Then ContinueLoop
        SkillChoice_GetRowInfo($sType, Int(Number($aProposals[$i])), $sName, $sDesc, $iAsset)
        Local $iRowH = $SKILL_CHOICE_ROW_DESC_Y + $SKILL_CHOICE_ROW_BOTTOM_PAD + _
                Render_DrawInlineTokenizedText($hGfx, $sDesc, 0, 0, $FONT_MEDIUM, $SKILL_CHOICE_TEXT_COLOR, $iW - $SKILL_CHOICE_ROW_TEXT_TRIM, False)
        If $iRowH > $SKILL_CHOICE_ROW_H Then $g_aSkillChoiceRowH[$i] = $iRowH
    Next
    $g_sSkillChoiceRowsKey = $sKey
EndFunc

; Hauteur occupee par les $iCount premieres lignes, ecarts compris.
Func SkillChoice_GetRowsHeight($iCount)
    Local $iH = 0
    For $i = 0 To $iCount - 1
        $iH += $g_aSkillChoiceRowH[$i] + $SKILL_CHOICE_ROW_GAP
    Next
    Return $iH
EndFunc

Func SkillChoice_ClampScroll()
    Local $iMaxScrollY = SkillChoice_ComputePageBottom() + $SKILL_CHOICE_EXTRA_BOTTOM_SCROLL - $g_tEngine[$ENGINE_LOGICAL_HEIGHT]
    If $iMaxScrollY < 0 Then $iMaxScrollY = 0
    $g_iSkillChoiceMaxScrollY = $iMaxScrollY
    If $g_iSkillChoiceScrollY < 0 Then $g_iSkillChoiceScrollY = 0
    If $g_iSkillChoiceScrollY > $g_iSkillChoiceMaxScrollY Then $g_iSkillChoiceScrollY = $g_iSkillChoiceMaxScrollY
EndFunc

Func SkillChoice_HandleScroll($iWheelDelta)
    If Not $g_bSkillChoiceActive Then
        Return False
    EndIf

    Local $iNotches = Int(Abs($iWheelDelta) / 120)
    If $iNotches < 1 Then $iNotches = 1
    If $iWheelDelta < 0 Then
        $g_iSkillChoiceScrollY += $SKILL_CHOICE_SCROLL_STEP * ZoomedPage_GetZoom() * $iNotches
    Else
        $g_iSkillChoiceScrollY -= $SKILL_CHOICE_SCROLL_STEP * ZoomedPage_GetZoom() * $iNotches
    EndIf
    SkillChoice_ClampScroll()
    Return True
EndFunc

; Ramène les hit rects (calculés en coordonnées page) en coordonnées écran,
; en tronquant la partie hors de la vue.
Func SkillChoice_OffsetCardRects($iOffsetY)
    For $i = 0 To UBound($g_aSkillChoiceCardRects) - 1
        Local $iY = $g_aSkillChoiceCardRects[$i][1] + $iOffsetY
        Local $iH = $g_aSkillChoiceCardRects[$i][3]
        Local $iVisibleY = ($iY < 0 ? 0 : $iY)
        Local $iVisibleBottom = (($iY + $iH) > $g_tEngine[$ENGINE_LOGICAL_HEIGHT] ? $g_tEngine[$ENGINE_LOGICAL_HEIGHT] : ($iY + $iH))
        $g_aSkillChoiceCardRects[$i][1] = $iVisibleY
        $g_aSkillChoiceCardRects[$i][3] = ($iVisibleBottom > $iVisibleY ? $iVisibleBottom - $iVisibleY : 0)
    Next
EndFunc

Func SkillChoice_Draw($hGraphics)
    If Not $g_bSkillChoiceActive Or $hGraphics = 0 Then
        Return
    EndIf
    If $g_iSkillChoiceCurrent < 0 Or $g_iSkillChoiceCurrent >= UBound($g_aSkillChoices) Then
        Return
    EndIf

    Local $sType = String($g_aSkillChoices[$g_iSkillChoiceCurrent][$SKILL_CHOICE_TYPE])
    Local $iLevel = Int($g_aSkillChoices[$g_iSkillChoiceCurrent][$SKILL_CHOICE_LEVEL])
    Local $aProposals = StringSplit($g_aSkillChoices[$g_iSkillChoiceCurrent][$SKILL_CHOICE_PROPOSALS], ",", 2)
    Local $iRowCount = UBound($aProposals)
    If $iRowCount < 1 Then
        Return
    EndIf

    SkillChoice_ClampScroll()

    Local $iContentBottom = SkillChoice_ComputeContentBottom()
    Local $iPageBottom = ZoomedPage_ToPageY($iContentBottom)
    ; Le bitmap couvre aussi la marge d'over-scroll pour ne jamais blitter
    ; au-delà du fond (sinon bande noire en bas de page).
    Local $iPageH = $iPageBottom + $SKILL_CHOICE_EXTRA_BOTTOM_SCROLL
    If $iPageH < $g_tEngine[$ENGINE_LOGICAL_HEIGHT] Then
        $iPageH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]
    EndIf

    ; Page defilante : bitmap en x1, dessin direct decale du defilement en zoom
    ; (issue #1340).
    Local $hPageGraphics = ZoomedPage_BeginPage($hGraphics, $iPageH, $g_iSkillChoiceScrollY)
    If $hPageGraphics = 0 Then
        Return
    EndIf

    RenderOutGameUi_TileAsset($hPageGraphics, $ASSET_WWW_BG, 0, 0, $g_tEngine[$ENGINE_LOGICAL_WIDTH], $iPageH)
    RenderOutGameUi_DrawBackgroundDecorations($hPageGraphics, 0)
    ; Papier étendu jusqu'au bas du contenu, à sa taille finale.
    Local $iPaperBottom = $OUT_UI_PAPER_Y + $OUT_UI_PAPER_H
    If $iContentBottom > $iPaperBottom Then
        $iPaperBottom = $iContentBottom
    EndIf
    RenderOutGameUi_DrawSheet($hPageGraphics, $OUT_UI_PAPER_Y, ZoomedPage_ToPageY($iPaperBottom) - $OUT_UI_PAPER_Y)

    Local $iContentTop = $OUT_UI_PAPER_MARGIN_TOP + $OUT_UI_CONTENT_Y
    Local $iContentX = $OUT_UI_LEFT_X
    Local $iContentW = SkillChoice_GetContentW()

    ; Tout le contenu de la feuille est agrandi par le zoom (issue #1340).
    Local $hZoneGraphics = ZoomedPage_BeginZone($hPageGraphics, $iContentTop, $iContentBottom, $g_iSkillChoiceScrollY, True)
    Local $mLevel[]
    $mLevel["n"] = $iLevel
    RenderOutGameUi_DrawTextFit($hZoneGraphics, L10n_Get("SkillChoice_LevelTitle", $mLevel), $iContentX, $iContentTop, 16, $SKILL_CHOICE_TITLE_COLOR, True, $iContentW, 26)
    RenderOutGameUi_DrawTextFit($hZoneGraphics, L10n_Get("SkillChoice_ChooseNew"), $iContentX, $iContentTop + 34, 13, $SKILL_CHOICE_TEXT_COLOR, True, $iContentW, 20)

    Local $iRowY = $iContentTop + $SKILL_CHOICE_ROWS_Y
    ReDim $g_aSkillChoiceCardRects[$iRowCount][4]
    For $i = 0 To $iRowCount - 1
        SkillChoice_DrawRow($hZoneGraphics, False, $sType, Int(Number($aProposals[$i])), $iContentX, $iRowY, $iContentW, $g_aSkillChoiceRowH[$i])
        $g_aSkillChoiceCardRects[$i][0] = $iContentX
        $g_aSkillChoiceCardRects[$i][1] = $iRowY
        $g_aSkillChoiceCardRects[$i][2] = $iContentW
        $g_aSkillChoiceCardRects[$i][3] = $g_aSkillChoiceRowH[$i]
        $iRowY += $g_aSkillChoiceRowH[$i] + $SKILL_CHOICE_ROW_GAP
    Next

    SkillChoice_DrawCurrentSkillsPanel($hZoneGraphics, $iRowY + 16)
    ZoomedPage_EndZone($hPageGraphics)

    ZoomedPage_EndPage($hGraphics)

    ZoomedPage_ScaleRectCols($g_aSkillChoiceCardRects, 0, 1, 2, 3)
    SkillChoice_OffsetCardRects(-$g_iSkillChoiceScrollY)
EndFunc

; Nom, description et icone du skill propose sur une ligne.
Func SkillChoice_GetRowInfo($sType, $iSkillId, ByRef $sName, ByRef $sDesc, ByRef $iAsset)
    $sName = ""
    $sDesc = ""
    $iAsset = -1

    If $sType = $SKILL_CHOICE_TYPE_PASSIVE Then
        Local $iDefIndex = SkillChoice_GetPassiveDefIndex($iSkillId)
        If $iDefIndex >= 0 Then
            $sName = String($g_aPassiveSkillDefs[$iDefIndex][$PASSIVE_DEF_NAME])
            $sDesc = String($g_aPassiveSkillDefs[$iDefIndex][$PASSIVE_DEF_DESC])
            $iAsset = $ASSET_SKILL_PASSIVE_0 + $iSkillId
        EndIf
    Else
        Local $iSkillIndex = Skills_GetIndexById($iSkillId)
        If $iSkillIndex >= 0 Then
            $sName = String($g_aSkillCache[$iSkillIndex][$SKILL_DEF_NAME])
            $sDesc = Skills_ResolveDescValueTokens(String($g_aSkillCache[$iSkillIndex][$SKILL_DEF_DESC]))
            $iAsset = Int($g_aSkillCache[$iSkillIndex][$SKILL_DEF_ASSET_ID])
        EndIf
    EndIf
EndFunc

; Ligne proposee, de hauteur $iH (SkillChoice_EnsureRowHeights).
Func SkillChoice_DrawRow($hGraphics, $bHovered, $sType, $iSkillId, $iX, $iY, $iW, $iH)
    Local $sName = "", $sDesc = "", $iAsset = -1
    SkillChoice_GetRowInfo($sType, $iSkillId, $sName, $sDesc, $iAsset)

    ; Fond et bordure uniquement au survol. La page en cache est dessinee sans
    ; survol ; seul l'overlay hors cache passe $bHovered = True.
    If $bHovered Then
        RenderOutGameUi_FillRect($hGraphics, $iX - 2, $iY - 2, $iW + 4, $iH + 4, $SKILL_CHOICE_ROW_HOVER_BORDER_COLOR)
        RenderOutGameUi_FillRect($hGraphics, $iX, $iY, $iW, $iH, $SKILL_CHOICE_ROW_HOVER_BG_COLOR)
    EndIf

    If $iAsset >= 0 And $g_aAssets[$iAsset] <> 0 Then
        Render_DrawAssetScreenToGraphics($hGraphics, $iAsset, $iX + 8, $iY + Int(($iH - Render_GetAssetHeight($iAsset)) / 2), 1)
    EndIf

    Local $iTextX = $iX + $SKILL_CHOICE_ROW_TEXT_X
    Local $iTextW = $iW - $SKILL_CHOICE_ROW_TEXT_TRIM
    RenderOutGameUi_DrawTextFit($hGraphics, $sName, $iTextX, $iY + 8, 11, $SKILL_CHOICE_TITLE_COLOR, True, $iTextW, 18)
    Render_DrawInlineTokenizedText($hGraphics, $sDesc, $iTextX, $iY + $SKILL_CHOICE_ROW_DESC_Y, $FONT_MEDIUM, $SKILL_CHOICE_TEXT_COLOR, $iTextW)
EndFunc

; Surbrillance de la ligne survolee, dessinee hors cache par-dessus le calque
; blitte (patron des issues #421/#349). Le fond hover etant opaque, la ligne
; complete est redessinee par-dessus : rendu identique a l'ancien dessin dans
; la page, sans reconstruire celle-ci. Position ecran recalculee comme dans
; SkillChoice_Draw (les hit rects, eux, sont tronques a l'ecran).
Func SkillChoice_DrawHoverOverlay($hGraphics)
    If Not $g_bSkillChoiceActive Or $hGraphics = 0 Or $g_iSkillChoiceHoveredCard < 0 Then
        Return
    EndIf
    If $g_iSkillChoiceCurrent < 0 Or $g_iSkillChoiceCurrent >= UBound($g_aSkillChoices) Then
        Return
    EndIf

    Local $sType = String($g_aSkillChoices[$g_iSkillChoiceCurrent][$SKILL_CHOICE_TYPE])
    Local $aProposals = StringSplit($g_aSkillChoices[$g_iSkillChoiceCurrent][$SKILL_CHOICE_PROPOSALS], ",", 2)
    If $g_iSkillChoiceHoveredCard >= UBound($aProposals) Then
        Return
    EndIf

    Local $iContentTop = $OUT_UI_PAPER_MARGIN_TOP + $OUT_UI_CONTENT_Y
    Local $iContentX = $OUT_UI_LEFT_X
    Local $iContentW = SkillChoice_GetContentW()
    SkillChoice_EnsureRowHeights()
    Local $iRowY = $iContentTop + $SKILL_CHOICE_ROWS_Y + SkillChoice_GetRowsHeight($g_iSkillChoiceHoveredCard)
    Local $iRowH = $g_aSkillChoiceRowH[$g_iSkillChoiceHoveredCard]

    ; Zoom de la fenetre (issue #1340) : la ligne est dessinee en x1 dans un
    ; calque, agrandie et decalee du defilement a la pose.
    If ZoomedPage_IsZoomed() Then
        Local $hZone = ZoomedPage_BeginZone($hGraphics, $iRowY - 2, $iRowY + $iRowH + 2, $g_iSkillChoiceScrollY)
        SkillChoice_DrawRow($hZone, True, $sType, Int(Number($aProposals[$g_iSkillChoiceHoveredCard])), $iContentX, $iRowY, $iContentW, $iRowH)
        ZoomedPage_EndZone($hGraphics)
        Return
    EndIf
    SkillChoice_DrawRow($hGraphics, True, $sType, Int(Number($aProposals[$g_iSkillChoiceHoveredCard])), $iContentX, $iRowY - $g_iSkillChoiceScrollY, $iContentW, $iRowH)
EndFunc

; Bandeau du haut, dessine hors cache par-dessus le calque blitte et decale du
; defilement : la page defile en un bloc, bandeau inclus (US #887, patron de
; ChezSoi_Render). La page etant construite DANS le calque en cache, le bandeau
; ne peut pas y etre dessine : il est compose apres le blit, comme le survol.
Func SkillChoice_DrawTopBarOverlay($hGraphics)
    If Not $g_bSkillChoiceActive Or $hGraphics = 0 Then
        Return
    EndIf

    RenderOutGameUi_DrawTopBar($hGraphics, -$g_iSkillChoiceScrollY)
EndFunc

; === Panneau "Vos compétences actuelles" ====================================

Func SkillChoice_EnsureGridActives()
    If $g_bSkillChoiceGridActivesLoaded Then
        Return
    EndIf
    If $g_hSaveDb = 0 Then
        Return
    EndIf

    Local $sSql = "SELECT skill_id FROM skill_unlocks WHERE unlock_type = 'choice' AND enabled = 1 ORDER BY skill_id"
    Local $hQuery = 0
    Local $aRow
    If _SQLite_Query($g_hSaveDb, $sSql, $hQuery) <> $SQLITE_OK Then
        Return
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $g_aSkillChoiceGridActives[UBound($g_aSkillChoiceGridActives) + 1]
        $g_aSkillChoiceGridActives[UBound($g_aSkillChoiceGridActives) - 1] = Int(Number($aRow[0]))
    WEnd
    _SQLite_QueryFinalize($hQuery)
    $g_bSkillChoiceGridActivesLoaded = True
EndFunc

; Un skill a été "vu" s'il est apparu dans les propositions (ou le choix)
; d'au moins un passage de niveau.
Func SkillChoice_HasSkillBeenSeen($sType, $iSkillId)
    For $i = 0 To UBound($g_aSkillChoices) - 1
        If $g_aSkillChoices[$i][$SKILL_CHOICE_TYPE] <> $sType Then
            ContinueLoop
        EndIf
        If Int($g_aSkillChoices[$i][$SKILL_CHOICE_CHOSEN]) = Int($iSkillId) Then
            Return True
        EndIf
        Local $aProposals = StringSplit($g_aSkillChoices[$i][$SKILL_CHOICE_PROPOSALS], ",", 2)
        For $j = 0 To UBound($aProposals) - 1
            If Int(Number($aProposals[$j])) = Int($iSkillId) Then
                Return True
            EndIf
        Next
    Next
    Return False
EndFunc

Func SkillChoice_DrawIconScaled($hGraphics, $iAsset, $iX, $iY, $iSize, $fAlpha)
    If $iAsset < 0 Or $g_aAssets[$iAsset] = 0 Then
        Return
    EndIf

    Local $iSrcW = Render_GetAssetWidth($iAsset)
    Local $iSrcH = Render_GetAssetHeight($iAsset)
    If $iSrcW < 1 Or $iSrcH < 1 Then
        Return
    EndIf

    If $fAlpha >= 0.995 Then
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$iAsset], $iX, $iY, $iSize, $iSize)
        Return
    EndIf

    ; Handle partage (issue #737), ne pas disposer.
    Local $hAttributes = Render_ApplyFadeImageAttributes($fAlpha)
    If $hAttributes = 0 Then
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$iAsset], $iX, $iY, $iSize, $iSize)
        Return
    EndIf
    _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$iAsset], 0, 0, $iSrcW, $iSrcH, $iX, $iY, $iSize, $iSize, $hAttributes)
EndFunc

; Etat d'affichage d'un skill dans la grille : jamais vu = What.png semi
; transparent, vu dans un tirage = icône semi transparente, débloqué = opaque.
; $bForceSeen (mode débug Chez soi) force le rendu « déjà vu » (icône réelle
; semi transparente) même pour un skill jamais vu, au lieu de What.png.
Func SkillChoice_DrawGridSkillIcon($hGraphics, $sType, $iSkillId, $iAsset, $bUnlocked, $iX, $iY, $bForceSeen = False)
    If $bUnlocked Then
        SkillChoice_DrawIconScaled($hGraphics, $iAsset, $iX, $iY, $SKILL_CHOICE_GRID_ICON_SIZE, 1.0)
    ElseIf $bForceSeen Or SkillChoice_HasSkillBeenSeen($sType, $iSkillId) Then
        SkillChoice_DrawIconScaled($hGraphics, $iAsset, $iX, $iY, $SKILL_CHOICE_GRID_ICON_SIZE, $SKILL_CHOICE_SEEN_ALPHA)
    Else
        SkillChoice_DrawIconScaled($hGraphics, $ASSET_WWW_ICON_WHAT, $iX, $iY, $SKILL_CHOICE_GRID_ICON_SIZE, $SKILL_CHOICE_SEEN_ALPHA)
    EndIf
EndFunc

; Passif obtenu mais désactivé (issue #1392) : icône en niveaux de gris assombrie,
; barrée d'un trait rouge (haut-gauche vers bas-droite) cerné de sombre.
Func SkillChoice_DrawDisabledPassiveIcon($hGraphics, $iAsset, $iX, $iY, $iSize)
    If $iAsset >= 0 And $g_aAssets[$iAsset] <> 0 Then
        Local $iSrcW = Render_GetAssetWidth($iAsset)
        Local $iSrcH = Render_GetAssetHeight($iAsset)
        Local $hAttributes = SkillChoice_GetDisabledAttributes()
        If $iSrcW > 0 And $iSrcH > 0 And $hAttributes <> 0 Then
            _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $g_aAssets[$iAsset], 0, 0, $iSrcW, $iSrcH, $iX, $iY, $iSize, $iSize, $hAttributes)
        Else
            SkillChoice_DrawIconScaled($hGraphics, $iAsset, $iX, $iY, $iSize, $SKILL_CHOICE_SEEN_ALPHA)
        EndIf
    EndIf

    Local $iInset = $SKILL_CHOICE_DISABLED_BAR_INSET
    Local $iX1 = $iX + $iInset
    Local $iY1 = $iY + $iInset
    Local $iX2 = $iX + $iSize - $iInset
    Local $iY2 = $iY + $iSize - $iInset
    Local $iOldSmoothing = _GDIPlus_GraphicsGetSmoothingMode($hGraphics)
    _GDIPlus_GraphicsSetSmoothingMode($hGraphics, 4) ; anticrénelage 8x4 (comme Tutorial)
    Local $hOutline = _GDIPlus_PenCreate($SKILL_CHOICE_DISABLED_BAR_OUTLINE_COLOR, $SKILL_CHOICE_DISABLED_BAR_OUTLINE_WIDTH)
    _GDIPlus_GraphicsDrawLine($hGraphics, $iX1, $iY1, $iX2, $iY2, $hOutline)
    _GDIPlus_PenDispose($hOutline)
    Local $hBar = _GDIPlus_PenCreate($SKILL_CHOICE_DISABLED_BAR_COLOR, $SKILL_CHOICE_DISABLED_BAR_WIDTH)
    _GDIPlus_GraphicsDrawLine($hGraphics, $iX1, $iY1, $iX2, $iY2, $hBar)
    _GDIPlus_PenDispose($hBar)
    _GDIPlus_GraphicsSetSmoothingMode($hGraphics, $iOldSmoothing)
EndFunc

; Attributs d'image partagés du rendu désactivé (matrice niveaux de gris x
; luminosité), créés à la demande et libérés par le registre de disposers.
Func SkillChoice_GetDisabledAttributes()
    If $g_hSkillChoiceDisabledAttributes <> 0 Then
        Return $g_hSkillChoiceDisabledAttributes
    EndIf
    Local $hAttributes = _GDIPlus_ImageAttributesCreate()
    If $hAttributes = 0 Then
        Return 0
    EndIf
    ; ColorMatrix 5x5, index 1-based en ligne : sortie R=G=B = luminance x luminosité.
    Local $fB = $SKILL_CHOICE_DISABLED_BRIGHTNESS
    Local $tMatrix = _GDIPlus_ColorMatrixCreate()
    For $iCol = 0 To 2
        DllStructSetData($tMatrix, "m", 0.299 * $fB, 1 + $iCol)
        DllStructSetData($tMatrix, "m", 0.587 * $fB, 6 + $iCol)
        DllStructSetData($tMatrix, "m", 0.114 * $fB, 11 + $iCol)
    Next
    DllStructSetData($tMatrix, "m", 1, 19)
    _GDIPlus_ImageAttributesSetColorMatrix($hAttributes, 0, True, $tMatrix)
    $g_hSkillChoiceDisabledAttributes = $hAttributes
    Render_RegisterDisposer("SkillChoice_DisposeDisabledAttributes")
    Return $hAttributes
EndFunc

Func SkillChoice_DisposeDisabledAttributes()
    If $g_hSkillChoiceDisabledAttributes <> 0 Then
        _GDIPlus_ImageAttributesDispose($g_hSkillChoiceDisabledAttributes)
        $g_hSkillChoiceDisabledAttributes = 0
    EndIf
EndFunc

Func SkillChoice_DrawCurrentSkillsPanel($hGraphics, $iY)
    SkillChoice_EnsureGridActives()
    SkillChoice_EnsurePassiveDefs()

    Local $iActiveCount = UBound($g_aSkillChoiceGridActives)
    Local $iPassiveCount = UBound($g_aPassiveSkillDefs)
    Local $iTotalCount = $iActiveCount + $iPassiveCount
    If $iTotalCount < 1 Then
        Return
    EndIf

    Local $iStep = $SKILL_CHOICE_GRID_ICON_SIZE + $SKILL_CHOICE_GRID_ICON_GAP
    Local $iGridW = ($SKILL_CHOICE_GRID_COLS * $iStep) - $SKILL_CHOICE_GRID_ICON_GAP
    Local $iGridRows = Int(($iTotalCount + $SKILL_CHOICE_GRID_COLS - 1) / $SKILL_CHOICE_GRID_COLS)
    Local $iGridH = ($iGridRows * $iStep) - $SKILL_CHOICE_GRID_ICON_GAP
    Local $iPanelPad = $SKILL_CHOICE_GRID_PANEL_PAD
    Local $iPanelW = $iGridW + (2 * $iPanelPad)
    Local $iPanelH = $iGridH + (2 * $iPanelPad)
    Local $iPanelX = $OUT_UI_PAPER_X + Int(($OUT_UI_PAPER_W - $iPanelW) / 2)

    Local $sPanelTitle = L10n_Get("SkillChoice_CurrentTitle")
    Local $iTitleW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sPanelTitle, 13, True)
    RenderOutGameUi_DrawTextFit($hGraphics, $sPanelTitle, $OUT_UI_PAPER_X + Int(($OUT_UI_PAPER_W - $iTitleW) / 2), $iY, 13, $SKILL_CHOICE_TEXT_COLOR, True, $OUT_UI_PAPER_W, 20)

    Local $iPanelY = $iY + 26
    RenderOutGameUi_FillRect($hGraphics, $iPanelX, $iPanelY, $iPanelW, $iPanelH, $SKILL_CHOICE_GRID_PANEL_BG_COLOR)

    For $i = 0 To $iTotalCount - 1
        Local $iIconX = $iPanelX + $iPanelPad + (Mod($i, $SKILL_CHOICE_GRID_COLS) * $iStep)
        Local $iIconY = $iPanelY + $iPanelPad + (Int($i / $SKILL_CHOICE_GRID_COLS) * $iStep)

        If $i < $iActiveCount Then
            Local $iSkillId = Int($g_aSkillChoiceGridActives[$i])
            Local $iAsset = -1
            Local $iSkillIndex = Skills_GetIndexById($iSkillId)
            If $iSkillIndex >= 0 Then
                $iAsset = Int($g_aSkillCache[$iSkillIndex][$SKILL_DEF_ASSET_ID])
            EndIf
            SkillChoice_DrawGridSkillIcon($hGraphics, $SKILL_CHOICE_TYPE_ACTIVE, $iSkillId, $iAsset, Skills_IsUnlocked($iSkillId), $iIconX, $iIconY)
        Else
            Local $iPassiveId = Int($g_aPassiveSkillDefs[$i - $iActiveCount][$PASSIVE_DEF_ID])
            SkillChoice_DrawGridSkillIcon($hGraphics, $SKILL_CHOICE_TYPE_PASSIVE, $iPassiveId, $ASSET_SKILL_PASSIVE_0 + $iPassiveId, SkillChoice_IsPassiveSkillOwned($iPassiveId), $iIconX, $iIconY)
        EndIf
    Next
EndFunc
