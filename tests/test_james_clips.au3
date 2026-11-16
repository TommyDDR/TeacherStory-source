#include-once
#include "..\src\JamesClips.au3"
#include "_assert.au3"

; Tests des clips de James reconstruits depuis le .fla de l'original (issue #1141).
;
; Contrat teste :
;
;   1. COHERENCE DES METADONNEES generees (JamesClipsData.au3) : chaque clip a au
;      moins une etape, chaque etape tombe dans une colonne du clip et dans la
;      feuille, chaque duree est positive, l'etape de reprise d'une boucle existe ;
;      chaque colonne a sa ligne, ses cases parlantes tombent dans la feuille
;      (issue #1099), et la feuille a la taille annoncee.
;   2. CHAQUE $JAMES_ANIM_* reference dans src\ existe dans les metadonnees.
;   3. LA LECTURE suit la sequence : boucle, fin figee (stop()), reprise de
;      boucle (gotoAndPlay("loop")).
;   4. LE NOM DE CONSTANTE derive d'un clip (editeur de cinematiques) est bien
;      celui que l'outil a genere.

Func _Test_JamesClipsSheetSize(ByRef $iW, ByRef $iH)
    ; En-tete PNG : largeur et hauteur en gros-boutiste aux octets 17..24.
    Local $hFile = FileOpen(@ScriptDir & "\..\assets\images\james\james.png", 16)
    If $hFile = -1 Then Return False
    Local $bHead = FileRead($hFile, 24)
    FileClose($hFile)
    $iW = Dec(Hex(BinaryMid($bHead, 17, 4)))
    $iH = Dec(Hex(BinaryMid($bHead, 21, 4)))
    Return True
EndFunc

Func Test_JamesClips()
    _Test_Section("JamesClips")

    ; --- 1. Coherence des metadonnees -----------------------------------------
    _eq(UBound($g_aJamesClipDefs), $JAMES_CLIP_COUNT, "une definition par clip")
    Local $iSheetW = 0, $iSheetH = 0
    _ok(_Test_JamesClipsSheetSize($iSheetW, $iSheetH), "feuille lisible")
    _eq($iSheetW, $JAMES_SHEET_COLUMNS * $JAMES_CELL_WIDTH, "largeur de la feuille = colonnes x case")
    _eq($iSheetH, $JAMES_SHEET_ROWS * $JAMES_CELL_HEIGHT, "hauteur de la feuille = rangees x case")
    _eq($JAMES_TALK_ROW_FIRST, $JAMES_CLIP_COUNT, "cases parlantes rangees sous les clips")

    Local $iBadSteps = 0, $iBadCols = 0, $iBadMs = 0, $iBadLoop = 0, $iBadAnchors = 0, $sFirstBad = ""
    Local $iTalkCols = 0, $iBadTalk = 0, $mTalkSeen[]
    For $iClip = 0 To $JAMES_CLIP_COUNT - 1
        Local $iCols = JamesClip_GetColumnCount($iClip)
        Local $iSteps = JamesClip_GetStepCount($iClip)
        If $iSteps < 1 Or $iCols < 1 Then $iBadSteps += 1
        If $iCols > $JAMES_SHEET_COLUMNS Then $iBadCols += 1
        For $s = 0 To $iSteps - 1
            Local $iCol = JamesClip_GetStepColumn($iClip, $s)
            If $iCol < 0 Or $iCol >= $iCols Then
                $iBadCols += 1
                If $sFirstBad = "" Then $sFirstBad = JamesClip_GetConstName($iClip) & " etape " & $s
            EndIf
            If JamesClip_GetStepMs($iClip, $s) <= 0 Then
                $iBadMs += 1
                If $sFirstBad = "" Then $sFirstBad = JamesClip_GetConstName($iClip) & " etape " & $s
            EndIf
        Next
        If JamesClip_GetMode($iClip) = $JAMES_CLIP_MODE_LOOP_FROM Then
            Local $iLoopStep = Int($g_aJamesClipDefs[$iClip][$JAMES_CLIP_DEF_LOOP_STEP])
            If $iLoopStep < 0 Or $iLoopStep >= $iSteps Then $iBadLoop += 1
        EndIf
        ; Une ligne par colonne, rangee dans l'ordre ; ses cases parlantes (issue
        ; #1099) tombent dans la feuille, sous les clips, sans en partager aucune.
        For $c = 0 To $iCols - 1
            If __JamesClip_ColumnRow($iClip, $c) < 0 Then $iBadAnchors += 1
            Local $iTalkRow = 0, $iTalkCol = 0
            If Not JamesClip_GetTalkCell($iClip, $c, 0, $iTalkRow, $iTalkCol) Then ContinueLoop
            $iTalkCols += 1
            For $m = 0 To $JAMES_TALK_MOUTHS - 1
                If Not JamesClip_GetTalkCell($iClip, $c, $m, $iTalkRow, $iTalkCol) Then
                    $iBadTalk += 1
                    ContinueLoop
                EndIf
                Local $sCell = $iTalkRow & "|" & $iTalkCol
                If $iTalkRow < $JAMES_TALK_ROW_FIRST Or $iTalkRow >= $JAMES_SHEET_ROWS Or $iTalkCol < 0 _
                        Or $iTalkCol >= $JAMES_SHEET_COLUMNS Or MapExists($mTalkSeen, $sCell) Then $iBadTalk += 1
                $mTalkSeen[$sCell] = 1
            Next
        Next
    Next
    _eq($iBadSteps, 0, "chaque clip a au moins une etape et une colonne")
    _eq($iBadCols, 0, "chaque etape tombe dans le clip et la feuille" & ($sFirstBad = "" ? "" : " (" & $sFirstBad & ")"))
    _eq($iBadMs, 0, "chaque duree est positive")
    _eq($iBadLoop, 0, "l'etape de reprise de boucle existe")
    _eq($iBadAnchors, 0, "chaque colonne a sa ligne")
    _ok($iTalkCols > 0, "des poses parlent (" & $iTalkCols & " colonnes a bouche)")
    _eq($iBadTalk, 0, "cases parlantes : 4 par pose a bouche, distinctes, sous les clips")

    ; Cases parlantes : une pose de face parle, une pose de dos non, et une
    ; bouche hors bornes n'a pas de case.
    Local $iR = 0, $iC = 0
    _ok(JamesClip_GetTalkCell($JAMES_ANIM_FRONT_STAND, 0, 0, $iR, $iC), "face debout : case parlante")
    _ok(Not JamesClip_GetTalkCell($JAMES_ANIM_BACK_STAND, 0, 0, $iR, $iC), "dos debout : pas de bouche")
    _ok(Not JamesClip_GetTalkCell($JAMES_ANIM_FRONT_STAND, 0, $JAMES_TALK_MOUTHS, $iR, $iC), "bouche hors bornes : pas de case")

    ; --- 2. Chaque $JAMES_ANIM_* de src\ existe --------------------------------
    Local $mKnown[]
    For $iClip = 0 To $JAMES_CLIP_COUNT - 1
        $mKnown[JamesClip_GetConstName($iClip)] = 1
    Next
    Local $aFiles = _Test_JamesClipsListSources()
    Local $sMissing = ""
    For $i = 0 To UBound($aFiles) - 1
        Local $sSrc = FileRead($aFiles[$i])
        ; Hors commentaires : une ligne commencant par ';' n'est pas du code.
        $sSrc = StringRegExpReplace($sSrc, "(?m)^\s*;.*$", "")
        Local $aRefs = StringRegExp($sSrc, "\$JAMES_ANIM_([A-Z0-9_]+)", 3)
        If @error Then ContinueLoop
        For $r = 0 To UBound($aRefs) - 1
            If Not MapExists($mKnown, $aRefs[$r]) And Not StringInStr($sMissing, $aRefs[$r] & " ") Then
                $sMissing &= $aRefs[$r] & " "
            EndIf
        Next
    Next
    _eq(StringStripWS($sMissing, 3), "", "toutes les $JAMES_ANIM_* de src\ sont des clips generes")

    ; --- 3. Lecture -------------------------------------------------------------
    ; Boucle : apres une sequence complete, on repart de la 1re etape.
    Local $iTalk = $JAMES_ANIM_BACK_TALK
    _eq(JamesClip_GetMode($iTalk), $JAMES_CLIP_MODE_LOOP, "talk boucle")
    _eq(JamesClip_GetStepAtMs($iTalk, 0), 0, "talk : etape 0 au depart")
    _eq(JamesClip_GetStepAtMs($iTalk, JamesClip_GetDurationMs($iTalk)), 0, "talk : etape 0 apres un tour")
    _eq(JamesClip_GetStepAtMs($iTalk, JamesClip_GetStepMs($iTalk, 0)), 1, "talk : etape 1 au bout de la 1re duree")
    ; Fin figee : un clip joue une fois reste sur sa derniere etape.
    Local $iWait = $JAMES_ANIM_FRONT_WAIT
    _eq(JamesClip_GetMode($iWait), $JAMES_CLIP_MODE_ONCE, "wait joue une fois")
    _eq(JamesClip_GetColumnAtMs($iWait, 999999), JamesClip_GetLastColumn($iWait), "wait : figee sur la derniere image")
    _ok(JamesClip_IsFinishedAtMs($iWait, JamesClip_GetDurationMs($iWait)), "wait : finie a sa duree")
    _ok(Not JamesClip_IsFinishedAtMs($iWait, 0), "wait : pas finie au depart")
    ; Reprise de boucle : apres l'intro, on reboucle sur l'etape de reprise.
    Local $iCharge = $JAMES_ANIM_BACK_CHARGE
    _eq(JamesClip_GetMode($iCharge), $JAMES_CLIP_MODE_LOOP_FROM, "charge reprend sa boucle")
    Local $iLoopStep = Int($g_aJamesClipDefs[$iCharge][$JAMES_CLIP_DEF_LOOP_STEP])
    _eq(JamesClip_GetStepAtMs($iCharge, JamesClip_GetDurationMs($iCharge)), $iLoopStep, "charge : apres l'intro, etape de reprise")
    ; Clip inconnu : une colonne, aucune etape hors feuille.
    _eq(JamesClip_GetColumnCount(-1), 1, "clip inconnu : 1 colonne")
    _eq(JamesClip_GetColumnAtMs(-1, 500), 0, "clip inconnu : colonne 0")

    ; --- 4. Nom de constante -----------------------------------------------------
    _eq(JamesClip_GetConstName($JAMES_ANIM_FRONT_FINGER_COOL), "FRONT_FINGER_COOL", "nom : camelCase -> SNAKE")
    _eq(JamesClip_GetConstName($JAMES_ANIM_BACK_CHARGE2), "BACK_CHARGE2", "nom : chiffre colle")
    _eq(JamesClip_GetConstName($JAMES_ANIM_GAME_BUY_COFFEE), "GAME_BUY_COFFEE", "nom : rangee propre au jeu")
EndFunc

; Fichiers .au3 de src\ (hors donnees generees).
Func _Test_JamesClipsListSources()
    Local $aOut[0]
    Local $sDir = @ScriptDir & "\..\src\"
    Local $hSearch = FileFindFirstFile($sDir & "*.au3")
    If $hSearch = -1 Then Return $aOut
    While 1
        Local $sName = FileFindNextFile($hSearch)
        If @error Then ExitLoop
        If $sName = "JamesClipsData.au3" Then ContinueLoop
        ReDim $aOut[UBound($aOut) + 1]
        $aOut[UBound($aOut) - 1] = $sDir & $sName
    WEnd
    FileClose($hSearch)
    Return $aOut
EndFunc
