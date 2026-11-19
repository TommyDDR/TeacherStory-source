#include-once
#include <GDIPlus.au3>
#include "..\src\XmasHatRules.au3"
#include "_assert.au3"
#include "_db.au3"

; Chapeaux de Noel debloques par l'etoile des sapins (issue #1268).
;
; Contrat teste :
;
;   1. L'ENSEMBLE : les chapeaux portables sont ceux du grade (grade - 1
;      premiers), puis les chapeaux de Noel obtenus, dans l'ordre des cases ;
;      un chapeau de Noel obtenu compte meme au grade 1, et jamais en double.
;   2. LE CYCLE (touche « c ») : tete nue, puis chaque chapeau portable, puis
;      retour a la tete nue ; un chapeau porte hors de l'ensemble repart du debut.
;   3. L'ETOILE : son rectangle couvre les pixels de l'etoile des deux sapins
;      (pointe et branches), pas le feuillage en dessous.
;   4. LA BASE : trois chapeaux de Noel en cases 9 a 11, un par lieu, chacun
;      avec ses feuilles de James ; la sauvegarde a sa table de chapeaux obtenus.

Func Test_XmasHats()
    _Test_Section("Chapeaux de Noel (#1268)")

    Local $aGrade[3] = ["cowboy", "tricorne", "templier"]
    Local $aXmas[3] = ["noel", "renne", "bonhomme_neige"]
    Local $mNone[]
    Local $mRenne[]
    $mRenne["renne"] = True
    Local $mAll[]
    $mAll["noel"] = True
    $mAll["renne"] = True
    $mAll["bonhomme_neige"] = True

    ; --- 1. Ensemble --------------------------------------------------------
    _eq(_Test_XmasHats_Join(XmasHatRules_UnlockedKeys($aGrade, 1, $aXmas, $mNone)), "", "grade 1, rien obtenu : tete nue seulement")
    _eq(_Test_XmasHats_Join(XmasHatRules_UnlockedKeys($aGrade, 3, $aXmas, $mNone)), "cowboy,tricorne", "grade 3 : deux chapeaux de grade")
    _eq(_Test_XmasHats_Join(XmasHatRules_UnlockedKeys($aGrade, 99, $aXmas, $mNone)), "cowboy,tricorne,templier", "grade au-dela : borne aux chapeaux de grade")
    _eq(_Test_XmasHats_Join(XmasHatRules_UnlockedKeys($aGrade, 1, $aXmas, $mRenne)), "renne", "grade 1 : le chapeau de Noel obtenu compte")
    _eq(_Test_XmasHats_Join(XmasHatRules_UnlockedKeys($aGrade, 2, $aXmas, $mAll)), "cowboy,noel,renne,bonhomme_neige", _
            "grade puis Noel, dans l'ordre des cases")
    Local $mUnknown[]
    $mUnknown["inconnu"] = True
    _eq(_Test_XmasHats_Join(XmasHatRules_UnlockedKeys($aGrade, 1, $aXmas, $mUnknown)), "", "cle obtenue absente de la reference : ignoree")
    Local $aDup[1] = ["cowboy"]
    Local $mDup[]
    $mDup["cowboy"] = True
    _eq(_Test_XmasHats_Join(XmasHatRules_UnlockedKeys($aGrade, 2, $aDup, $mDup)), "cowboy", "jamais de doublon")
    _eq(XmasHatRules_GradeUnlockedCount(0, 8), 0, "grade 0 : aucun chapeau de grade")
    _eq(XmasHatRules_GradeUnlockedCount(4, 8), 3, "grade 4 : trois chapeaux de grade")

    ; --- 2. Cycle -----------------------------------------------------------
    Local $aEmpty[0]
    Local $aTwo[2] = ["cowboy", "renne"]
    _eq(XmasHatRules_NextHat($aEmpty, ""), "", "aucun chapeau : tete nue")
    _eq(XmasHatRules_NextHat($aEmpty, "cowboy"), "", "aucun chapeau, chapeau porte : retire")
    _eq(XmasHatRules_NextHat($aTwo, ""), "cowboy", "tete nue -> premier chapeau")
    _eq(XmasHatRules_NextHat($aTwo, "cowboy"), "renne", "premier -> chapeau de Noel")
    _eq(XmasHatRules_NextHat($aTwo, "renne"), "", "dernier -> tete nue")
    _eq(XmasHatRules_NextHat($aTwo, "trex"), "cowboy", "chapeau hors ensemble : repart du debut")

    ; --- 3. Etoile ----------------------------------------------------------
    _ok(XmasHatRules_IsInStarRect(11, 0), "pointe haute de l'etoile")
    _ok(XmasHatRules_IsInStarRect(8, 2), "branche gauche")
    _ok(XmasHatRules_IsInStarRect(14, 2), "branche droite")
    _ok(XmasHatRules_IsInStarRect(11, 6), "pointe basse")
    _ok(Not XmasHatRules_IsInStarRect(11, 7), "feuillage sous l'etoile exclu")
    _ok(Not XmasHatRules_IsInStarRect(7, 2), "a gauche de l'etoile")
    _ok(Not XmasHatRules_IsInStarRect(15, 2), "a droite de l'etoile")
    _eq(_Test_XmasHats_StarPixelsOutside("sapin1"), 0, "sapin1 : aucun pixel d'etoile hors du rectangle")
    _eq(_Test_XmasHats_StarPixelsOutside("sapin2"), 0, "sapin2 : aucun pixel d'etoile hors du rectangle")

    ; --- 4. Base ------------------------------------------------------------
    _Test_OpenSharedSeededDb()
    _eq(_Test_Count("xmas_hats"), 3, "reference : trois chapeaux de Noel")
    _eq(_Test_ScalarText("SELECT group_concat(chapeau, ',') FROM (SELECT chapeau FROM xmas_hats ORDER BY id)"), _
            "noel,renne,bonhomme_neige", "reference : ordre des cases")
    _eq(_Test_ScalarText("SELECT group_concat(id, ',') FROM (SELECT id FROM xmas_hats ORDER BY id)"), "9,10,11", _
            "reference : cases 9 a 11, a la suite des 8 chapeaux de grade")
    _eq(_Test_ScalarText("SELECT group_concat(lieu, ',') FROM (SELECT lieu FROM xmas_hats ORDER BY id)"), "home,staff,class", _
            "reference : maison, salle des profs, classe")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM xmas_hats x JOIN valeurs v ON v.chapeau = x.chapeau"), 0, _
            "reference : aucune cle partagee avec les chapeaux de grade")
    Local $aKeys[0]
    _Test_ColumnValues("SELECT chapeau FROM xmas_hats ORDER BY id", $aKeys)
    Local $iMissing = 0
    For $i = 0 To UBound($aKeys) - 1
        If Not FileExists(_Test_RepoPath("assets/images/james/james_" & $aKeys[$i] & ".png")) Then $iMissing += 1
        If Not FileExists(_Test_RepoPath("assets/images/james/james_" & $aKeys[$i] & "_fatigue.png")) Then $iMissing += 1
    Next
    _eq($iMissing, 0, "feuilles de James coiffe et fatigue presentes pour chaque chapeau de Noel")
    _eq(_Test_Scalar("SELECT COUNT(*) FROM pragma_table_info('hats_unlocked', 'save') WHERE name = 'chapeau' AND pk = 1"), 1, _
            "sauvegarde : table hats_unlocked, cle = chapeau")
