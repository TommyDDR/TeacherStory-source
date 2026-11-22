#include-once
#include "StudentLook.au3"
#include "JamesClips.au3"

; ============================================================================
; Bestiaire du forum : regles pures (issue #1266)
; ----------------------------------------------------------------------------
; Deux onglets du forum (BestiaryScreen.au3) montrent tous les personnages du
; jeu, tout visible d'emblee :
;   - PNJ : une case par personnage, qui joue en boucle une de ses animations ;
;     un clic passe a la suivante. Les animations sont celles que le jeu leur
;     fait deja jouer, aucune n'est inventee ;
;   - Eleves : un editeur de skin qui parcourt toutes les variantes du look
;     (StudentLook.au3) et toutes les poses d'un eleve.
; Ce module ne dessine rien : catalogue, navigation et cadence des images
; (tests\test_bestiary_rules.au3).
; ============================================================================

;--- Catalogue des PNJ --------------------------------------------------------
; [cle, animations]. Nom affiche = cle i18n "Bestiary_Npc_<cle>", animation =
; "Bestiary_Anim_<id>". James n'a pas de liste : ses animations sont les clips de
; sa feuille (JamesClipsData.au3), nommes par "Bestiary_JamesAnim_<clip>".
Global Enum $BEST_NPC_KEY = 0, $BEST_NPC_ANIMS, $BEST_NPC_COLS
Global Const $BEST_NPC_JAMES = "James"
Global Const $BEST_NPCS[24][$BEST_NPC_COLS] = [ _
        [$BEST_NPC_JAMES, ""], _
        ["Einstein", "Idle|Talk|Sleep"], _
        ["Peggy", "Idle|Talk|Away"], _
        ["Eddy", "Idle|Talk"], _
        ["Medic", "Stand|Walk|MedicTemp|MedicTemp2|MedicCase|Talk"], _
        ["Livreur", "StandParcel|WalkParcel|Stand|Walk|Back|WalkBack"], _
        ["CorridorProf", "Walk|LookLeft|LookRight"], _
        ["Vieux", "Walk"], _
        ["Skater", "Ride"], _
        ["PassantDog", "Walk"], _
        ["Voleur", "Run"], _
        ["AssistDwayne", "Stand|Walk|Back|WalkBack"], _
        ["AssistEddy", "Stand|Walk|Back|WalkBack|Idle|Booger"], _
        ["AssistMuzot", "Stand|Walk|Back|WalkBack"], _
        ["AssistNuke", "Stand|Walk|Back|WalkBack"], _
        ["AssistPeggy", "Stand|Walk|Back|WalkBack"], _
        ["AssistSherlock", "Stand|Walk|Back|WalkBack|Idle"], _
        ["AssistTippex", "Stand|Walk"], _
        ["AssistTizoc", "Stand|Walk|Back|WalkBack"], _
        ["ForeignEastwood", "Idle|TurnHead"], _
        ["ForeignGeneral", "Idle|TurnHead"], _
        ["ForeignSamurai", "Idle|TurnHead"], _
        ["Bonaparte", "Still|Hop|AltHead"], _
        ["Skully", "Still|Hop|Flipped"]]

Func BestiaryRules_NpcCount()
    Return UBound($BEST_NPCS)
EndFunc

Func BestiaryRules_NpcKey($iNpc)
    If $iNpc < 0 Or $iNpc >= UBound($BEST_NPCS) Then Return ""
    Return $BEST_NPCS[$iNpc][$BEST_NPC_KEY]
EndFunc

Func BestiaryRules_NpcNameKey($iNpc)
    Return "Bestiary_Npc_" & BestiaryRules_NpcKey($iNpc)
EndFunc

Func BestiaryRules_IsJames($iNpc)
    Return (BestiaryRules_NpcKey($iNpc) == $BEST_NPC_JAMES)
EndFunc

Func BestiaryRules_NpcAnimCount($iNpc)
    If $iNpc < 0 Or $iNpc >= UBound($BEST_NPCS) Then Return 0
    If BestiaryRules_IsJames($iNpc) Then Return $JAMES_CLIP_COUNT
    Return UBound(StringSplit($BEST_NPCS[$iNpc][$BEST_NPC_ANIMS], "|", 2))
EndFunc

; Identifiant de l'animation $iAnim d'un PNJ ("" pour James : ses clips n'en ont
; pas, cf. BestiaryRules_NpcAnimKey).
Func BestiaryRules_NpcAnimId($iNpc, $iAnim)
    If BestiaryRules_IsJames($iNpc) Then Return ""
    If $iNpc < 0 Or $iNpc >= UBound($BEST_NPCS) Then Return ""
    Local $aIds = StringSplit($BEST_NPCS[$iNpc][$BEST_NPC_ANIMS], "|", 2)
    If $iAnim < 0 Or $iAnim >= UBound($aIds) Then Return ""
    Return $aIds[$iAnim]
EndFunc

; Cle i18n du nom de l'animation. James : "Bestiary_JamesAnim_<constante du clip>"
; (FRONT_STAND, BACK_CROISE, GAME_BUY_COFFEE...), sa feuille n'ayant que les
; libelles techniques du .fla.
Func BestiaryRules_NpcAnimKey($iNpc, $iAnim)
    If BestiaryRules_IsJames($iNpc) Then
        Local $sClip = JamesClip_GetConstName($iAnim)
        If $sClip = "" Then Return ""
        Return "Bestiary_JamesAnim_" & $sClip
    EndIf
    Local $sId = BestiaryRules_NpcAnimId($iNpc, $iAnim)
    If $sId = "" Then Return ""
    Return "Bestiary_Anim_" & $sId
EndFunc

;--- Animations des eleves -----------------------------------------------------
; Les poses de jeu d'abord (assis, debout, marche, poses de bras, KO, endormi),
; puis les StudentAnim de l'original, dans l'ordre de $SKS_SA_TABLE
; (SkillScore.au3) : le test verifie que les deux listes concordent.
Global Enum $BEST_SANIM_SEATED = 0, $BEST_SANIM_STAND, $BEST_SANIM_WALK, $BEST_SANIM_CROSSED, $BEST_SANIM_HOLD_HEAD, _
        $BEST_SANIM_RAISE_HAND, $BEST_SANIM_KO, $BEST_SANIM_ASLEEP, $BEST_SANIM_FIXED_COUNT
Global Const $BEST_SANIM_FIXED_IDS[$BEST_SANIM_FIXED_COUNT] = ["Seated", "Stand", "Walk", "Crossed", "HoldHead", _
        "RaiseHand", "Ko", "Asleep"]
Global Const $BEST_SPOSE_IDS[23] = ["TALK", "WRITE", "SMILE", "SAD", "HAPPY", "VERY_HAPPY", "SURPRISE", "SURPRISE2", _
        "SURPRISE_SAD", "EYES_CLOSED", "CRY", "TALK_HAND_UP", "LAUGH", "EVIL_LAUGH", "YAWN", "GRIN", "EVIL", "EVIL_GRIN", _
        "TONGUE", "EVIL_EYES", "SNEEZE", "BORED", "TIRED"]

Func BestiaryRules_StudentAnimCount()
    Return $BEST_SANIM_FIXED_COUNT + UBound($BEST_SPOSE_IDS)
EndFunc

; Pose StudentAnim d'une animation d'eleve (rang dans $SKS_SA_TABLE), -1 pour une
; pose de jeu.
Func BestiaryRules_StudentAnimPose($iAnim)
    If $iAnim < $BEST_SANIM_FIXED_COUNT Then Return -1
    If $iAnim >= BestiaryRules_StudentAnimCount() Then Return -1
    Return $iAnim - $BEST_SANIM_FIXED_COUNT
EndFunc

Func BestiaryRules_StudentAnimKey($iAnim)
    If $iAnim < 0 Or $iAnim >= BestiaryRules_StudentAnimCount() Then Return ""
    If $iAnim < $BEST_SANIM_FIXED_COUNT Then Return "Bestiary_SAnim_" & $BEST_SANIM_FIXED_IDS[$iAnim]
    Return "Bestiary_SPose_" & $BEST_SPOSE_IDS[$iAnim - $BEST_SANIM_FIXED_COUNT]
EndFunc

;--- Selecteurs de l'editeur de skin --------------------------------------------
; Un selecteur par variante du look, puis celui de l'animation (tenu par l'ecran,
; hors du look).
Global Enum $BEST_SEL_SEX = 0, $BEST_SEL_SKIN, $BEST_SEL_HEAD, $BEST_SEL_HAIR, $BEST_SEL_HAIR_COLOR, $BEST_SEL_TOP, _
        $BEST_SEL_TOP_COLOR, $BEST_SEL_BOTTOM, $BEST_SEL_BOTTOM_COLOR, $BEST_SEL_EYES, $BEST_SEL_MOUTH, $BEST_SEL_ANIM, _
        $BEST_SEL_COUNT
