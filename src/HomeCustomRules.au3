#include-once

; === Regles de personnalisation de l'appartement (issue #1378) ==============
;
; Fonctions pures (aucune dependance au jeu) calquees sur HomeCustomizerData et
; HomeCustomizer de l'original. Elles travaillent sur les tables de reference
; chargees par HomeUnlocks (cf. Save_EnsureHomeCustom) :
;
;   $aLevels[n][2]  : niveau, missions terminees cumulees requises ;
;   $aCustom[n][5]  : niveau, element, frame, couleur (0/1), cle du texte,
;                     dans l'ordre du XML ;
;   $aColorable[n][2] : element, frame teintable.
;
; Un element est designe par son id de l'original ("roomWall", "sofa"...).

Global Enum $HCR_LEVEL_NIVEAU, $HCR_LEVEL_MISSIONS, $HCR_LEVEL_FIELDS
Global Enum $HCR_CUSTOM_NIVEAU, $HCR_CUSTOM_ELEMENT, $HCR_CUSTOM_FRAME, $HCR_CUSTOM_COLORS, $HCR_CUSTOM_TEXT, $HCR_CUSTOM_FIELDS
Global Enum $HCR_COLORABLE_ELEMENT, $HCR_COLORABLE_FRAME, $HCR_COLORABLE_FIELDS

; Niveau d'appartement atteint avec $iMissions missions terminees : le plus haut
; niveau dont le palier est atteint (1 au minimum).
Func HomeCustomRules_LevelForMissions(ByRef $aLevels, $iMissions)
    Local $iLevel = 1
    For $i = 0 To UBound($aLevels) - 1
        If Int($aLevels[$i][$HCR_LEVEL_MISSIONS]) <= $iMissions And Int($aLevels[$i][$HCR_LEVEL_NIVEAU]) > $iLevel Then
            $iLevel = Int($aLevels[$i][$HCR_LEVEL_NIVEAU])
        EndIf
    Next
    Return $iLevel
EndFunc

; Cles des textes de tous les niveaux dont le palier vaut EXACTEMENT $iMissions,
; par niveau croissant (vide si aucun). Plusieurs niveaux peuvent partager un
; palier (13 et 14 a 48 missions) : leurs textes s'affichent ensemble dans le
; bloc « Niveau de vie augmente » du recap de fin de mission.
Func HomeCustomRules_TextKeysAtMissions(ByRef $aLevels, ByRef $aCustom, $iMissions)
    Local $aKeys[0]
    For $i = 0 To UBound($aLevels) - 1
        If Int($aLevels[$i][$HCR_LEVEL_MISSIONS]) <> $iMissions Or Int($aLevels[$i][$HCR_LEVEL_NIVEAU]) <= 1 Then ContinueLoop
        Local $aLevelKeys = HomeCustomRules_TextKeys($aCustom, Int($aLevels[$i][$HCR_LEVEL_NIVEAU]))
        For $k = 0 To UBound($aLevelKeys) - 1
            ReDim $aKeys[UBound($aKeys) + 1]
            $aKeys[UBound($aKeys) - 1] = $aLevelKeys[$k]
        Next
    Next
    Return $aKeys
EndFunc

; Frames disponibles d'un element au niveau $iLevel, dans l'ordre du XML
; (getAvailableValues : toute ligne de niveau <= courant portant une frame).
Func HomeCustomRules_Frames(ByRef $aCustom, $sElement, $iLevel)
    Local $aFrames[0]
    For $i = 0 To UBound($aCustom) - 1
        If Int($aCustom[$i][$HCR_CUSTOM_NIVEAU]) > $iLevel Then ContinueLoop
        If $aCustom[$i][$HCR_CUSTOM_ELEMENT] <> $sElement Then ContinueLoop
        Local $iFrame = Int($aCustom[$i][$HCR_CUSTOM_FRAME])
        If $iFrame <= 0 Then ContinueLoop
        ReDim $aFrames[UBound($aFrames) + 1]
        $aFrames[UBound($aFrames) - 1] = $iFrame
    Next
    Return $aFrames
EndFunc

; Couleur debloquee : une ligne de niveau <= courant porte l'attribut colors.
Func HomeCustomRules_AllowColors(ByRef $aCustom, $sElement, $iLevel)
    For $i = 0 To UBound($aCustom) - 1
        If Int($aCustom[$i][$HCR_CUSTOM_NIVEAU]) > $iLevel Then ContinueLoop
        If $aCustom[$i][$HCR_CUSTOM_ELEMENT] <> $sElement Then ContinueLoop
        If Int($aCustom[$i][$HCR_CUSTOM_COLORS]) <> 0 Then Return True
    Next
    Return False
EndFunc

; Cles des textes de deblocage du niveau $iLevel, dans l'ordre du XML.
Func HomeCustomRules_TextKeys(ByRef $aCustom, $iLevel)
    Local $aKeys[0]
    For $i = 0 To UBound($aCustom) - 1
        If Int($aCustom[$i][$HCR_CUSTOM_NIVEAU]) <> $iLevel Then ContinueLoop
        If String($aCustom[$i][$HCR_CUSTOM_TEXT]) = "" Then ContinueLoop
        ReDim $aKeys[UBound($aKeys) + 1]
        $aKeys[UBound($aKeys) - 1] = String($aCustom[$i][$HCR_CUSTOM_TEXT])
    Next
    Return $aKeys
EndFunc

; La frame $iFrame de l'element porte-t-elle un clip `_colorize` ?
Func HomeCustomRules_IsColorable(ByRef $aColorable, $sElement, $iFrame)
    For $i = 0 To UBound($aColorable) - 1
        If $aColorable[$i][$HCR_COLORABLE_ELEMENT] = $sElement And Int($aColorable[$i][$HCR_COLORABLE_FRAME]) = $iFrame Then
            Return True
        EndIf
    Next
    Return False
EndFunc

; Position de $iFrame dans la liste des frames disponibles (-1 si absente).
Func HomeCustomRules_FrameIndex(ByRef $aFrames, $iFrame)
    For $i = 0 To UBound($aFrames) - 1
        If Int($aFrames[$i]) = $iFrame Then Return $i
    Next
    Return -1
EndFunc

; Frame suivante au clic (nextFrame) : la suivante de la liste, retour au debut
; apres la derniere. Une frame hors liste repart de la premiere.
Func HomeCustomRules_NextFrame(ByRef $aFrames, $iFrame)
    If UBound($aFrames) = 0 Then Return 1
    Local $iIndex = HomeCustomRules_FrameIndex($aFrames, $iFrame) + 1
    If $iIndex >= UBound($aFrames) Then $iIndex = 0
    Return Int($aFrames[$iIndex])
EndFunc

; Frame gardee au chargement : elle-meme si disponible, sinon la premiere
; (frame 1 de l'initialisation).
Func HomeCustomRules_ValidFrame(ByRef $aFrames, $iFrame)
    If HomeCustomRules_FrameIndex($aFrames, $iFrame) >= 0 Then Return $iFrame
    If UBound($aFrames) = 0 Then Return 1
    Return Int($aFrames[0])
EndFunc

; Teinte effectivement appliquee (applyColor) : la couleur memorisee si la frame
; courante est teintable, aucune (-1) sinon. La couleur reste memorisee : elle
; revient en repassant sur une frame teintable.
Func HomeCustomRules_AppliedColor($iStoredColor, $bFrameColorable)
    If Not $bFrameColorable Or $iStoredColor < 0 Then Return -1
    Return $iStoredColor
EndFunc
