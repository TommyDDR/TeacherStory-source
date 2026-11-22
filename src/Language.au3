#include-once

; ============================================================================
; Langue du jeu (issue #1415) : choix, persistance et changement a chaud
; ----------------------------------------------------------------------------
; Trois langues jouables, comme l'original : francais (reference), anglais,
; espagnol ($L10N_LOCALES, Localization.au3).
;
; Au demarrage (Language_InitAtStartup, apres l'ouverture de la sauvegarde), la
; langue est, par priorite :
;   1. l'argument de ligne de commande /lang <code> (test, sans rien enregistrer) ;
;   2. le reglage enregistre (app_settings, cle $LANGUAGE_SETTING_KEY) ;
;   3. la langue de Windows si elle est jouable ;
;   4. le francais.
;
; Le selecteur du bandeau superieur du hub appelle Language_Set : la langue
; change tout de suite, sans relancer le jeu. Tout ce qui est resolu au rendu
; (L10n_Get, tirages, donnees de reference) suit seul ; ce qui garde du texte
; deja resolu est rafraichi ici :
;   - les donnees de reference en base (Save_ApplyReferenceTranslations) ;
;   - leurs copies en memoire (definitions d'objets, skills, etats...), dont on
;     ne remplace QUE les colonnes de texte : recharger une definition entiere
;     remettrait a zero un etat de partie (scores du classement, cooldowns) ;
;   - les caches de rendu qui contiennent du texte.
; ============================================================================

Global Const $LANGUAGE_SETTING_KEY = "language"

; Langue de demarrage, selon les priorites ci-dessus.
Func Language_ResolveStartupLocale()
    Local $sCmd = Language_GetCommandLineLocale()
    If $sCmd <> "" Then Return $sCmd

    Local $sSaved = Save_GetSetting($LANGUAGE_SETTING_KEY, "")
    If L10n_IsSupportedLocale($sSaved) Then Return L10n_NormalizeLocale($sSaved)

    Local $sSystem = L10n_LocaleFromOsLang(@OSLang)
    If $sSystem <> "" Then Return $sSystem

    Return $L10N_DEFAULT_LOCALE
EndFunc

; Locale passee par /lang <code> (ou -lang <code>), "" sinon ou si elle n'est
; pas jouable.
Func Language_GetCommandLineLocale()
    For $i = 1 To $CmdLine[0] - 1
        Local $sArg = StringLower($CmdLine[$i])
        If $sArg = "/lang" Or $sArg = "-lang" Then
            If L10n_IsSupportedLocale($CmdLine[$i + 1]) Then Return L10n_NormalizeLocale($CmdLine[$i + 1])
            Return ""
        EndIf
    Next
    Return ""
EndFunc

; A appeler une fois la sauvegarde ouverte et AVANT le chargement des
; definitions (objets, skills...) : charge la langue de demarrage et traduit les
; donnees de reference qu'elles vont lire.
Func Language_InitAtStartup()
    Local $sLocale = Language_ResolveStartupLocale()
    If $sLocale <> L10n_Locale() Then L10n_Init($sLocale)
    Save_ApplyReferenceTranslations(L10n_GetDataMap())
    Log_Info("Langue : " & L10n_Locale())
EndFunc

; Change la langue du jeu tout de suite et l'enregistre. Retourne False si la
; langue n'est pas jouable ou deja active.
Func Language_Set($sLocale)
    If Not L10n_IsSupportedLocale($sLocale) Then Return False
    $sLocale = L10n_NormalizeLocale($sLocale)
    If $sLocale = L10n_Locale() Then Return False

    L10n_Init($sLocale)
    Save_ApplyReferenceTranslations(L10n_GetDataMap())
    Language_RefreshReferenceTexts()
    Save_SetSetting($LANGUAGE_SETTING_KEY, $sLocale)
    Language_InvalidateTextCaches()
    Log_Info("Langue changee : " & $sLocale)
    Return True
EndFunc

; Recopie le texte des donnees de reference (tout juste traduit en base) dans
; les definitions chargees en memoire au demarrage. Seules les colonnes de texte
; changent : ordre, identifiants et etat de partie restent tels quels.
Func Language_RefreshReferenceTexts()
    __Language_RefreshColumn($g_aItemDefs, $ITEM_DEF_ID, "items", "id", "name", $ITEM_DEF_NAME)
    __Language_RefreshColumn($g_aItemDefs, $ITEM_DEF_ID, "items", "id", "desc", $ITEM_DEF_DESC)
    __Language_RefreshColumn($g_aItemDefs, $ITEM_DEF_ID, "items", "id", "flavor", $ITEM_DEF_FLAVOR)
    __Language_RefreshColumn($g_aCollectionItemDefs, $COLLECTION_ITEM_DEF_ID, "collection_items", "id", "name", $COLLECTION_ITEM_DEF_NAME)
    __Language_RefreshColumn($g_aCollectionItemDefs, $COLLECTION_ITEM_DEF_ID, "collection_items", "id", "desc", $COLLECTION_ITEM_DEF_DESC)
    __Language_RefreshColumn($g_aValeurDefs, $VALEUR_DEF_ID, "valeurs", "id", "metier", $VALEUR_DEF_METIER)
    __Language_RefreshColumn($g_aValeurDefs, $VALEUR_DEF_ID, "valeurs", "id", "nom", $VALEUR_DEF_NOM)
    __Language_RefreshColumn($g_aValeurDefs, $VALEUR_DEF_ID, "valeurs", "id", "titre", $VALEUR_DEF_TITRE)
    __Language_RefreshColumn($g_aValeurDefs, $VALEUR_DEF_ID, "valeurs", "id", "description", $VALEUR_DEF_DESC)
    __Language_RefreshColumn($g_aRankingTeachers, $RANKING_T_ID, "ranking_teachers", "id", "name", $RANKING_T_NAME)
    __Language_RefreshColumn($g_aRankingTeachers, $RANKING_T_ID, "ranking_teachers", "id", "profile", $RANKING_T_PROFILE)
    ; Assistants : la ligne du tableau EST le roster_index (pas de colonne id).
    __Language_RefreshColumn($g_aAssistantDefs, -1, "assistants", "roster_index", "name", $ASSISTANT_DEF_NAME)
    __Language_RefreshColumn($g_aAssistantDefs, -1, "assistants", "roster_index", "short_name", $ASSISTANT_DEF_SHORT_NAME)
    __Language_RefreshColumn($g_aAssistantDefs, -1, "assistants", "roster_index", "description", $ASSISTANT_DEF_DESC)
    __Language_RefreshColumn($g_aSkillCache, $SKILL_DEF_ID, "skills", "id", "name", $SKILL_DEF_NAME)
    __Language_RefreshColumn($g_aSkillCache, $SKILL_DEF_ID, "skills", "id", "desc", $SKILL_DEF_DESC)
    __Language_RefreshColumn($g_aStateDefinitions, $STATE_DEF_ID, "etats", "id", "name", $STATE_DEF_NAME)
    __Language_RefreshColumn($g_aStateDefinitions, $STATE_DEF_ID, "etats", "id", "desc", $STATE_DEF_DESC)
    __Language_RefreshColumn($g_aPassiveSkillDefs, $PASSIVE_DEF_ID, "passive_skills", "id", "name", $PASSIVE_DEF_NAME)
    __Language_RefreshColumn($g_aPassiveSkillDefs, $PASSIVE_DEF_ID, "passive_skills", "id", "desc", $PASSIVE_DEF_DESC)
    __Language_RefreshColumn($g_aCharacters, $CHARACTER_DEF_ID, "characters", "id", "name", $CHARACTER_DEF_NAME)
    __Language_RefreshColumn($g_aStudentAttacks, $STUDENT_ATTACK_DEF_ID, "student_attacks", "id", "name", $STUDENT_ATTACK_DEF_NAME)
    ; Prenoms et noms : simples listes, relues telles quelles. Seuls les eleves
    ; tires ensuite les utilisent ; ceux deja en classe gardent leur nom.
    Data_LoadStudentNames()
    ; Les totaux de passifs mettent en cache des descriptions resolues.
    SkillChoice_InvalidatePassiveCache()
EndFunc

; Remplace, ligne par ligne, le champ $iTextField de $aDefs par la colonne $sCol
; de $sTable. La ligne est retrouvee par son id ($iIdField) ou, si $iIdField
; vaut -1, par son indice (tableau indexe par la colonne cle).
Func __Language_RefreshColumn(ByRef $aDefs, $iIdField, $sTable, $sKeyCol, $sCol, $iTextField)
    If $g_hSaveDb = 0 Or Not IsArray($aDefs) Or UBound($aDefs, 0) <> 2 Then Return
    Local $aRes, $iRows, $iCols
    If _SQLite_GetTable2d($g_hSaveDb, "SELECT " & $sKeyCol & ", " & $sCol & " FROM " & $sTable & ";", _
            $aRes, $iRows, $iCols) <> $SQLITE_OK Then Return

    Local $mText[]
    For $r = 1 To $iRows
        $mText[String(Int($aRes[$r][0]))] = String($aRes[$r][1])
    Next

    For $i = 0 To UBound($aDefs) - 1
        Local $sId = String(($iIdField < 0) ? $i : Int($aDefs[$i][$iIdField]))
        If MapExists($mText, $sId) Then $aDefs[$i][$iTextField] = $mText[$sId]
    Next
EndFunc

; Vide les caches de rendu qui gardent du texte deja dessine : ils se
; reconstruisent a la frame suivante, dans la nouvelle langue. Les caches
; indexes par leur texte (mesures, textes detoures) n'ont pas besoin d'etre
; vides mais le sont aussi, pour liberer l'ancienne langue.
Func Language_InvalidateTextCaches()
    Render_DisposeOutlinedTextCache()
    Render_DisposeHudCache()
    Render_DisposeTargetingTitleCache()
    Render_DisposeRoomChronoTextCache()
    Render_DisposeOffClassTipCache()
    Render_DisposeDecorNameTipCache()
    Render_DisposeStaffRoomCoffeePopupCache()
    Render_DisposeStaffRoomDecorPopupCache()
    RoomChronoTip_DisposeCache()
    SkillsUi_DisposePopupCache()
    ChezSoi_InvalidateSkillPopupCache()
    ChezSoi_DisposePopupCache()
    ChezSoi_DisposePageCache()
    ForumScreen_DisposePageCache()
    RankingScreen_DisposePageCache()
    GrandesVacances_DisposePageCache()
    HomeDecoMenu_DisposeCache()
    MissionEnd_DisposeConfiscatedTipCache()
    PetUnlockOverlay_DisposePanelCache()
    AssistVisual_DisposeTipCache()
    ValeurTableau_DisposeCaches()
    XmasGift_InvalidateCaches()
    StudentInfo_Dispose()
    RenderOutGameUi_DisposePopupCaches()
    RenderOutGameUi_DisposeCache()
    Render_InvalidateAllCaches()
EndFunc