Global Const $BEST_SEL_IDS[$BEST_SEL_COUNT] = ["Sex", "Skin", "Head", "Hair", "HairColor", "Top", "TopColor", "Bottom", _
        "BottomColor", "Eyes", "Mouth", "Anim"]

Func BestiaryRules_SelectorKey($iSel)
    If $iSel < 0 Or $iSel >= $BEST_SEL_COUNT Then Return ""
    Return "Bestiary_Sel_" & $BEST_SEL_IDS[$iSel]
EndFunc

; Nombre de valeurs d'un selecteur de look pour $aLook (la coiffure et le haut
; dependent du sexe).
Func BestiaryRules_SelectorCount($aLook, $iSel)
    Switch $iSel
        Case $BEST_SEL_SEX
            Return 2
        Case $BEST_SEL_SKIN
            Return UBound($LOOK_SKIN_COLORS)
        Case $BEST_SEL_HEAD
            Return $SLOOK_HEAD_COUNT
        Case $BEST_SEL_HAIR
            Return StudentLook_HairMax($aLook[$SLOOK_SEX]) + 1
        Case $BEST_SEL_HAIR_COLOR
            Return UBound(StudentLook_HairPalette())
        Case $BEST_SEL_TOP
            Return $SLOOK_TOP_COUNT
        Case $BEST_SEL_TOP_COLOR
            Return UBound(StudentLook_ShirtPalette($aLook[$SLOOK_SEX]))
        Case $BEST_SEL_BOTTOM
            Return $SLOOK_BOTTOM_COUNT
        Case $BEST_SEL_BOTTOM_COLOR
            Return UBound($LOOK_TROUSERS_COLORS)
        Case $BEST_SEL_EYES
            Return $SLOOK_EYES_COUNT
        Case $BEST_SEL_MOUTH
            Return $SLOOK_MOUTH_COUNT
        Case $BEST_SEL_ANIM
            Return BestiaryRules_StudentAnimCount()
    EndSwitch
    Return 0
