#include-once
#include "SkillScoreUnits.au3"

; Visite de l'infirmiere en arret maladie (issue #1151) : ce qui se calcule sans
; le jeu. Lecture des poses generees (MedicClipsData.au3), bouche qui parle,
; durees des bulles, decalages de l'Iso.pull de l'original. L'acteur et sa scene
; vivent dans HomeMedic.au3, qui joue des sons et dessine : il n'est pas incluable
; depuis tests\ (cf. tests\test_home_medic.au3).

;--- Reglages de l'original ---------------------------------------------------

; Manager.hx l. 1277 : James alite, de face, decale dans son lit.
Global Const $MEDIC_JAMES_PULL_X = 0.62
Global Const $MEDIC_JAMES_PULL_Y = -0.1
; Teacher.headY de l'original (6) puis t.headY = -4 au lit : la bulle de James
; monte de 10 px.
Global Const $MEDIC_JAMES_SAY_LIFT_PX = 10
; L'infirmiere, sur la meme case que James (m.setPos(1, 4) = Const.EXIT de la
; maison), decalee de pull(0.2, -0.4).
Global Const $MEDIC_START_PULL_X = 0.2
Global Const $MEDIC_START_PULL_Y = -0.4

; Medic.update : la bouche change d'image toutes les Std.random(2) + 3 images
; tant que « talking » court ; Iso.ambiant arme « talking » pour
; str.length * 0.8 images. Cadence de l'original : 30 i/s.
Global Const $MEDIC_MOUTH_MIN_FRAMES = 3
Global Const $MEDIC_TALK_FRAMES_PER_CHAR = 0.8
; Iso.ambiant : la bulle s'efface 900 + str.length * 40 ms apres son apparition.
Global Const $MEDIC_BUBBLE_BASE_MS = 900
Global Const $MEDIC_BUBBLE_MS_PER_CHAR = 40

;--- Sons de la scene ----------------------------------------------------------

; SndSickLoop (sfx_uncompressed/sick.wav), joue sur le canal musique. handUp01 et
; doorClose sont ceux des scenes hors skills ($SCS_SFX_*, SceneScoreRules.au3).
Global Const $MEDIC_SICK_LOOP = "assets/sounds/sfx/16_RX_06_01_03.wav"
Global Const $MEDIC_SFX_STUDENT_ATTACK = "assets/sounds/sfx/25__SFX_studentAttack.wav"
Global Const $MEDIC_SFX_DROP_02 = "assets/sounds/sfx/72__SFX_drop02.wav"
Global Const $MEDIC_SFX_FOOTSTEP_01 = "assets/sounds/sfx/88__SFX_footstep01.wav"
Global Const $MEDIC_SFX_FOOTSTEP_02 = "assets/sounds/sfx/31__SFX_footstep02.wav"
Global Const $MEDIC_VOL_STUDENT_ATTACK = 0.3
Global Const $MEDIC_VOL_HAND_UP = 0.5
Global Const $MEDIC_VOL_DROP = 0.3
Global Const $MEDIC_VOL_DOOR_CLOSE = 0.5

;--- Poses ---------------------------------------------------------------------

; Etapes d'une pose ("colonne:ms,colonne:ms,...") en tableau [n][2].
Func HomeMedicRules_ParseSteps($sSteps)
    Local $aParts = StringSplit($sSteps, ",", 2)
    Local $aSteps[UBound($aParts)][2]
    For $i = 0 To UBound($aParts) - 1
        Local $aPair = StringSplit($aParts[$i], ":", 2)
        $aSteps[$i][0] = Int($aPair[0])
        $aSteps[$i][1] = (UBound($aPair) > 1) ? Int($aPair[1]) : 0
    Next
    Return $aSteps
EndFunc

