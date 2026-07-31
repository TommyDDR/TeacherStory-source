#include-once

; ============================================================================
; Eventail de traits blancs au-dessus de la tete d'un eleve
; ----------------------------------------------------------------------------
; Effet partage : exclusion d'un eleve (US #727) et reception d'un objet lance
; (US #745). Chaque trait porte l'eleve qu'il entoure, plusieurs eventails
; peuvent donc vivre en meme temps.
;
; 6 traits a 36deg, symetriques autour de la verticale haute : offsets depuis le
; haut = -90, -54, -18, +18, +54, +90 degres (offset(k) = -90 + k*36). Ils
; s'ecartent de la tete pendant _MOVE_MS puis disparaissent en fondu.
; ============================================================================

Global Const $HEAD_TRAITS_PI = 3.14159265358979
Global Const $HEAD_TRAITS_COUNT = 6
Global Const $HEAD_TRAITS_STEP_DEG = 36
Global Const $HEAD_TRAITS_LEN = 3            ; longueur monde du trait
Global Const $HEAD_TRAITS_WIDTH = 1          ; largeur monde du trait
Global Const $HEAD_TRAITS_START_DIST = 8     ; distance de depart au centre (monde)
Global Const $HEAD_TRAITS_TRAVEL = 3         ; deplacement vers l'exterieur (monde)
Global Const $HEAD_TRAITS_MOVE_MS = 400
Global Const $HEAD_TRAITS_FADE_MS = 100
Global Const $HEAD_TRAITS_LIFE_MS = $HEAD_TRAITS_MOVE_MS + $HEAD_TRAITS_FADE_MS
Global Const $HEAD_TRAITS_RGB = 0x00FFFFFF   ; 0xFFFFFF (canal alpha ajoute au rendu)

Global Enum _
        $HEAD_TRAIT_STUDENT = 0, _
        $HEAD_TRAIT_OFFSET_RAD, _
        $HEAD_TRAIT_ELAPSED_MS, _
        $HEAD_TRAIT_MAX

Global $g_aHeadTraits[0][$HEAD_TRAIT_MAX]

; Fait jaillir l'eventail autour de la tete d'un eleve.
Func HeadTraits_Spawn($iStudent)
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return

    Local $iBase = UBound($g_aHeadTraits)
    ReDim $g_aHeadTraits[$iBase + $HEAD_TRAITS_COUNT][$HEAD_TRAIT_MAX]
    For $k = 0 To $HEAD_TRAITS_COUNT - 1
        Local $fOffsetDeg = -90 + ($k * $HEAD_TRAITS_STEP_DEG)
        $g_aHeadTraits[$iBase + $k][$HEAD_TRAIT_STUDENT] = $iStudent
        $g_aHeadTraits[$iBase + $k][$HEAD_TRAIT_OFFSET_RAD] = $fOffsetDeg * $HEAD_TRAITS_PI / 180
        $g_aHeadTraits[$iBase + $k][$HEAD_TRAIT_ELAPSED_MS] = 0
    Next
EndFunc

Func HeadTraits_Reset()
    ReDim $g_aHeadTraits[0][$HEAD_TRAIT_MAX]
EndFunc

; Vrai tant qu'il reste un trait vivant autour de cet eleve : permet d'enchainer
; sur la fin de l'effet (retour des expressions, cf. ClassroomObject).
Func HeadTraits_IsActiveFor($iStudent)
    For $i = 0 To UBound($g_aHeadTraits) - 1
        If Int($g_aHeadTraits[$i][$HEAD_TRAIT_STUDENT]) = Int($iStudent) Then Return True
    Next
    Return False
EndFunc

Func HeadTraits_Update($fDeltaMs)
    Local $iCount = UBound($g_aHeadTraits)
    If $iCount = 0 Or $fDeltaMs <= 0 Then Return

    Local $iWrite = 0
    For $i = 0 To $iCount - 1
        Local $fElapsed = $g_aHeadTraits[$i][$HEAD_TRAIT_ELAPSED_MS] + $fDeltaMs
        If $fElapsed >= $HEAD_TRAITS_LIFE_MS Then ContinueLoop
        $g_aHeadTraits[$i][$HEAD_TRAIT_ELAPSED_MS] = $fElapsed
        If $iWrite <> $i Then
            $g_aHeadTraits[$iWrite][$HEAD_TRAIT_STUDENT] = $g_aHeadTraits[$i][$HEAD_TRAIT_STUDENT]
            $g_aHeadTraits[$iWrite][$HEAD_TRAIT_OFFSET_RAD] = $g_aHeadTraits[$i][$HEAD_TRAIT_OFFSET_RAD]
            $g_aHeadTraits[$iWrite][$HEAD_TRAIT_ELAPSED_MS] = $g_aHeadTraits[$i][$HEAD_TRAIT_ELAPSED_MS]
        EndIf
        $iWrite += 1
    Next
    ReDim $g_aHeadTraits[$iWrite][$HEAD_TRAIT_MAX]
EndFunc

Func HeadTraits_Draw()
    Local $iCount = UBound($g_aHeadTraits)
    If $iCount = 0 Then Return

    Local $hGfx = $g_tEngine[$ENGINE_LOGICAL_GFX]
    Local $iWidth = Render_ScaledSize($HEAD_TRAITS_WIDTH)
    If $iWidth < 1 Then $iWidth = 1
    Local $fHalfLen = ($HEAD_TRAITS_LEN * $WORLD_RENDER_SCALE) / 2

    For $i = 0 To $iCount - 1
        Local $iCenterX = 0
        Local $iCenterY = 0
        If Not Student_GetHeadScreenPoint(Int($g_aHeadTraits[$i][$HEAD_TRAIT_STUDENT]), $iCenterX, $iCenterY) Then ContinueLoop

        Local $fElapsed = $g_aHeadTraits[$i][$HEAD_TRAIT_ELAPSED_MS]
        Local $fProgress = $fElapsed / $HEAD_TRAITS_MOVE_MS
        If $fProgress > 1 Then $fProgress = 1
        Local $fAlpha = 1
        If $fElapsed > $HEAD_TRAITS_MOVE_MS Then
            $fAlpha = 1 - (($fElapsed - $HEAD_TRAITS_MOVE_MS) / $HEAD_TRAITS_FADE_MS)
        EndIf
        If $fAlpha <= 0 Then ContinueLoop

        ; Direction radiale : verticale haute (0,-1) tournee de l'offset memorise.
        Local $fOffset = $g_aHeadTraits[$i][$HEAD_TRAIT_OFFSET_RAD]
        Local $fDirX = Sin($fOffset)
        Local $fDirY = -Cos($fOffset)

        Local $fDistWorld = $HEAD_TRAITS_START_DIST + ($HEAD_TRAITS_TRAVEL * $fProgress)
        Local $fDistScreen = $fDistWorld * $WORLD_RENDER_SCALE
        Local $fPosX = $iCenterX + ($fDirX * $fDistScreen)
        Local $fPosY = $iCenterY + ($fDirY * $fDistScreen)

        Local $iX1 = Int($fPosX - ($fDirX * $fHalfLen))
        Local $iY1 = Int($fPosY - ($fDirY * $fHalfLen))
        Local $iX2 = Int($fPosX + ($fDirX * $fHalfLen))
        Local $iY2 = Int($fPosY + ($fDirY * $fHalfLen))

        Local $iA = Int(255 * $fAlpha)
        Local $hPen = _GDIPlus_PenCreate(BitOR(BitShift($iA, -24), $HEAD_TRAITS_RGB), $iWidth)
        _GDIPlus_GraphicsDrawLine($hGfx, $iX1, $iY1, $iX2, $iY2, $hPen)
        _GDIPlus_PenDispose($hPen)
    Next
EndFunc