EndFunc

; Valeur courante (0-based) d'un selecteur de look.
Func BestiaryRules_SelectorIndex($aLook, $iSel)
    Switch $iSel
        Case $BEST_SEL_SEX
            Return $aLook[$SLOOK_SEX]
        Case $BEST_SEL_SKIN
            Return StudentLook_IndexOf($LOOK_SKIN_COLORS, $aLook[$SLOOK_SKIN_TINT])
        Case $BEST_SEL_HEAD
            Return $aLook[$SLOOK_HEAD]
        Case $BEST_SEL_HAIR
            Return $aLook[$SLOOK_HAIR]
        Case $BEST_SEL_HAIR_COLOR
            Return StudentLook_IndexOf(StudentLook_HairPalette(), $aLook[$SLOOK_HAIR_TINT])
        Case $BEST_SEL_TOP
            Return $aLook[$SLOOK_TOP]
        Case $BEST_SEL_TOP_COLOR
            Return StudentLook_IndexOf(StudentLook_ShirtPalette($aLook[$SLOOK_SEX]), $aLook[$SLOOK_TOP_TINT])
        Case $BEST_SEL_BOTTOM
            Return $aLook[$SLOOK_BOTTOM]
        Case $BEST_SEL_BOTTOM_COLOR
            Return StudentLook_IndexOf($LOOK_TROUSERS_COLORS, $aLook[$SLOOK_BOTTOM_TINT])
        Case $BEST_SEL_EYES
            Return $aLook[$SLOOK_EYES]
        Case $BEST_SEL_MOUTH
            Return $aLook[$SLOOK_MOUTH]
    EndSwitch
    Return 0
