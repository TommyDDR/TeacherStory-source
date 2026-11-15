#include-once

; Chapeaux de James debloques selon le grade (issue #444).
;
; - La cle du chapeau ("cowboy", "tricorne", ...) est stockee dans la colonne
;   `chapeau` de la table `valeurs` : la valeur d'id i correspond au chapeau
;   debloque au grade i+1 (grade 1 = tete nue, grade 2 = 1er chapeau, ...).
; - Le nom de fichier est reconstruit en interne :
;     assets/images/chapeaux/chapeau_<cle>.png       (James de face)
;     assets/images/chapeaux/chapeau_<cle>-2.png      (James de dos)
;   Ce sont les bitmaps de l'original, ecrits par tools\build_james_sheet.au3
;   avec leur placement (issue #1141, cf. Hats_GetFramePlacement).
; - Le chapeau porte (touche « c ») est memorise dans $g_sSelectedHat et
;   persiste dans la table teacher (colonne selected_hat). "" = tete nue.

; Variantes de bitmap chargees par chapeau.
Global Enum _
    $HAT_BMP_FRONT = 0, _
    $HAT_BMP_FRONT_FLIP, _
    $HAT_BMP_BACK, _
    $HAT_BMP_BACK_FLIP, _
    $HAT_BMP_MAX

; Cles ordonnees : index 0 = chapeau du grade 2, ... index 7 = chapeau du grade 9.
Global $g_aHatKeys[0]
; Bitmaps charges, memes index que $g_aHatKeys.
Global $g_aHatBitmaps[0][$HAT_BMP_MAX]
; Chapeau actuellement porte ("" = tete nue).
Global $g_sSelectedHat = ""

; Construit la liste ordonnee des cles depuis les definitions `valeurs` deja
; chargees (Valeurs_LoadDefinitions), puis charge les bitmaps face/dos + miroirs.
; A appeler au chargement des assets (apres Valeurs_LoadDefinitions).
Func Hats_LoadAssets()
    ReDim $g_aHatKeys[0]
    ReDim $g_aHatBitmaps[0][$HAT_BMP_MAX]

    Local $iCount = 0
    For $i = 0 To UBound($g_aValeurDefs) - 1
        Local $sKey = String($g_aValeurDefs[$i][$VALEUR_DEF_CHAPEAU])
        If $sKey = "" Then ContinueLoop

        Local $hFront = Render_LoadImage("assets/images/chapeaux/chapeau_" & $sKey & ".png")
        Local $hBack = Render_LoadImage("assets/images/chapeaux/chapeau_" & $sKey & "-2.png")

        ReDim $g_aHatKeys[$iCount + 1]
        ReDim $g_aHatBitmaps[$iCount + 1][$HAT_BMP_MAX]
        $g_aHatKeys[$iCount] = $sKey
        $g_aHatBitmaps[$iCount][$HAT_BMP_FRONT] = $hFront
        $g_aHatBitmaps[$iCount][$HAT_BMP_BACK] = $hBack
        $g_aHatBitmaps[$iCount][$HAT_BMP_FRONT_FLIP] = ($hFront <> 0) ? Render_CreateMirroredBitmap($hFront) : 0
        $g_aHatBitmaps[$iCount][$HAT_BMP_BACK_FLIP] = ($hBack <> 0) ? Render_CreateMirroredBitmap($hBack) : 0
        $iCount += 1
    Next
EndFunc

; Nombre de chapeaux debloques selon le grade courant (grade - 1, borne).
Func Hats_GetUnlockedCount()
    Local $iCount = Int($g_tScene[$SCENE_PROF_GRADE]) - 1
    If $iCount < 0 Then $iCount = 0
    If $iCount > UBound($g_aHatKeys) Then $iCount = UBound($g_aHatKeys)
    Return $iCount
EndFunc

; Index (dans $g_aHatKeys) du chapeau porte, ou -1 si tete nue / introuvable.
Func Hats_GetSelectedIndex()
    If $g_sSelectedHat = "" Then Return -1
    For $i = 0 To UBound($g_aHatKeys) - 1
        If $g_aHatKeys[$i] = $g_sSelectedHat Then Return $i
    Next
    Return -1
EndFunc

; Touche « c » : fait defiler le chapeau porte parmi [tete nue] + [debloques],
; puis reboucle. Persiste immediatement.
Func Hats_CycleSelected()
    Local $iUnlocked = Hats_GetUnlockedCount()
    If $iUnlocked <= 0 Then
        ; Grade 1 : aucun chapeau disponible.
        If $g_sSelectedHat <> "" Then
            $g_sSelectedHat = ""
            Save_SaveTeacherState()
        EndIf
        Return
    EndIf

    ; Position courante dans le cycle : 0 = tete nue, 1..iUnlocked = chapeaux.
    Local $iPos = 0
    Local $iSel = Hats_GetSelectedIndex()
    If $iSel >= 0 And $iSel < $iUnlocked Then
        $iPos = $iSel + 1
    EndIf

    Local $iNext = Mod($iPos + 1, $iUnlocked + 1)
    If $iNext = 0 Then
        $g_sSelectedHat = ""
    Else
        $g_sSelectedHat = $g_aHatKeys[$iNext - 1]
    EndIf
    Save_SaveTeacherState()
EndFunc

; --- Placement sur la tete de James (issue #1141) -----------------------------
; L'original pose le chapeau par un calque « _hat » dans chaque image de chaque
; pose (symbole « hats » de face, « hats back » de dos), et chaque chapeau a sa
; place dans ce symbole. Les deux sont generes depuis le .fla (JamesClipsData.au3)
; et se composent ici : ancre de la colonne o placement du bitmap du chapeau.
; Rend le coin haut-gauche du bitmap (px du cadre logique de James), apres le
; miroir de direction $bFlipX, et la variante a dessiner (dos ? retournee ?).
; False quand la pose ne porte pas de chapeau (pyjama, choc, lit...). La rotation
; que quelques poses donnent au calque (penche de la charge) n'est pas reprise.
Func Hats_GetFramePlacement($iHatIndex, $iAnim, $iFrame, $bFlipX, ByRef $fLeft, ByRef $fTop, ByRef $bBack, _
        ByRef $bMirrored)
    If $iHatIndex < 0 Or $iHatIndex >= UBound($g_aHatKeys) Then Return False
    Local $aA
    If Not JamesClip_GetHatAnchor($iAnim, $iFrame, $aA) Then Return False
    $bBack = JamesClip_IsBack($iAnim)
    Local $fPa = 1, $fPx = 0, $fPy = 0
    If Not JamesClip_GetHatPlacement($g_aHatKeys[$iHatIndex], $bBack, $fPa, $fPx, $fPy) Then Return False

    ; Ancre A = [a, b, c, d, tx, ty] composee avec le bitmap P = [pa, 0, 0, 1, px, py].
    Local $fA = $aA[0] * $fPa
    Local $fTx = $aA[0] * $fPx + $aA[2] * $fPy + $aA[4]
    Local $fTy = $aA[1] * $fPx + $aA[3] * $fPy + $aA[5]
    ; Miroir de direction : x -> largeur du cadre - x.
    If $bFlipX Then
        $fA = -$fA
        $fTx = $JAMES_FRAME_WIDTH - $fTx
    EndIf

    Local $iVariant = $bBack ? $HAT_BMP_BACK : $HAT_BMP_FRONT
    Local $hHat = $g_aHatBitmaps[$iHatIndex][$iVariant]
    If $hHat = 0 Then Return False
    $bMirrored = ($fA < 0)
    $fLeft = $bMirrored ? ($fTx - _GDIPlus_ImageGetWidth($hHat)) : $fTx
    $fTop = $fTy
    Return True
EndFunc