; Colonne affichee $fElapsedMs apres le setAnim : une pose en boucle reprend au
; debut, une pose jouee une fois reste sur sa derniere image (le stop() du clip).
Func HomeMedicRules_ColumnAt($aSteps, $bLoop, $fElapsedMs)
    Local $iCount = UBound($aSteps)
    If $iCount = 0 Then Return 0
    Local $iTotal = 0
    For $i = 0 To $iCount - 1
        $iTotal += $aSteps[$i][1]
    Next
    If $iTotal <= 0 Then Return $aSteps[0][0]
    Local $fT = $fElapsedMs
    If $fT < 0 Then $fT = 0
    If $bLoop Then
        $fT = Mod($fT, $iTotal)
    ElseIf $fT >= $iTotal Then
        Return $aSteps[$iCount - 1][0]
    EndIf
    Local $iAcc = 0
    For $i = 0 To $iCount - 1
        $iAcc += $aSteps[$i][1]
        If $fT < $iAcc Then Return $aSteps[$i][0]
    Next
    Return $aSteps[$iCount - 1][0]
EndFunc

; Case de la feuille : colonne x nombre d'images de bouche + image de bouche
; pour une pose qui porte la bouche, la colonne sinon.
Func HomeMedicRules_CellIndex($iColumn, $bHasMouth, $iMouthFrame, $iMouthFrames)
    If Not $bHasMouth Then Return $iColumn
    Return $iColumn * $iMouthFrames + $iMouthFrame
EndFunc

;--- Parole ----------------------------------------------------------------------

; Iso.ambiant : duree de « talking », en ms.
Func HomeMedicRules_TalkMs($sText)
    Return StringLen($sText) * $MEDIC_TALK_FRAMES_PER_CHAR * 1000 / $SKS_UNITS_ORIG_FPS
EndFunc

; Iso.ambiant : tenue de la bulle, en ms.
Func HomeMedicRules_BubbleMs($sText)
    Return $MEDIC_BUBBLE_BASE_MS + StringLen($sText) * $MEDIC_BUBBLE_MS_PER_CHAR
EndFunc

; Medic.update : delai avant la prochaine image de bouche, en ms. $fRoll dans
; [0, 1[ (Std.random(2) + 3 images).
Func HomeMedicRules_MouthDelayMs($fRoll)
    Local $iFrames = $MEDIC_MOUTH_MIN_FRAMES + Int($fRoll * 2)
    If $iFrames > $MEDIC_MOUTH_MIN_FRAMES + 1 Then $iFrames = $MEDIC_MOUTH_MIN_FRAMES + 1
    Return $iFrames * 1000 / $SKS_UNITS_ORIG_FPS
EndFunc

; Medic.update : une image de bouche au hasard parmi $iFrames, differente de
; $iLast (do ... while f == last). $fRoll dans [0, 1[ choisit parmi les autres.
Func HomeMedicRules_NextMouthFrame($iLast, $iFrames, $fRoll)
    If $iFrames <= 1 Then Return 0
    Local $iPick = Int($fRoll * ($iFrames - 1))
    If $iPick > $iFrames - 2 Then $iPick = $iFrames - 2
    If $iPick < 0 Then $iPick = 0
    ; Les images autres que $iLast, dans l'ordre : on saute $iLast.
    If $iLast >= 0 And $iPick >= $iLast Then $iPick += 1
    Return $iPick
EndFunc

;--- Decalages (Iso.pull) --------------------------------------------------------

; Valeur d'un pull anime $fElapsedMs apres son depart (tween TBurnIn de l'original,
; qui repart de la valeur courante).
Func HomeMedicRules_PullAt($fFrom, $fTo, $iDurationMs, $fElapsedMs)
    If $iDurationMs <= 0 Or $fElapsedMs >= $iDurationMs Then Return $fTo
    Return $fFrom + ($fTo - $fFrom) * SkillScoreUnits_BurnIn($fElapsedMs / $iDurationMs)
EndFunc

; Ecart MONDE entre le point de l'Iso de l'infirmiere (pull $fPullX, $fPullY) et
; celui de James dans son lit : meme case, chacun decale de son pull.
Func HomeMedicRules_OffsetFromJamesX($fPullX, $fPullY)
    Return SkillScoreUnits_CaseToWorldX($fPullX - $MEDIC_JAMES_PULL_X, $fPullY - $MEDIC_JAMES_PULL_Y)
EndFunc

Func HomeMedicRules_OffsetFromJamesY($fPullX, $fPullY)
    Return SkillScoreUnits_CaseToWorldY($fPullX - $MEDIC_JAMES_PULL_X, $fPullY - $MEDIC_JAMES_PULL_Y)
EndFunc