EndFunc

; Avance un selecteur de look de $iDelta (en boucle). Changer de sexe garde le
; rang de la couleur du haut dans la nouvelle palette et ramene la coiffure dans
; celles du sexe.
Func BestiaryRules_StepLook(ByRef $aLook, $iSel, $iDelta)
    Local $iCount = BestiaryRules_SelectorCount($aLook, $iSel)
    If $iCount <= 0 Then Return
    Local $iNew = BestiaryRules_Wrap(BestiaryRules_SelectorIndex($aLook, $iSel), $iCount, $iDelta)
    Switch $iSel
        Case $BEST_SEL_SEX
            Local $iTopRank = BestiaryRules_SelectorIndex($aLook, $BEST_SEL_TOP_COLOR)
            $aLook[$SLOOK_SEX] = $iNew
            Local $aShirts = StudentLook_ShirtPalette($iNew)
            $aLook[$SLOOK_TOP_TINT] = $aShirts[Mod($iTopRank, UBound($aShirts))]
            If $aLook[$SLOOK_HAIR] > StudentLook_HairMax($iNew) Then $aLook[$SLOOK_HAIR] = 0
        Case $BEST_SEL_SKIN
            $aLook[$SLOOK_SKIN_TINT] = $LOOK_SKIN_COLORS[$iNew]
        Case $BEST_SEL_HEAD
            $aLook[$SLOOK_HEAD] = $iNew
        Case $BEST_SEL_HAIR
            $aLook[$SLOOK_HAIR] = $iNew
        Case $BEST_SEL_HAIR_COLOR
            Local $aHair = StudentLook_HairPalette()
            $aLook[$SLOOK_HAIR_TINT] = $aHair[$iNew]
        Case $BEST_SEL_TOP
            $aLook[$SLOOK_TOP] = $iNew
        Case $BEST_SEL_TOP_COLOR
            Local $aTops = StudentLook_ShirtPalette($aLook[$SLOOK_SEX])
            $aLook[$SLOOK_TOP_TINT] = $aTops[$iNew]
        Case $BEST_SEL_BOTTOM
            $aLook[$SLOOK_BOTTOM] = $iNew
        Case $BEST_SEL_BOTTOM_COLOR
            $aLook[$SLOOK_BOTTOM_TINT] = $LOOK_TROUSERS_COLORS[$iNew]
        Case $BEST_SEL_EYES
            $aLook[$SLOOK_EYES] = $iNew
        Case $BEST_SEL_MOUTH
            $aLook[$SLOOK_MOUTH] = $iNew
    EndSwitch
EndFunc

; Cle de cache des calques repeints d'un look : ce qui les change (sexe, cases et
; teintes du bas, du haut, des cheveux, et la peau qui filtre les cheveux).
Func BestiaryRules_TintKey($aLook)
    Return $aLook[$SLOOK_SEX] & "|" & $aLook[$SLOOK_BOTTOM] & "|" & $aLook[$SLOOK_BOTTOM_TINT] & "|" & _
            $aLook[$SLOOK_TOP] & "|" & $aLook[$SLOOK_TOP_TINT] & "|" & $aLook[$SLOOK_HAIR] & "|" & _
            $aLook[$SLOOK_HAIR_TINT] & "|" & $aLook[$SLOOK_SKIN_TINT]
