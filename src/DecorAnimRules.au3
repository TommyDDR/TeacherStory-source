#include-once

; Animations de decor tirees du .fla de l'original (issue #1177) : ce qui se
; calcule sans le jeu. Lecture des etapes generees (DecorAnimsData.au3), colonne
; affichee a un instant donne, lumiere des fenetres. Le lecteur des feuilles vit
; dans DecorAnims.au3 (tests : tests\test_decor_anims.au3).

; Lumiere d'une fenetre (lib.Sun, Manager.hx l. 2109) : mc.alpha = 0.85 et
; BlendMode.OVERLAY, sur un faisceau teinte en blanc. GDI+ n'a pas de mode
; overlay : un blanc a l'alpha a en overlay eclaircit un fond b en b + a.b quand
; b < 0.5 et en b + a.(1 - b) au-dela ; un melange normal donne b + a'.(1 - b).
; L'alpha equivalent a' est donc cale sur la luminance moyenne du sol de chaque
; salle, mesuree sur bg_classroom1..3.png.
Global Const $DECOR_WINDOW_SUN_ALPHA = 0.85
Global Const $DECOR_WINDOW_FLOOR_LUM[3] = [0.277, 0.585, 0.477]

; Fenetre qu'on ferme : le clip joue de sa 2e a sa 5e image (mc.play() puis
; stop() sur la derniere, vide). Colonnes de la feuille : 0 = faisceau large
; (ouverte), 1 = faisceau etroit (en train de se fermer), 2 = vide.
Global Const $DECOR_WINDOW_SUN_COL_OPEN = 0
Global Const $DECOR_WINDOW_SUN_COL_CLOSING = 1
Global Const $DECOR_WINDOW_SUN_CLOSING_MS = 100
; Son du rideau : SBANK.windDouble().play(Lib.rnd(0.1, 0.2)).
Global Const $DECOR_WINDOW_SFX_VOLUME_MIN = 0.1
Global Const $DECOR_WINDOW_SFX_VOLUME_MAX = 0.2

; Etapes d'une animation ("colonne:ms,colonne:ms,...") en tableau [n][2].
Func DecorAnimRules_ParseSteps($sSteps)
    Local $aParts = StringSplit($sSteps, ",", 2)
    Local $aSteps[UBound($aParts)][2]
    For $i = 0 To UBound($aParts) - 1
        Local $aPair = StringSplit($aParts[$i], ":", 2)
        $aSteps[$i][0] = Int($aPair[0])
        $aSteps[$i][1] = (UBound($aPair) > 1) ? Int($aPair[1]) : 0
    Next
    Return $aSteps
EndFunc

; Duree totale des etapes, en ms.
Func DecorAnimRules_TotalMs($aSteps)
    Local $iTotal = 0
    For $i = 0 To UBound($aSteps) - 1
        $iTotal += $aSteps[$i][1]
    Next
    Return $iTotal
EndFunc

; Colonne affichee $fElapsedMs apres le depart : une animation en boucle reprend
; au debut, une animation jouee une fois reste sur sa derniere image.
Func DecorAnimRules_ColumnAt($aSteps, $bLoop, $fElapsedMs)
    Local $iCount = UBound($aSteps)
    If $iCount = 0 Then Return 0
    Local $iTotal = DecorAnimRules_TotalMs($aSteps)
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

; Colonne d'une animation en boucle a $fElapsedMs, comme DecorAnimRules_ColumnAt,
; avec en plus la fenetre [$fFromMs, $fUntilMs[ (meme horloge que $fElapsedMs)
; pendant laquelle l'etape trouvee reste affichee : l'appelant garde la colonne
; tant que son horloge y reste, sans reparcourir les etapes (issue #1189).
; Sans duree exploitable, la fenetre est vide : l'appelant redemande a chaque fois.
Func DecorAnimRules_LoopWindowAt($aSteps, $fElapsedMs, ByRef $fFromMs, ByRef $fUntilMs)
    $fFromMs = 0
    $fUntilMs = 0
    Local $iCount = UBound($aSteps)
    If $iCount = 0 Then Return 0
    Local $iTotal = DecorAnimRules_TotalMs($aSteps)
    If $iTotal <= 0 Then Return $aSteps[0][0]
    Local $fT = $fElapsedMs
    If $fT < 0 Then $fT = 0
    ; Debut du tour de boucle en cours, sur l'horloge de l'appelant.
    Local $fLoopStart = $fT - Mod($fT, $iTotal)
    $fT -= $fLoopStart
    Local $iAcc = 0
    For $i = 0 To $iCount - 1
        If $fT < $iAcc + $aSteps[$i][1] Then
            $fFromMs = $fLoopStart + $iAcc
            $fUntilMs = $fFromMs + $aSteps[$i][1]
            Return $aSteps[$i][0]
        EndIf
        $iAcc += $aSteps[$i][1]
    Next
    Return $aSteps[$iCount - 1][0]
EndFunc

; Alpha d'un melange normal qui eclaircit un fond de luminance $fLum comme un
; blanc a l'alpha $fAlpha en overlay.
Func DecorAnimRules_OverlayEquivalentAlpha($fAlpha, $fLum)
    If $fLum >= 0.5 Then Return $fAlpha
    If $fLum <= 0 Then Return 0
    Return $fAlpha * $fLum / (1 - $fLum)
EndFunc

; Alpha de la lumiere des fenetres de la salle $iRoom (0..2).
Func DecorAnimRules_WindowSunAlpha($iRoom)
    If $iRoom < 0 Or $iRoom >= UBound($DECOR_WINDOW_FLOOR_LUM) Then Return $DECOR_WINDOW_SUN_ALPHA
    Return DecorAnimRules_OverlayEquivalentAlpha($DECOR_WINDOW_SUN_ALPHA, $DECOR_WINDOW_FLOOR_LUM[$iRoom])
EndFunc

; Colonne de la lumiere d'une fenetre : ouverte, en train de se fermer depuis
; $fClosingMs (< 0 : pas de fermeture en cours), ou -1 (rien a dessiner).
Func DecorAnimRules_WindowSunColumn($bOpen, $fClosingMs)
    If $bOpen Then Return $DECOR_WINDOW_SUN_COL_OPEN
    If $fClosingMs >= 0 And $fClosingMs < $DECOR_WINDOW_SUN_CLOSING_MS Then Return $DECOR_WINDOW_SUN_COL_CLOSING
    Return -1
EndFunc
