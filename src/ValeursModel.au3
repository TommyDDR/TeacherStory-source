#include-once

; Donnees des "valeurs du passe" (tableaux affiches au clic sur un cadre de la
; chambre, issue #429). Chargees depuis la table `valeurs` (cf. ValeursDb.au3)
; dans un tableau global, et helpers de mise en forme du texte de la popup.

Global Enum _
    $VALEUR_DEF_ID = 0, _
    $VALEUR_DEF_METIER, _
    $VALEUR_DEF_NOM, _
    $VALEUR_DEF_TITRE, _
    $VALEUR_DEF_DESC, _
    $VALEUR_DEF_CHAPEAU, _
    $VALEUR_DEF_MAX

Global $g_aValeurDefs[0][$VALEUR_DEF_MAX]
Global $g_aValeurIdToIndex[0]

; Numero special de la valeur "du present" (James Norray) : cas particulier de
; toutes les regles d'affichage.
Global Const $VALEUR_PRESENT_ID = 8
; Numero de la valeur "de l'eternel" (issue #1373) : le tableau cache derriere
; la pile de papier, hors numerotation des valeurs du passe.
Global Const $VALEUR_ETERNAL_ID = 9

Func Valeurs_LoadDefinitions()
    ReDim $g_aValeurDefs[0][$VALEUR_DEF_MAX]
    ReDim $g_aValeurIdToIndex[0]

    Local $aRows[0][$VALEUR_DEF_MAX]
    If Not ValeursDb_LoadDefinitions($aRows) Then
        Return False
    EndIf

    ReDim $g_aValeurDefs[UBound($aRows)][$VALEUR_DEF_MAX]
    For $i = 0 To UBound($aRows) - 1
        For $j = 0 To $VALEUR_DEF_MAX - 1
            $g_aValeurDefs[$i][$j] = $aRows[$i][$j]
        Next
    Next

    Local $iMaxId = -1
    For $i = 0 To UBound($g_aValeurDefs) - 1
        If Int($g_aValeurDefs[$i][$VALEUR_DEF_ID]) > $iMaxId Then
            $iMaxId = Int($g_aValeurDefs[$i][$VALEUR_DEF_ID])
        EndIf
    Next
    If $iMaxId >= 0 Then
        ReDim $g_aValeurIdToIndex[$iMaxId + 1]
        For $i = 0 To UBound($g_aValeurIdToIndex) - 1
            $g_aValeurIdToIndex[$i] = -1
        Next
        For $i = 0 To UBound($g_aValeurDefs) - 1
            $g_aValeurIdToIndex[Int($g_aValeurDefs[$i][$VALEUR_DEF_ID])] = $i
        Next
    EndIf

    Return (UBound($g_aValeurDefs) > 0)
EndFunc

Func Valeurs_GetIndexById($iId)
    $iId = Int($iId)
    If $iId < 0 Or $iId >= UBound($g_aValeurIdToIndex) Then
        Return -1
    EndIf
    Return $g_aValeurIdToIndex[$iId]
EndFunc

Func Valeurs_GetFieldById($iId, $iField)
    Local $iIndex = Valeurs_GetIndexById($iId)
    If $iIndex < 0 Then Return ""
    Return $g_aValeurDefs[$iIndex][$iField]
EndFunc

; Asset du tableau pour l'id donne (1..9). 0 si hors borne.
Func Valeurs_GetAssetById($iId)
    $iId = Int($iId)
    Switch $iId
        Case 1
            Return $ASSET_HOME_TABLEAU_1
        Case 2
            Return $ASSET_HOME_TABLEAU_2
        Case 3
            Return $ASSET_HOME_TABLEAU_3
        Case 4
            Return $ASSET_HOME_TABLEAU_4
        Case 5
            Return $ASSET_HOME_TABLEAU_5
        Case 6
            Return $ASSET_HOME_TABLEAU_6
        Case 7
            Return $ASSET_HOME_TABLEAU_7
        Case 8
            Return $ASSET_HOME_TABLEAU_8
        Case 9
            Return $ASSET_HOME_TABLEAU_9
    EndSwitch
    Return 0
EndFunc

; Premiere ligne de la popup. Les valeurs "du passe" sont numerotees a rebours :
; le tableau 1 (le plus ancien debloque) est la "Septieme valeur", ... le tableau
; 7 la "Premiere". Le tableau 8 est un cas particulier ("valeur du present"),
; le tableau 9 aussi ("valeur de l'eternel", issue #1373).
Func Valeurs_BuildHeaderLine($iId)
    $iId = Int($iId)
    If $iId = $VALEUR_ETERNAL_ID Then
        Return L10n_Get("Valeur_HeaderEternal")
    EndIf
    If $iId = $VALEUR_PRESENT_ID Then
        Return L10n_Get("Valeur_HeaderPresent")
    EndIf
    Local $aOrdinaux[7] = [ _
            L10n_Get("Ordinal_Septieme"), L10n_Get("Ordinal_Sixieme"), _
            L10n_Get("Ordinal_Cinquieme"), L10n_Get("Ordinal_Quatrieme"), _
            L10n_Get("Ordinal_Troisieme"), L10n_Get("Ordinal_Deuxieme"), _
            L10n_Get("Ordinal_Premiere")]
    If $iId < 1 Or $iId > 7 Then Return ""
    Local $mP[]
    $mP["ordinal"] = $aOrdinaux[$iId - 1]
    Return L10n_Get("Valeur_HeaderPast", $mP)
EndFunc

; "le shérif" / "l'architecte" : "l'" si le metier commence par une voyelle,
; "le " sinon.
Func Valeurs_MetierWithArticle($sMetier)
    $sMetier = String($sMetier)
    If $sMetier = "" Then Return ""
    Local $sFirst = StringLower(StringLeft($sMetier, 1))
    If StringInStr("aeiouyàâäéèêëîïôöûü", $sFirst, 2) > 0 Then
        Return "l'" & $sMetier
    EndIf
    Return "le " & $sMetier
EndFunc

; Ligne "Représentée par ...". Cas particuliers pour la valeur du present et
; celle de l'eternel (sans metier, issue #1373).
Func Valeurs_BuildRepresenteeLine($iId)
    $iId = Int($iId)
    If $iId = $VALEUR_ETERNAL_ID Then
        Local $mEternal[]
        $mEternal["who"] = Valeurs_GetFieldById($iId, $VALEUR_DEF_NOM)
        Return L10n_Get("Valeur_RepresenteeEternal", $mEternal)
    EndIf
    If $iId = $VALEUR_PRESENT_ID Then
        Return L10n_Get("Valeur_RepresenteePresent")
    EndIf
    Local $sMetier = Valeurs_GetFieldById($iId, $VALEUR_DEF_METIER)
    Local $sNom = Valeurs_GetFieldById($iId, $VALEUR_DEF_NOM)
    Local $mP[]
    $mP["who"] = Valeurs_MetierWithArticle($sMetier) & " " & $sNom
    Return L10n_Get("Valeur_RepresenteePast", $mP)
EndFunc
