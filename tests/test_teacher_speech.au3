#include-once
#include "..\src\TeacherSpeech.au3"
#include "..\src\Localization.au3"
#include "_assert.au3"

; Tests de la parole deformee de James sous le chapeau templier (issue #1154,
; Teacher.distortSpeech de l'original).
;
; Contrat teste :
;
;   1. LA DECOUPE. Les mots sont separes par l'espace, le point, la virgule,
;      "!" et "?", recopies tels quels. Apostrophe et tiret restent dans le
;      mot. La fin de la replique compte comme un separateur.
;   2. LES LONGUEURS. Un mot de 4 lettres ou plus tire un marmonnement long, de
;      2 ou 3 lettres un court (une lettre accentuee compte pour une), un mot
;      d'une lettre est garde. Un tirage par mot remplace.
;   3. LE CHAPEAU. Seul le casque du templier deforme ; tete nue ou autre
;      chapeau, la replique est intacte.
;   4. LES GROUPES. Les marmonnements du jeu sont tires de m_mpfLong et
;      m_mpfShort, qui n'ont que des m, p et f (aucun separateur : la deformation
;      garde les mots de la replique).
;   5. LE BRANCHEMENT. Toute parole de James passe par TeacherCutscene_SetSayText,
;      seul point qui pose le texte de sa bulle ; les bulles d'evenement et les
;      bulles muettes n'y sont pas deformees.

; Tirage deterministe : "L" pour un mot long, "s" pour un court.
Global $g_iTestTeacherSpeechPicks = 0
Func _Test_TeacherSpeechPick($bLong)
    $g_iTestTeacherSpeechPicks += 1
    If $bLong Then Return "L"
    Return "s"
EndFunc

Func _Test_TeacherSpeechDistort($sText)
    Return TeacherSpeech_Distort($sText, "_Test_TeacherSpeechPick")
EndFunc

; Corps d'une fonction d'un fichier de src\.
Func _Test_TeacherSpeechFuncBody($sFile, $sFuncName)
    Local $sSrc = FileRead(@ScriptDir & "\..\src\" & $sFile)
    Local $iStart = StringInStr($sSrc, "Func " & $sFuncName & "(", 1)
    If $iStart = 0 Then Return ""
    Local $iEnd = StringInStr($sSrc, @LF & "EndFunc", 1, 1, $iStart)
    If $iEnd = 0 Then Return ""
    Return StringMid($sSrc, $iStart, $iEnd - $iStart)
EndFunc

; Fonctions de src\*.au3 qui posent un texte non vide dans la bulle de James,
; separees par des virgules.
Func _Test_TeacherSpeechSayTextWriters()
    Local $sDir = @ScriptDir & "\..\src\"
    Local $hSearch = FileFindFirstFile($sDir & "*.au3")
    If $hSearch = -1 Then Return ""

    Local $sWriters = ""
    While 1
        Local $sFile = FileFindNextFile($hSearch)
        If @error Then ExitLoop

        Local $sFunc = ""
        Local $aLines = StringSplit(StringReplace(FileRead($sDir & $sFile), @CRLF, @LF), @LF, 2)
        For $i = 0 To UBound($aLines) - 1
            Local $sLine = StringStripWS($aLines[$i], 1)
            If StringLeft($sLine, 1) = ";" Then ContinueLoop
            Local $aFunc = StringRegExp($sLine, "^Func\s+(\w+)\(", 1)
            If IsArray($aFunc) Then $sFunc = $aFunc[0]
            ; Affectation d'autre chose que "" (l'effacement de la bulle).
            If StringRegExp($sLine, '\$g_sTeacherCutsceneSayText\s*=\s*(?!""|=)\S') Then
                $sWriters &= ($sWriters = "" ? "" : ",") & $sFile & ":" & $sFunc
            EndIf
        Next
    WEnd
    FileClose($hSearch)
    Return $sWriters
EndFunc

