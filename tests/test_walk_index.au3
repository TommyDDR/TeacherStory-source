#include-once
#include "..\src\StudentWalkIndex.au3"
#include "_assert.au3"

; Tests de l'index eleve -> marcheur (issue #1295).
;
; Contrat teste : l'index repond exactement comme le balayage du registre qu'il
; remplace, a chaque etape d'une suite d'ajouts et de retraits. Le registre de
; reference ci-dessous reproduit les trois gestes de StudentWalk.au3 : ligne
; ajoutee en fin de liste, ligne retiree par echange avec la derniere, liste
; videe.
;
; Et un filet statique : tout endroit de StudentWalk.au3 qui redimensionne le
; registre tient l'index a jour. Un quatrieme geste ajoute sans cela ferait
; repondre a l'index une ligne perimee -- un eleve dessine debout a la place
; d'un autre, sans que rien ne plante.

Global $g_aTestWalkRegistry[0]

Func _Test_WalkScan($iStudent)
    For $i = 0 To UBound($g_aTestWalkRegistry) - 1
        If $g_aTestWalkRegistry[$i] = $iStudent Then Return $i
    Next
    Return -1
EndFunc

Func _Test_WalkAdd($iStudent)
    Local $iRow = UBound($g_aTestWalkRegistry)
    ReDim $g_aTestWalkRegistry[$iRow + 1]
    $g_aTestWalkRegistry[$iRow] = $iStudent
    WalkIndex_Set($iStudent, $iRow)
EndFunc

Func _Test_WalkRemove($iRow)
    Local $iLast = UBound($g_aTestWalkRegistry) - 1
    WalkIndex_OnSwapRemove($iRow, $iLast + 1, $g_aTestWalkRegistry[$iRow], $g_aTestWalkRegistry[$iLast])
    If $iRow < $iLast Then $g_aTestWalkRegistry[$iRow] = $g_aTestWalkRegistry[$iLast]
    ReDim $g_aTestWalkRegistry[$iLast]
EndFunc

; L'index et le balayage donnent-ils la meme ligne pour chaque eleve de 0 a
; $iMaxStudent ?
Func _Test_WalkAgrees($iMaxStudent)
    For $iStudent = 0 To $iMaxStudent
        If WalkIndex_Get($iStudent) <> _Test_WalkScan($iStudent) Then Return False
    Next
    Return True
EndFunc