EndFunc

;--- Navigation et cadence -------------------------------------------------------

; ($iValue + $iDelta) ramene dans 0..$iCount-1.
Func BestiaryRules_Wrap($iValue, $iCount, $iDelta)
    If $iCount <= 0 Then Return 0
    Return Mod(Mod(Int($iValue) + Int($iDelta), $iCount) + $iCount, $iCount)
EndFunc

; Image d'un cycle de $iCount images de $iFrameMs, $fMs apres son debut.
Func BestiaryRules_CycleFrame($fMs, $iFrameMs, $iCount)
    If $iCount <= 1 Or $iFrameMs <= 0 Then Return 0
    Return Mod(Int($fMs / $iFrameMs), $iCount)
EndFunc

; Clin d'oeil de $iBlinkMs a la fin de chaque periode de $iPeriodMs.
Func BestiaryRules_IsBlinking($fMs, $iPeriodMs, $iBlinkMs)
    If $iPeriodMs <= 0 Then Return False
    Return (Mod(Int($fMs), $iPeriodMs) >= $iPeriodMs - $iBlinkMs)
EndFunc

; Une animation jouee une fois ($iDurationMs) rejouee en boucle apres une pause
; de $iPauseMs : temps ecoule dans le passage courant.
Func BestiaryRules_ReplayMs($fMs, $iDurationMs, $iPauseMs)
    Local $iPeriod = $iDurationMs + $iPauseMs
    If $iPeriod <= 0 Then Return 0
    Return Mod(Int($fMs), $iPeriod)
EndFunc

;--- Buste d'un assistant (classement, forum, issue #1361) ---------------------

; Carre de la feuille de l'assistant garde pour son buste, en pixels de la
; feuille : agrandi x 2, il remplit la case de 40 px du portrait.
Global Const $BEST_BUST_SRC_SIZE = 20
; Marge gardee au-dessus du premier pixel visible de la tete.
Global Const $BEST_BUST_TOP_MARGIN = 1

; Premiere ligne visible (alpha non nul) d'une image de $iW x $iH dont les
; alphas sont lus ligne par ligne dans $aAlpha[$iH][$iW]. -1 si tout est vide.
Func BestiaryRules_FirstOpaqueRow(ByRef $aAlpha, $iW, $iH)
    For $y = 0 To $iH - 1
        For $x = 0 To $iW - 1
            If $aAlpha[$y][$x] > 0 Then Return $y
        Next
    Next
    Return -1
EndFunc

; Carre du buste dans une image de $iFrameW x $iFrameH dont la tete commence a
; la ligne $iTopRow : centre en largeur, $BEST_BUST_TOP_MARGIN pixel au-dessus de
; la tete, sans sortir de l'image. Ecrit son coin ($iX, $iY) et son cote ($iSize).
Func BestiaryRules_BustRect($iTopRow, $iFrameW, $iFrameH, ByRef $iX, ByRef $iY, ByRef $iSize)
    $iSize = $BEST_BUST_SRC_SIZE
    If $iSize > $iFrameW Then $iSize = $iFrameW
    If $iSize > $iFrameH Then $iSize = $iFrameH
    $iX = Int(($iFrameW - $iSize) / 2)
    $iY = $iTopRow - $BEST_BUST_TOP_MARGIN
    If $iTopRow < 0 Or $iY < 0 Then $iY = 0
    If $iY + $iSize > $iFrameH Then $iY = $iFrameH - $iSize
EndFunc

; Nombre de cases de $iCellW par ligne de $iW, ecart $iGap (au moins une).
Func BestiaryRules_GridColumns($iW, $iCellW, $iGap)
    Local $iCols = Int(($iW + $iGap) / ($iCellW + $iGap))
    If $iCols < 1 Then $iCols = 1
    Return $iCols
EndFunc
