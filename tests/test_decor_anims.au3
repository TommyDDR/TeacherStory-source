#include-once
#include "..\src\DecorAnimsData.au3"
#include "..\src\DecorAnimRules.au3"
#include "_assert.au3"

; Animations de decor tirees du .fla de l'original (issue #1177) : aquarium,
; horloge de la salle des profs, lumiere des fenetres.
;
;   1. LES DONNEES GENEREES (DecorAnimsData.au3) : chaque etape tombe dans une
;      colonne de son animation, et chaque feuille a la taille annoncee.
;   2. LES CHOIX PURS (DecorAnimRules.au3) : colonne a un instant donne, lumiere
;      des fenetres (overlay emule, fermeture).

Func _Test_DecorSheetSize($sPath, ByRef $iW, ByRef $iH)
    Local $hFile = FileOpen(@ScriptDir & "\..\" & $sPath, 16)
    If $hFile = -1 Then Return False
    Local $bHead = FileRead($hFile, 24)
    FileClose($hFile)
    $iW = Dec(Hex(BinaryMid($bHead, 17, 4)))
    $iH = Dec(Hex(BinaryMid($bHead, 21, 4)))
    Return True
EndFunc

Func Test_DecorAnims()
    _Test_Section("Animations de decor (#1177)")

    ; --- 1. Donnees generees ---------------------------------------------------
    _eq(UBound($g_aDecorAnimDefs), $DECOR_ANIM_COUNT, "une ligne par animation")
    For $i = 0 To $DECOR_ANIM_COUNT - 1
        Local $aSteps = DecorAnimRules_ParseSteps($g_aDecorAnimDefs[$i][$DECOR_ANIM_STEPS])
        Local $iCols = $g_aDecorAnimDefs[$i][$DECOR_ANIM_COLUMNS]
        Local $bInRange = True
        For $s = 0 To UBound($aSteps) - 1
            If $aSteps[$s][0] < 0 Or $aSteps[$s][0] >= $iCols Or $aSteps[$s][1] <= 0 Then $bInRange = False
        Next
        _ok($bInRange, "animation " & $i & " : etapes dans ses colonnes")
        Local $iW = 0, $iH = 0
        _ok(_Test_DecorSheetSize($g_aDecorAnimDefs[$i][$DECOR_ANIM_SHEET], $iW, $iH), "animation " & $i & " : feuille presente")
        _eq($iW & "x" & $iH, ($iCols * $g_aDecorAnimDefs[$i][$DECOR_ANIM_CELL_W]) & "x" & $g_aDecorAnimDefs[$i][$DECOR_ANIM_CELL_H], _
                "animation " & $i & " : taille de la feuille")
    Next
    Local $aAquarium = DecorAnimRules_ParseSteps($g_aDecorAnimDefs[$DECOR_ANIM_AQUARIUM][$DECOR_ANIM_STEPS])
    _eq(DecorAnimRules_TotalMs($aAquarium), 3233, "aquarium : 97 images a 30/s")
    Local $aClock = DecorAnimRules_ParseSteps($g_aDecorAnimDefs[$DECOR_ANIM_CLOCK][$DECOR_ANIM_STEPS])
    _eq(DecorAnimRules_TotalMs($aClock), 2000, "horloge : un tour de trotteuse en 2 s")
    _eq(UBound($aClock), 12, "horloge : 12 positions de la trotteuse")
    _eq($g_aDecorAnimDefs[$DECOR_ANIM_WINDOW_SUN][$DECOR_ANIM_LOOP], 0, "fenetre : le clip s'arrete sur sa derniere image")

    ; --- 2. Colonne a un instant donne ---------------------------------------
    Local $aSteps2 = DecorAnimRules_ParseSteps("0:100,1:50,0:100")
    _eq(DecorAnimRules_ColumnAt($aSteps2, True, 0), 0, "debut : premiere colonne")
    _eq(DecorAnimRules_ColumnAt($aSteps2, True, 120), 1, "120 ms : deuxieme etape")
    _eq(DecorAnimRules_ColumnAt($aSteps2, True, 260), 0, "boucle : reprend au debut")
    _eq(DecorAnimRules_ColumnAt($aSteps2, True, 370), 1, "boucle : deuxieme tour")
    _eq(DecorAnimRules_ColumnAt(DecorAnimRules_ParseSteps("2:30,5:30"), False, 1000), 5, "lecture unique : reste sur la derniere")

    ; --- 3. Lumiere des fenetres ------------------------------------------------
    _eq(DecorAnimRules_OverlayEquivalentAlpha(0.85, 0.6), 0.85, "sol clair : l'overlay eclaircit comme un melange normal")
    _eq(DecorAnimRules_OverlayEquivalentAlpha(0.8, 0.2), 0.2, "sol sombre : b + a.b = b + a'.(1 - b)")
    _ok(DecorAnimRules_WindowSunAlpha(0) < DecorAnimRules_WindowSunAlpha(2) And DecorAnimRules_WindowSunAlpha(2) < DecorAnimRules_WindowSunAlpha(1), _
            "lumiere : la plus douce sur le sol le plus sombre")
    _eq(DecorAnimRules_WindowSunColumn(True, -1), $DECOR_WINDOW_SUN_COL_OPEN, "fenetre ouverte : faisceau large")
    _eq(DecorAnimRules_WindowSunColumn(False, 40), $DECOR_WINDOW_SUN_COL_CLOSING, "fenetre qu'on ferme : faisceau etroit")
    _eq(DecorAnimRules_WindowSunColumn(False, 120), -1, "fenetre fermee : rien")
    _eq(DecorAnimRules_WindowSunColumn(False, -1), -1, "fenetre fermee depuis le debut : rien")
EndFunc