Func Test_WalkIndex()
    _Test_Section("WalkIndex")

    ReDim $g_aTestWalkRegistry[0]
    WalkIndex_Reset()

    ; --- Index vide ---------------------------------------------------------------
    _eq(WalkIndex_Get(0), -1, "index vide : personne ne marche")
    _eq(WalkIndex_Get(23), -1, "index vide : eleve au-dela de l'index")
    _eq(WalkIndex_Get(-1), -1, "eleve -1 : pas de marcheur, sans erreur")

    ; --- Ajouts -------------------------------------------------------------------
    _Test_WalkAdd(4)
    _Test_WalkAdd(0)
    _Test_WalkAdd(7)
    _eq(WalkIndex_Get(4), 0, "premier marcheur : ligne 0")
    _eq(WalkIndex_Get(0), 1, "l'eleve 0 a bien un marcheur (ligne 1), et non « aucun »")
    _eq(WalkIndex_Get(7), 2, "troisieme marcheur : ligne 2")
    _eq(WalkIndex_Get(3), -1, "eleve dans l'index mais jamais leve : aucun")
    _eq(WalkIndex_Get(8), -1, "eleve juste au-dela de l'index : aucun")
    _ok(_Test_WalkAgrees(10), "ajouts : l'index repond comme le balayage")

    ; --- Retrait au milieu : la derniere ligne prend la place -------------------
    _Test_WalkRemove(0)
    _eq(WalkIndex_Get(4), -1, "eleve retire : plus de marcheur")
    _eq(WalkIndex_Get(7), 0, "le dernier a pris la ligne liberee")
    _eq(WalkIndex_Get(0), 1, "les autres lignes ne bougent pas")
    _ok(_Test_WalkAgrees(10), "retrait au milieu : l'index repond comme le balayage")

    ; --- Retrait de la derniere ligne --------------------------------------------
    _Test_WalkRemove(1)
    _eq(WalkIndex_Get(0), -1, "retrait de la derniere ligne : plus de marcheur")
    _eq(WalkIndex_Get(7), 0, "retrait de la derniere ligne : l'autre ne bouge pas")
    _ok(_Test_WalkAgrees(10), "retrait en fin : l'index repond comme le balayage")

    ; --- Retrait du seul marcheur ----------------------------------------------
    _Test_WalkRemove(0)
    _eq(WalkIndex_Get(7), -1, "registre vide : plus personne")
    _ok(_Test_WalkAgrees(10), "registre vide : l'index repond comme le balayage")

    ; --- Meme eleve releve apres s'etre rassis ------------------------------------
    _Test_WalkAdd(7)
    _Test_WalkAdd(2)
    _Test_WalkRemove(0)
    _Test_WalkAdd(7)
    _eq(WalkIndex_Get(2), 0, "eleve releve : l'autre a pris la ligne 0")
    _eq(WalkIndex_Get(7), 1, "eleve releve : sa nouvelle ligne, pas l'ancienne")
    _ok(_Test_WalkAgrees(10), "eleve releve : l'index repond comme le balayage")

    ; --- Suite longue, classe entiere debout puis assise dans le desordre ----------
    ReDim $g_aTestWalkRegistry[0]
    WalkIndex_Reset()
    Local $bAgrees = True
    For $iStudent = 0 To 23
        _Test_WalkAdd($iStudent)
        If Not _Test_WalkAgrees(25) Then $bAgrees = False
    Next
    _ok($bAgrees, "24 eleves leves : l'index suit a chaque ajout")
    ; Ordre de rassise fixe et sans rapport avec l'ordre de levee.
    Local $aOrder[24] = [5, 0, 17, 3, 12, 0, 9, 2, 14, 1, 7, 0, 4, 3, 8, 2, 1, 5, 0, 3, 2, 1, 1, 0]
    $bAgrees = True
    For $i = 0 To 23
        _Test_WalkRemove(Mod($aOrder[$i], UBound($g_aTestWalkRegistry)))
        If Not _Test_WalkAgrees(25) Then $bAgrees = False
    Next
    _ok($bAgrees, "24 eleves rassis dans le desordre : l'index suit a chaque retrait")
    _eq(UBound($g_aTestWalkRegistry), 0, "tout le monde est rassis")

    ; --- Remise a zero ------------------------------------------------------------
    _Test_WalkAdd(3)
    _Test_WalkAdd(6)
    WalkIndex_Reset()
    _eq(WalkIndex_Get(3), -1, "remise a zero : plus aucun marcheur")
    _eq(WalkIndex_Get(6), -1, "remise a zero : ni le second")

    ; --- Bords --------------------------------------------------------------------
    WalkIndex_Set(-1, 0)
    _eq(WalkIndex_Get(-1), -1, "eleve negatif : ignore")
    WalkIndex_Set(2, -1)
    _eq(WalkIndex_Get(2), -1, "ligne negative : ignoree")
    WalkIndex_Clear(40)
    _eq(WalkIndex_Get(40), -1, "retrait d'un eleve hors index : sans erreur")

    ; --- Filet statique : le registre et l'index bougent ensemble -----------------
    ; Chaque ReDim du registre dans StudentWalk.au3 doit avoir, dans les lignes
    ; qui l'entourent (huit avant, trois apres), l'appel WalkIndex_ qui le reflete.
    Local $sSource = FileRead(@ScriptDir & "\..\src\StudentWalk.au3")
    _ok($sSource <> "", "StudentWalk.au3 lisible")
    Local $aLines = StringSplit(StringReplace($sSource, @CR, ""), @LF, 2)
    Local $iReDims = 0
    Local $iCovered = 0
    For $i = 0 To UBound($aLines) - 1
        If Not StringRegExp($aLines[$i], "^\s*ReDim \$g_aStudentWalkers\[") Then ContinueLoop
        $iReDims += 1
        Local $bNear = False
        For $j = $i - 8 To $i + 3
            If $j < 0 Or $j >= UBound($aLines) Then ContinueLoop
            If StringInStr($aLines[$j], "WalkIndex_") > 0 Then $bNear = True
        Next
        If $bNear Then
            $iCovered += 1
        Else
            _ok(False, "StudentWalk.au3 ligne " & ($i + 1) & " : registre redimensionne sans mise a jour de l'index")
        EndIf
    Next
    _eq($iReDims, 3, "trois gestes redimensionnent le registre (ajout, retrait, vidage)")
    _eq($iCovered, $iReDims, "chacun tient l'index a jour")
    ; StudentWalk_FindWalkerIndex lit l'index, puis relit la ligne dans le registre
    ; avant de la rendre : un index perime ne doit jamais sortir du tableau.
    Local $iFunc = StringInStr($sSource, "Func StudentWalk_FindWalkerIndex(")
    Local $sBody = StringMid($sSource, $iFunc, StringInStr($sSource, "EndFunc", 1, 1, $iFunc) - $iFunc)
    _ok($iFunc > 0 And StringInStr($sBody, "WalkIndex_Get($iStudent)") > 0, "StudentWalk_FindWalkerIndex lit l'index")
    _ok(StringInStr($sBody, "$iRow < UBound($g_aStudentWalkers)") > 0, "... verifie que la ligne existe")
    _ok(StringInStr($sBody, "[$iRow][$SWALK_STUDENT]) = Int($iStudent)") > 0, "... et qu'elle est bien celle de l'eleve")
    ; Le registre n'est redimensionne nulle part ailleurs dans le jeu.
    Local $hSearch = FileFindFirstFile(@ScriptDir & "\..\src\*.au3")
    Local $sOthers = ""
    While $hSearch <> -1
        Local $sFile = FileFindNextFile($hSearch)
        If @error Then ExitLoop
        If $sFile = "StudentWalk.au3" Then ContinueLoop
        If StringInStr(FileRead(@ScriptDir & "\..\src\" & $sFile), "ReDim $g_aStudentWalkers") > 0 Then $sOthers &= $sFile & " "
    WEnd
    If $hSearch <> -1 Then FileClose($hSearch)
    _eq($sOthers, "", "aucun autre module ne redimensionne le registre")
EndFunc
