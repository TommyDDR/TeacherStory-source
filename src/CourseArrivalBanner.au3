#include-once
#include <GDIPlus.au3>

; ============================================================================
; Banniere matiere + salle a l'arrivee en classe (issue #650)
; ----------------------------------------------------------------------------
; Pendant la cinematique d'arrivee en cours (School_BuildArrivalCutscene),
; au moment ou James marche dans le couloir, deux textes empiles s'affichent
; en haut de l'ecran : le type de cours (Mission_GetCourseTypeName) puis,
; juste en dessous, le nom de la salle (cle L10n PlaceNameClass), qui entre
; avec 1 s de retard sur la matiere. Meme patron que le texte flottant
; "Tour X" (cf. TurnAnnounce.au3) : timer seul, pas d'Update, tout est
; calcule au Draw a partir du TimerInit(). Bordure du meme style que le
; splash "Enseignez !" ($TCS_SPLASH_OUTLINE_THICKNESS a $TCS_SPLASH_FONT_SIZE,
; cf. TeacherCutscene.au3), mise a l'echelle de la police de chaque ligne
; (CourseArrivalBanner_GetOutlineThickness) : une bordure a epaisseur fixe
; ecrase un texte en police plus petite (issue #650).
;
; Animation par ligne (identique pour les deux, decalee de
; $COURSE_ARRIVAL_BANNER_PLACE_DELAY_MS pour la salle) :
; - Entree : ease-out depuis le haut de l'ecran (hors-champ) en 250 ms.
; - Maintien : 2 s a position fixe.
; - Sortie : fondu (fade out) en 1 s.
;
; Hors classe (issue #1286) : la meme banniere annonce la salle des profs et la
; maison a l'arrivee de James, comme announcePlace de l'original (Manager.hx
; l. 1058 : placeName(Tx.PlaceNameHq / PlaceNameHome, 0xFFFFFF, 2)). Une seule
; ligne, en blanc, dans la police de la matiere ; elle peut partir en differe
; (« 1000 >> announcePlace() » de l'entree a la maison).
; ============================================================================

Global Const $COURSE_ARRIVAL_BANNER_SUBJECT_FONT = 3
Global Const $COURSE_ARRIVAL_BANNER_PLACE_FONT = 2
Global Const $COURSE_ARRIVAL_BANNER_SUBJECT_COLOR = 0xFF99AC08
Global Const $COURSE_ARRIVAL_BANNER_SUBJECT_OUTLINE = 0xFF565D00
Global Const $COURSE_ARRIVAL_BANNER_PLACE_COLOR = 0xFFB6C0CE
Global Const $COURSE_ARRIVAL_BANNER_PLACE_OUTLINE = 0xFF535D6D
Global Const $COURSE_ARRIVAL_BANNER_TOP_Y = 5
Global Const $COURSE_ARRIVAL_BANNER_LINE_GAP = 2
Global Const $COURSE_ARRIVAL_BANNER_ENTER_MS = 250
Global Const $COURSE_ARRIVAL_BANNER_HOLD_MS = 2000
Global Const $COURSE_ARRIVAL_BANNER_EXIT_MS = 1000
Global Const $COURSE_ARRIVAL_BANNER_PLACE_DELAY_MS = 1000 ; "Salle 42" entre 1 s apres la matiere
; Lieu hors classe : blanc de l'original, contour a 40 % de luminosite comme le
; GlowFilter de placeName (Color.setLuminosityInt(col, 0.4)).
Global Const $COURSE_ARRIVAL_BANNER_ROOM_COLOR = $COLOR_WHITE
Global Const $COURSE_ARRIVAL_BANNER_ROOM_OUTLINE = 0xFF666666
; Entree a la maison : « 1000 >> announcePlace() » (Manager.hx l. 1361).
Global Const $COURSE_ARRIVAL_BANNER_HOME_DELAY_MS = 1000

Global $g_hCourseArrivalBannerTimer = 0    ; TimerInit() de l'anim, 0 = inactif
Global $g_sCourseArrivalBannerSubject = "" ; texte matiere, fige au declenchement
Global $g_sCourseArrivalBannerPlace = ""   ; texte salle, fige au declenchement ("" : pas de 2e ligne)
; Couleurs de la premiere ligne et retard de depart, figes au declenchement.
Global $g_iCourseArrivalBannerSubjectColor = $COURSE_ARRIVAL_BANNER_SUBJECT_COLOR
Global $g_iCourseArrivalBannerSubjectOutline = $COURSE_ARRIVAL_BANNER_SUBJECT_OUTLINE
Global $g_iCourseArrivalBannerDelayMs = 0

; Arme la banniere avec la matiere de la mission en cours et le nom de la salle.
Func CourseArrivalBanner_Trigger($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    ; Animations coupees (US #1075) : pas de banniere.
    If Anim_IsDisabled() Then Return
    $g_sCourseArrivalBannerSubject = Mission_GetCourseTypeName($g_tMission[$MISSION_COURSE_TYPE])
    $g_sCourseArrivalBannerPlace = L10n_Get("PlaceNameClass")
    $g_iCourseArrivalBannerSubjectColor = $COURSE_ARRIVAL_BANNER_SUBJECT_COLOR
    $g_iCourseArrivalBannerSubjectOutline = $COURSE_ARRIVAL_BANNER_SUBJECT_OUTLINE
    $g_iCourseArrivalBannerDelayMs = 0
    $g_hCourseArrivalBannerTimer = TimerInit()
EndFunc

; Arme la banniere d'un lieu hors classe : son nom seul (cle L10n), apres
; $iDelayMs.
Func CourseArrivalBanner_TriggerRoom($sPlaceKey, $iDelayMs = 0)
    If Anim_IsDisabled() Then Return
    $g_sCourseArrivalBannerSubject = L10n_Get($sPlaceKey)
    $g_sCourseArrivalBannerPlace = ""
    $g_iCourseArrivalBannerSubjectColor = $COURSE_ARRIVAL_BANNER_ROOM_COLOR
    $g_iCourseArrivalBannerSubjectOutline = $COURSE_ARRIVAL_BANNER_ROOM_OUTLINE
    $g_iCourseArrivalBannerDelayMs = Int($iDelayMs)
    $g_hCourseArrivalBannerTimer = TimerInit()
EndFunc

; Salle des profs : pas de cinematique (signature de $TCS_CALL).
Func CourseArrivalBanner_TriggerStaffRoom($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    CourseArrivalBanner_TriggerRoom("PlaceNameHq")
EndFunc

Func CourseArrivalBanner_TriggerHome($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    CourseArrivalBanner_TriggerRoom("PlaceNameHome", $COURSE_ARRIVAL_BANNER_HOME_DELAY_MS)
EndFunc

; Epaisseur de bordure proportionnelle a la police, calibree sur le splash
; "Enseignez !" ($TCS_SPLASH_OUTLINE_THICKNESS a $TCS_SPLASH_FONT_SIZE) : une
; police deux fois plus petite obtient une bordure deux fois plus fine.
Func CourseArrivalBanner_GetOutlineThickness($iFontSize)
    Local $iRefSize = Render_NormalizeFontSize($TCS_SPLASH_FONT_SIZE)
    Local $iSize = Render_NormalizeFontSize($iFontSize)
    Local $iThickness = Round($TCS_SPLASH_OUTLINE_THICKNESS * $iSize / $iRefSize)
    If $iThickness < 1 Then $iThickness = 1
    Return $iThickness
EndFunc

; Phase commune entree/maintien/sortie d'une ligne, a partir de son elapsed
; PROPRE (deja decale du delai de la ligne : negatif = pas encore entree).
; Remonte le decalage vertical (depuis hors-ecran) et l'alpha via ByRef ;
; renvoie False si la ligne n'est pas (ou plus) visible.
Func CourseArrivalBanner_ComputeLinePhase($iLineElapsed, $iOffscreenDistance, ByRef $fOffsetY, ByRef $fAlpha)
    $fOffsetY = 0.0
    $fAlpha = 1.0
    If $iLineElapsed < 0 Then Return False

    If $iLineElapsed < $COURSE_ARRIVAL_BANNER_ENTER_MS Then
        ; Entree ease-out (deceleration) depuis hors-champ (au-dessus de l'ecran).
        Local $fT = $iLineElapsed / $COURSE_ARRIVAL_BANNER_ENTER_MS
        Local $fEase = 1.0 - (1.0 - $fT) * (1.0 - $fT)
        $fOffsetY = (1.0 - $fEase) * -$iOffscreenDistance
    ElseIf $iLineElapsed < $COURSE_ARRIVAL_BANNER_ENTER_MS + $COURSE_ARRIVAL_BANNER_HOLD_MS Then
        ; Maintien a position fixe (valeurs par defaut).
    ElseIf $iLineElapsed < $COURSE_ARRIVAL_BANNER_ENTER_MS + $COURSE_ARRIVAL_BANNER_HOLD_MS + $COURSE_ARRIVAL_BANNER_EXIT_MS Then
        ; Fondu de sortie, position fixe.
        Local $fExitT = ($iLineElapsed - $COURSE_ARRIVAL_BANNER_ENTER_MS - $COURSE_ARRIVAL_BANNER_HOLD_MS) / $COURSE_ARRIVAL_BANNER_EXIT_MS
        $fAlpha = 1.0 - $fExitT
    Else
        Return False
    EndIf
    Return True
EndFunc

; Dessine les deux lignes (espace game view, ecran-fixe comme TurnAnnounce).
Func CourseArrivalBanner_Draw($hGraphics)
    If $hGraphics = 0 Then Return
    If $g_hCourseArrivalBannerTimer = 0 Then Return

    Local $iElapsed = TimerDiff($g_hCourseArrivalBannerTimer) - $g_iCourseArrivalBannerDelayMs
    If $iElapsed < 0 Then Return
    Local $bHasPlace = ($g_sCourseArrivalBannerPlace <> "")
    Local $iLineTotalMs = $COURSE_ARRIVAL_BANNER_ENTER_MS + $COURSE_ARRIVAL_BANNER_HOLD_MS + $COURSE_ARRIVAL_BANNER_EXIT_MS
    If $iElapsed >= ($bHasPlace ? $COURSE_ARRIVAL_BANNER_PLACE_DELAY_MS : 0) + $iLineTotalMs Then
        $g_hCourseArrivalBannerTimer = 0
        Return
    EndIf

    Local $aSubjectMeasure = Render_MeasureSmallText($hGraphics, $g_sCourseArrivalBannerSubject, $COURSE_ARRIVAL_BANNER_SUBJECT_FONT)
    Local $iSubjectWidth = $COURSE_ARRIVAL_BANNER_SUBJECT_FONT
    Local $iSubjectHeight = Render_NormalizeFontSize($COURSE_ARRIVAL_BANNER_SUBJECT_FONT)
    If IsArray($aSubjectMeasure) Then
        $iSubjectWidth = $aSubjectMeasure[0]
        $iSubjectHeight = $aSubjectMeasure[1]
    EndIf

    Local $iPlaceWidth = 0
    Local $iPlaceHeight = 0
    If $bHasPlace Then
        Local $aPlaceMeasure = Render_MeasureSmallText($hGraphics, $g_sCourseArrivalBannerPlace, $COURSE_ARRIVAL_BANNER_PLACE_FONT)
        $iPlaceWidth = Render_NormalizeFontSize($COURSE_ARRIVAL_BANNER_PLACE_FONT)
        $iPlaceHeight = $iPlaceWidth
        If IsArray($aPlaceMeasure) Then
            $iPlaceWidth = $aPlaceMeasure[0]
            $iPlaceHeight = $aPlaceMeasure[1]
        EndIf
    EndIf

    Local $iSubjectTargetY = $COURSE_ARRIVAL_BANNER_TOP_Y
    Local $iPlaceTargetY = $iSubjectTargetY + $iSubjectHeight + $COURSE_ARRIVAL_BANNER_LINE_GAP
    ; Point de depart hors-ecran commun aux deux lignes (juste au-dessus de la
    ; salle, la plus basse des deux) : elles descendent depuis le meme bord haut.
    ; Une ligne seule part de son propre bas.
    Local $iOffscreenDistance = $bHasPlace ? ($iPlaceTargetY + $iPlaceHeight) : ($iSubjectTargetY + $iSubjectHeight)

    Local $fSubjectOffsetY = 0.0, $fSubjectAlpha = 1.0
    If CourseArrivalBanner_ComputeLinePhase($iElapsed, $iOffscreenDistance, $fSubjectOffsetY, $fSubjectAlpha) Then
        Local $iSubjectX = Int(($GAME_VIEW_WIDTH - $iSubjectWidth) / 2)
        Local $iSubjectY = Int($iSubjectTargetY + $fSubjectOffsetY)
        Render_DrawSmallOutlinedTextOnGraphics($hGraphics, $g_sCourseArrivalBannerSubject, $iSubjectX, $iSubjectY, $COURSE_ARRIVAL_BANNER_SUBJECT_FONT, $g_iCourseArrivalBannerSubjectColor, $g_iCourseArrivalBannerSubjectOutline, $fSubjectAlpha, CourseArrivalBanner_GetOutlineThickness($COURSE_ARRIVAL_BANNER_SUBJECT_FONT))
    EndIf

    If Not $bHasPlace Then Return
    Local $fPlaceOffsetY = 0.0, $fPlaceAlpha = 1.0
    If CourseArrivalBanner_ComputeLinePhase($iElapsed - $COURSE_ARRIVAL_BANNER_PLACE_DELAY_MS, $iOffscreenDistance, $fPlaceOffsetY, $fPlaceAlpha) Then
        Local $iPlaceX = Int(($GAME_VIEW_WIDTH - $iPlaceWidth) / 2)
        Local $iPlaceY = Int($iPlaceTargetY + $fPlaceOffsetY)
        Render_DrawSmallOutlinedTextOnGraphics($hGraphics, $g_sCourseArrivalBannerPlace, $iPlaceX, $iPlaceY, $COURSE_ARRIVAL_BANNER_PLACE_FONT, $COURSE_ARRIVAL_BANNER_PLACE_COLOR, $COURSE_ARRIVAL_BANNER_PLACE_OUTLINE, $fPlaceAlpha, CourseArrivalBanner_GetOutlineThickness($COURSE_ARRIVAL_BANNER_PLACE_FONT))
    EndIf
EndFunc
