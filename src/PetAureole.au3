#include-once

; ============================================================================
; Aureole du chouchou (US #828)
; ----------------------------------------------------------------------------
; L'eleve qui porte l'etat « Chouchou » ($STUDENT_ETAT_ID_FAVORITE) affiche une
; aureole au-dessus de sa tete, qui monte et descend de +/- 2 px en continu. Il
; n'y a jamais qu'un chouchou a la fois (Skills_HandleSelectFavorite retire
; l'etat a tous les autres avant de le poser).
;
; Trois points de conception :
;  - L'aureole n'est PAS cuite dans le composite de table (cache #226/#737) :
;    elle s'anime par frame et salirait sinon le composite de sa table a chaque
;    frame. Elle se dessine donc en direct, dans sa propre passe.
;  - Elle est dessinee APRES le tri de profondeur de la classe : elle passe donc
;    devant l'eleve et devant tout le decor de la salle, jamais masquee par une
;    table de la rangee avant. Mais les points de vie/ennui doivent rester
;    par-dessus elle, or ils sont cuits dans le composite de table et donc deja
;    blittes a ce stade : on les redessine juste apres l'aureole. Un seul
;    chouchou a la fois, donc au plus deux blits de plus par frame.
;  - Elle est dessinee a l'echelle 1:1, hors $WORLD_RENDER_SCALE : le sprite est
;    deja a la taille voulue a l'ecran. Seul son POINT D'ANCRAGE suit l'eleve
;    dans le monde ; les offsets ci-dessous sont donc en pixels ecran.
; ============================================================================

; --- Reglages d'ancrage (pixels ecran, relatifs a l'ancre de l'eleve) --------
; Le sprite assets/images/gfx/aureole.png fait 26x16 : anneau opaque (y=3..13)
; entoure d'un halo degrade. Ces deux valeurs sont les seules a toucher pour
; recaler l'aureole. X centre l'anneau sur la tete ($STUDENT_HEAD_WIDTH unites
; monde de large, soit 24 px ecran) ; Y pose le bas de l'anneau a hauteur du haut
; des points de vie/ennui (ancre - 10 px, cf. les sites d'appel de
; Render_DrawStudentBars).
Global Const $PET_AUREOLE_OFFSET_X = -1
Global Const $PET_AUREOLE_OFFSET_Y = -23

; --- Flottement vertical ----------------------------------------------------
; Sinusoide arrondie au pixel ecran : l'aureole passe donc par -2, -1, 0, 1, 2,
; sans sous-pixel.
Global Const $PET_AUREOLE_FLOAT_AMPLITUDE = 2
Global Const $PET_AUREOLE_FLOAT_PERIOD_MS = 1800
Global Const $PET_AUREOLE_PI = 3.14159265358979

; Horloge du flottement, demarree paresseusement au premier dessin : l'aureole
; boucle sans fin tant qu'il y a un chouchou, aucun etat par eleve n'est necessaire.
Global $g_hPetAureoleTimer = 0

; Decalage vertical courant, en pixels ecran.
Func PetAureole_GetFloatOffsetY($fElapsedMs)
    If $PET_AUREOLE_FLOAT_PERIOD_MS <= 0 Then
        Return 0
    EndIf
    Local $fPhase = Mod($fElapsedMs, $PET_AUREOLE_FLOAT_PERIOD_MS) / $PET_AUREOLE_FLOAT_PERIOD_MS
    Return Round(Sin($fPhase * 2 * $PET_AUREOLE_PI) * $PET_AUREOLE_FLOAT_AMPLITUDE)
EndFunc

; Passe de dessin, appelee une fois par frame juste apres le tri de profondeur de
; la classe. Un seul balayage de $g_aStudentActiveStates (etats de tous les eleves
; confondus) plutot qu'un State_FindActiveStateIndex par eleve, comme la bulle de
; sommeil : a ~24 eleves et 500 FPS vises, la difference est mesurable.
Func PetAureole_Draw()
    If $g_aAssets[$ASSET_AUREOLE] = 0 Then
        Return
    EndIf
    Local $iCount = UBound($g_aStudentActiveStates)
    If $iCount = 0 Then
        Return
    EndIf

    If $g_hPetAureoleTimer = 0 Then
        $g_hPetAureoleTimer = TimerInit()
    EndIf
    Local $iFloatY = PetAureole_GetFloatOffsetY(TimerDiff($g_hPetAureoleTimer))

    For $i = 0 To $iCount - 1
        If Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_ETAT_ID]) <> $STUDENT_ETAT_ID_FAVORITE Then
            ContinueLoop
        EndIf
        Local $iStudent = Int($g_aStudentActiveStates[$i][$STATE_ACTIVE_STUDENT_ID])
        ; Meme predicat que le bonus de chouchou cote logique (cf.
        ; Skills_GetFavoriteStudentIndex) : un chouchou vaincu, en retard, exclu ou
        ; aux toilettes ne donne plus rien, il ne porte donc plus son aureole.
        If Not State_IsStudentActive($iStudent) Then
            ContinueLoop
        EndIf
        ; Sortie de classe (issue #638) : ses points de vie/ennui sont masques, on
        ; ne peut donc pas les redessiner par-dessus -- et l'aureole partirait avec
        ; lui vers la porte. Elle s'eteint le temps de la sortie.
        If StudentWalk_IsExitRunner($iStudent) Then
            ContinueLoop
        EndIf
        PetAureole_DrawForStudent($iStudent, $iFloatY)
    Next
EndFunc

Func PetAureole_DrawForStudent($iStudent, $iFloatY)
    Local $iScreenX = Render_WorldToScreenX($g_aStudents[$iStudent][$STUDENT_WORLD_X])
    Local $iScreenY = Render_WorldToScreenY($g_aStudents[$iStudent][$STUDENT_WORLD_Y])
    Local $hGraphics = $g_tEngine[$ENGINE_LOGICAL_GFX]

    Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_AUREOLE, _
            $iScreenX + $PET_AUREOLE_OFFSET_X, $iScreenY + $PET_AUREOLE_OFFSET_Y + $iFloatY)
    ; Points de vie/ennui redessines par-dessus : memes coordonnees que l'appel
    ; d'origine dans Render_DrawStudentUpper, deja consomme par la passe de
    ; profondeur (le composite de table est blitte, la bitmap des barres est en
    ; cache -- ce second appel ne la reconstruit pas).
    Render_DrawStudentBars($iStudent, $iScreenX + Render_ScaledSize(6), $iScreenY - Render_ScaledSize(5))
EndFunc