Func Test_TeacherSpeech()
    _Test_Section("TeacherSpeech")

    ; --- Decoupe et separateurs ------------------------------------------------
    _eq(_Test_TeacherSpeechDistort("Bonjour."), "L.", "Bonjour. -> L.")
    _eq(_Test_TeacherSpeechDistort("Oui Charlotte ?"), "s L ?", "Oui Charlotte ? -> s L ?")
    _eq(_Test_TeacherSpeechDistort("Bien, merci !"), "L, L !", "virgule et ! gardes")
    _eq(_Test_TeacherSpeechDistort("Quoi ?!"), "L ?!", "separateurs consecutifs gardes")
    _eq(_Test_TeacherSpeechDistort("...BORDEL !!"), "...L !!", "points en tete gardes")
    _eq(_Test_TeacherSpeechDistort("D'accord..."), "L...", "l'apostrophe reste dans le mot")
    _eq(_Test_TeacherSpeechDistort("peut-" & ChrW(0xEA) & "tre"), "L", "le tiret reste dans le mot")
    _eq(_Test_TeacherSpeechDistort("..."), "...", "replique sans mot intacte")
    _eq(_Test_TeacherSpeechDistort(""), "", "replique vide")
    _eq(_Test_TeacherSpeechDistort("Bonjour les enfants"), "L s L", "fin de replique = separateur")

    ; --- Longueurs ---------------------------------------------------------------
    _eq(_Test_TeacherSpeechDistort("on"), "s", "2 lettres -> court")
    _eq(_Test_TeacherSpeechDistort("les"), "s", "3 lettres -> court")
    _eq(_Test_TeacherSpeechDistort("tous"), "L", "4 lettres -> long")
    _eq(_Test_TeacherSpeechDistort(ChrW(0xE9) & "t" & ChrW(0xE9)), "s", "lettre accentuee = une lettre")
    _eq(_Test_TeacherSpeechDistort(ChrW(0xE0)), ChrW(0xE0), "mot d'une lettre garde")
    _eq(_Test_TeacherSpeechDistort("Il y a un " & ChrW(0xE9) & "l" & ChrW(0xE8) & "ve."), "s y a s L.", _
            "mots d'une lettre gardes au milieu de la replique")

    $g_iTestTeacherSpeechPicks = 0
    _Test_TeacherSpeechDistort("Il y a un " & ChrW(0xE9) & "l" & ChrW(0xE8) & "ve.")
    _eq($g_iTestTeacherSpeechPicks, 3, "un tirage par mot remplace")

    ; --- Chapeau -----------------------------------------------------------------
    _eq(TeacherSpeech_ForHat("Oui Charlotte ?", "templier", "_Test_TeacherSpeechPick"), "s L ?", _
            "casque du templier : replique deformee")
    _eq(TeacherSpeech_ForHat("Oui Charlotte ?", "", "_Test_TeacherSpeechPick"), "Oui Charlotte ?", _
            "tete nue : replique intacte")
    _eq(TeacherSpeech_ForHat("Oui Charlotte ?", "cowboy", "_Test_TeacherSpeechPick"), "Oui Charlotte ?", _
            "autre chapeau : replique intacte")

    ; --- Groupes de random.txt ---------------------------------------------------
    L10n_Init("fr")
    Local $aGroups[2] = [TeacherSpeech_MumbleGroup(True), TeacherSpeech_MumbleGroup(False)]
    _eq($aGroups[0], "m_mpfLong", "mot long -> m_mpfLong")
    _eq($aGroups[1], "m_mpfShort", "mot court -> m_mpfShort")
    For $g = 0 To UBound($aGroups) - 1
        _ok(L10n_HasRandom($aGroups[$g]), $aGroups[$g] & " existe dans random.txt")
        Local $sBad = ""
        For $iter = 1 To 50
            Local $sMumble = L10n_Random($aGroups[$g])
            If Not StringRegExp($sMumble, "^[mMpPfF]+$") Then
                $sBad = $sMumble
                ExitLoop
            EndIf
        Next
        _ok($sBad = "", $aGroups[$g] & " ne tire que des m, p et f" & ($sBad <> "" ? " ([" & $sBad & "])" : ""))
    Next

    ; --- Branchement -------------------------------------------------------------
    _eq(_Test_TeacherSpeechSayTextWriters(), "TeacherCutscene.au3:TeacherCutscene_SetSayText", _
            "seul TeacherCutscene_SetSayText pose le texte de la bulle de James")

    Local $sSetSay = _Test_TeacherSpeechFuncBody("TeacherCutscene.au3", "TeacherCutscene_SetSayText")
    _ok(StringInStr($sSetSay, "TeacherSpeech_ForHat(") > 0, "SetSayText passe la parole par TeacherSpeech_ForHat")
    _ok(StringInStr($sSetSay, "$g_sSelectedHat") > 0, "SetSayText lit le chapeau porte")

    Local $sPick = _Test_TeacherSpeechFuncBody("TeacherCutscene.au3", "TeacherCutscene_PickMumble")
    _ok(StringInStr($sPick, "L10n_Random(TeacherSpeech_MumbleGroup(") > 0, "le tirage du jeu lit random.txt")

    Local $sShow = _Test_TeacherSpeechFuncBody("TeacherCutscene.au3", "TeacherCutscene_ShowSayBubble")
    _ok(StringInStr($sShow, "TeacherCutscene_SetSayText($sLine, Not $bEvent)") > 0, _
            "ShowSayBubble deforme tout sauf les bulles d'evenement")

    Local $sCutscene = FileRead(@ScriptDir & "\..\src\TeacherCutscene.au3")
    _ok(StringInStr($sCutscene, "TeacherCutscene_SetSayText(String($g_aTeacherCutsceneSteps[$iIdx][1]), Not $g_bTeacherCutsceneSaySilent)") > 0, _
            "le step SAY deforme tout sauf les bulles muettes")

    Local $sEvent = _Test_TeacherSpeechFuncBody("SkillScore.au3", "SkillScore_ShowEvent")
    _ok(StringInStr($sEvent, "TeacherCutscene_ShowSayBubble($sLine, $iMs, True)") > 0, _
            "t.event reste lisible sous le casque du templier")
EndFunc