EndFunc

Func _Test_XmasHats_Join($aKeys)
    Local $sOut = ""
    For $i = 0 To UBound($aKeys) - 1
        $sOut &= ($i > 0 ? "," : "") & $aKeys[$i]
    Next
    Return $sOut
EndFunc

; Pixels opaques jaunes / orange (l'etoile : R fort, B faible) des 7 premieres
; lignes du sapin $sName tombant hors du rectangle de l'etoile (-1 si l'image
; manque ou si aucun pixel d'etoile n'est trouve). Plus bas, le feuillage a ses
; propres boules orange.
Func _Test_XmasHats_StarPixelsOutside($sName)
    _GDIPlus_Startup()
    Local $hBmp = _GDIPlus_BitmapCreateFromFile(_Test_RepoPath("assets/images/xmas/" & $sName & ".png"))
    If @error Or $hBmp = 0 Then
        _GDIPlus_Shutdown()
        Return -1
    EndIf
    Local $iW = _GDIPlus_ImageGetWidth($hBmp)
    Local $iOutside = 0, $iInside = 0
    For $iY = 0 To 6
        For $iX = 0 To $iW - 1
            Local $iArgb = _GDIPlus_BitmapGetPixel($hBmp, $iX, $iY)
            Local $iA = BitAND(BitShift($iArgb, 24), 0xFF)
            Local $iR = BitAND(BitShift($iArgb, 16), 0xFF)
            Local $iB = BitAND($iArgb, 0xFF)
            If $iA = 0 Or $iR < 0xC0 Or $iB > 0x40 Then ContinueLoop
            If XmasHatRules_IsInStarRect($iX, $iY) Then
                $iInside += 1
            Else
                $iOutside += 1
            EndIf
        Next
    Next
    _GDIPlus_BitmapDispose($hBmp)
    _GDIPlus_Shutdown()
    If $iInside = 0 Then Return -1
    Return $iOutside
EndFunc
