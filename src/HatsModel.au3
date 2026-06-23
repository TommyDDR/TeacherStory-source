#include-once

; Chapeaux de James debloques selon le grade (issue #444).
;
; - La cle du chapeau ("cowboy", "tricorne", ...) est stockee dans la colonne
;   `chapeau` de la table `valeurs` : la valeur d'id i correspond au chapeau
;   debloque au grade i+1 (grade 1 = tete nue, grade 2 = 1er chapeau, ...).
; - Le nom de fichier est reconstruit en interne :
;     assets/images/chapeaux/chapeau_<cle>.png       (James de face)
;     assets/images/chapeaux/chapeau_<cle>-2.png      (James de dos)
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

; --- Offset 1 : ancrage de la tete par animation / frame ---------------------
; Placement du chapeau sur la tete de James pour une animation et une frame.
;   $bShow     : dessiner le chapeau pour cette anim ?
;   $iHeadCx   : abscisse (px frame) du centre de la tete (avant flip).
;   $iHeadBotY : ordonnee (px frame) ou repose le bas du chapeau sur la tete.
;   $bBack     : utiliser la variante de dos ("-2") ?
; Valeurs de base par animation ; un ajustement fin par frame peut etre ajoute
; dans le second Switch (la tete bouge au fil des frames d'une meme animation).
Func Hats_GetAnimPlacement($iAnim, $iFrame, ByRef $bShow, ByRef $iHeadCx, ByRef $iHeadBotY, ByRef $bBack)
    $bShow = True
    $iHeadCx = 13
    $iHeadBotY = 8
    $bBack = False

    Switch $iAnim
        ; --- Poses de dos (variante "-2") -------------------------------------
        Case $JAMES_ANIM_STAND_BACK, $JAMES_ANIM_WALK_BACK, $JAMES_ANIM_CHARGE_BACK, _
                $JAMES_ANIM_FURAX_RUN_BACK, $JAMES_ANIM_TAPE_PIED_BACK, $JAMES_ANIM_BACKBOARD
            $bBack = True

        ; --- Poses sans chapeau (tete cachee / hors-sujet) --------------------
        Case $JAMES_ANIM_SIT_BED, $JAMES_ANIM_WAKEUP, $JAMES_ANIM_PIJAMA_WALK_FACE, _
                $JAMES_ANIM_PIJAMA_WALK_BACK, $JAMES_ANIM_RELAX, $JAMES_ANIM_SUPERJAMES
            $bShow = False
    EndSwitch

    ; --- Ajustement fin par frame (delta ajoute a l'ancrage ci-dessus) --------
    ; A remplir au calibrage : surcharger $iHeadCx / $iHeadBotY selon $iFrame
    ; pour suivre le balancement de la tete dans une animation. Exemple :
    ;   If $iAnim = $JAMES_ANIM_WALK_FACE And $iFrame = 1 Then $iHeadBotY += 1
EndFunc

; --- Offset 2 : decalage additionnel propre a chaque chapeau ------------------
; Chaque chapeau a sa propre forme / marge interne dans son PNG ; ce decalage
; (px frame) s'ajoute a l'ancrage de la tete. $iDx est applique avant le miroir.
; Valeurs distinctes selon que James est de face ou de dos ($bBack), la silhouette
; (et donc le placement du chapeau) differant entre les deux.
Func Hats_GetHatOffset($iHatIndex, $bBack, ByRef $iDx, ByRef $iDy)
    $iDx = 0
    $iDy = 0
    If $iHatIndex < 0 Or $iHatIndex >= UBound($g_aHatKeys) Then Return

    If $bBack Then
        ; --- James de dos (variante "-2") -------------------------------------
        Switch $g_aHatKeys[$iHatIndex]
            Case "cowboy"
                $iDx = 0
                $iDy = 10
            Case "tricorne"
                $iDx = -1
                $iDy = 10
            Case "templier"
                $iDx = -4
                $iDy = 14
            Case "centurion"
                $iDx = -3
                $iDy = 14
            Case "egyptien"
                $iDx = -1
                $iDy = 12
            Case "peruvien"
                $iDx = -2
                $iDy = 15
            Case "trex"
                $iDx = 0
                $iDy = 12
            Case "tizoc"
                $iDx = 0
                $iDy = 10
        EndSwitch
    Else
        ; --- James de face ----------------------------------------------------
        Switch $g_aHatKeys[$iHatIndex]
            Case "cowboy"
                $iDx = 0
                $iDy = 10
            Case "tricorne"
                $iDx = -1
                $iDy = 10
            Case "templier"
                $iDx = -4
                $iDy = 14
            Case "centurion"
                $iDx = -3
                $iDy = 14
            Case "egyptien"
                $iDx = -1
                $iDy = 12
            Case "peruvien"
                $iDx = -2
                $iDy = 15
            Case "trex"
                $iDx = 0
                $iDy = 12
            Case "tizoc"
                $iDx = 0
                $iDy = 10
        EndSwitch
    EndIf
EndFunc
