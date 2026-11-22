#include-once
#include "..\src\BonusStudentRules.au3"
#include "..\src\HtmlTextMarkup.au3"
#include "..\src\SceneScoreRules.au3"
#include "_assert.au3"

; Envoi d'eleves (issue #1187).
;
; Contrat teste :
;
;   1. LA NOTE VISEE : au moins la note d'arrivee + 2, jamais sous 12, jamais
;      au-dessus de 20, tiree uniformement dans cet intervalle.
;   2. LA RECOMPENSE : budget proportionnel a la difficulte (bornee 1..4), objet
;      peu commun.
;   3. LE CADEAU : une chance sur quatre, l'un des trois consommables.
;   4. LES TEXTES : expediteurs par emplacement, annonce selon le sexe, message
;      avec ou sans cadeau, HTML de l'original traduit en markup couleur.
;   5. LA FRISE : le nombre de cours d'origine se deduit des objectifs bonus.
;   6. LE CABLAGE : schema v1 refait (sans migration), cles i18n et sons presents.

Func Test_BonusStudent()
    _Test_Section("Envoi d'eleves (#1187)")

    ; --- 1. Note visee ---------------------------------------------------------
    _eq(BonusStudentRules_TargetMin(5), 12, "note 5 : au moins 12")
    _eq(BonusStudentRules_TargetMin(10), 12, "note 10 : 12")
    _eq(BonusStudentRules_TargetMin(10.5), 13, "note 10.5 : 13 (note + 2 arrondie au-dessus)")
    _eq(BonusStudentRules_TargetMin(15), 17, "note 15 : 17")
    _eq(BonusStudentRules_TargetMin(19), 20, "note 19 : plafonnee a 20")
    _eq(BonusStudentRules_PickTarget(8, 0), 12, "tirage bas : la borne basse")
    _eq(BonusStudentRules_PickTarget(8, 0.9999), 20, "tirage haut : 20")
    _eq(BonusStudentRules_PickTarget(15, 0.5), 19, "note 15, tirage a mi-course : 19 (17..20)")
    Local $bInRange = True
    For $i = 0 To 50
        Local $iPick = BonusStudentRules_PickTarget(Random(0, 20), Random())
        If $iPick < 12 Or $iPick > 20 Then $bInRange = False
    Next
    _ok($bInRange, "la note visee reste dans 12..20")
    _ok(BonusStudentRules_IsReached(14, 14), "note egale a la cible : atteint")
    _ok(Not BonusStudentRules_IsReached(13.5, 14), "note sous la cible : pas atteint")

    ; --- 2. Recompense -----------------------------------------------------------
    _eq(BonusStudentRules_BudgetReward(1), 10, "difficulte 1 : 10 de budget")
    _eq(BonusStudentRules_BudgetReward(4), 40, "difficulte 4 : 40 de budget")
    _eq(BonusStudentRules_BudgetReward(0), 10, "difficulte bornee a 1")
    _eq(BonusStudentRules_BudgetReward(9), 40, "difficulte bornee a 4")
    _eq($BONUS_ITEM_RARITY, 1, "objet peu commun (rarete 1)")

    ; --- 3. Cadeau ---------------------------------------------------------------
    _eq(BonusStudentRules_RollGift(0.25, 0), -1, "chance 0.25 : pas de cadeau")
    _eq(BonusStudentRules_RollGift(0.24, 0), 0, "chance sous 0.25 : la boisson")
    _eq(BonusStudentRules_RollGift(0.1, 0.5), 1, "l'eponge")
    _eq(BonusStudentRules_RollGift(0.1, 0.9999), 2, "la pilule")
    _eq($BONUS_STUDENT_MAX_SLOTS, 2, "deux emplacements d'objectif bonus")

    ; --- 4. Textes ---------------------------------------------------------------
    _eq(BonusStudentRules_SenderKey(0), "BonusStudent_Sender1", "1er eleve recu : TommyDDR")
    _eq(BonusStudentRules_SenderKey(1), "BonusStudent_Sender2", "2e eleve recu : Seleste")
    _ok(Not BonusStudentRules_SenderIsFemale(0), "TommyDDR est un garcon")
    _ok(BonusStudentRules_SenderIsFemale(1), "Seleste est une fille")
    _eq(BonusStudentRules_AnnounceKey(True), "NewStudentAnnounceFemale", "annonce d'une fille")
    _eq(BonusStudentRules_AnnounceKey(False), "NewStudentAnnounceMale", "annonce d'un garcon")
    _eq(BonusStudentRules_MessageKey(-1), "NewStudent", "message sans cadeau")
    _eq(BonusStudentRules_MessageKey(2), "NewStudentWithGift", "message avec cadeau")

    ; Cadeau credite une seule fois, apres le message (issue #1336).
    Local $iPending = 2
    _eq(BonusStudentRules_TakePendingGift($iPending), 2, "cadeau en attente : rendu au premier credit")
    _eq(BonusStudentRules_TakePendingGift($iPending), -1, "cadeau deja credite : le filet ne recredite pas")
    $iPending = -1
    _eq(BonusStudentRules_TakePendingGift($iPending), -1, "sans cadeau : rien a crediter")
    Local $sBonusSrc = FileRead(@ScriptDir & "\..\src\BonusStudent.au3")
    Local $iUpd = StringInStr($sBonusSrc, "Func BonusStudent_Update(", 1)
    Local $sUpd = StringMid($sBonusSrc, $iUpd, StringInStr($sBonusSrc, @LF & "EndFunc", 1, 1, $iUpd) - $iUpd)
    _ok($iUpd > 0 And StringInStr($sUpd, "Scene_SetProfItemCount", 1) = 0, "le cadeau n'est plus credite au declenchement de l'entree")
    Local $iShown = StringInStr($sBonusSrc, "Func BonusStudent_CbGiftShown(", 1)
    _ok($iShown > 0 And StringInStr(StringMid($sBonusSrc, $iShown, 300), "BonusStudent_CreditPendingGift()", 1) > 0, "_onGift credite le cadeau")
    _ok(StringInStr(FileRead(@ScriptDir & "\..\src\LateStudent.au3"), "BonusStudent_CreditPendingGift()", 1) > 0, "filet : fin d'entree credite un cadeau pas encore remis")
    _eq(HtmlText_ToColorMarkup("A **B** C", "[0xAFBAC7]", "[0xFFFFFF]"), "[0xAFBAC7]A [0xFFFFFF]B[0xAFBAC7] C", "gras de l'original en blanc")
    _eq(HtmlText_ToColorMarkup("A<br/>B <font color='0x439ECB'>x</font>.", "[0xAFBAC7]", "[0xFFFFFF]"), _
            "[0xAFBAC7]A" & @LF & "B [0x439ECB]x[0xAFBAC7].", "saut de ligne et couleur de l'original")
    ; Lignes d'une seule couleur (ChronoTip de l'original, issue #1321).
    Local $aTipLines = HtmlText_ToColoredLines("<font color='0x439ECB'>Prochain cours :</font><br/>à partir de 14:35.", 0xFFFFFFFF)
    _eq(UBound($aTipLines), 2, "ChronoTip : deux lignes")
    _eq($aTipLines[0][0], 0xFF439ECB, "ChronoTip : titre dans la couleur de l'original")
    _eq($aTipLines[0][1], "Prochain cours :", "ChronoTip : balises du titre retirees")
    _eq($aTipLines[1][0], 0xFFFFFFFF, "ChronoTip : corps dans la couleur par defaut")
    _eq($aTipLines[1][1], "à partir de 14:35.", "ChronoTip : corps intact")
    $aTipLines = HtmlText_ToColoredLines("A <font color='0x439ECB'>x</font> B", 0xFFFFFFFF)
    _eq(UBound($aTipLines), 1, "texte sans saut de ligne : une ligne")
    _eq($aTipLines[0][0], 0xFFFFFFFF, "couleur partielle : ligne dans la couleur par defaut")
    _eq($aTipLines[0][1], "A x B", "couleur partielle : balises retirees")

    ; --- 4 bis. Apparence d'un eleve envoye (isSpecial de l'original) ---------
    _eq(BonusStudentRules_PickSpecialHair(False, 0), 14, "garcon : premiere coiffure reservee 14")
    _eq(BonusStudentRules_PickSpecialHair(False, 0.9999), 21, "garcon : derniere coiffure reservee 21")
    _eq(BonusStudentRules_PickSpecialHair(True, 0.9999), 23, "fille : derniere coiffure reservee 23")
    _eq(BonusStudentRules_PickSpecialHairColor(0), 0xAB0C0C, "premiere couleur vive")
    _eq(BonusStudentRules_PickSpecialHairColor(0.9999), 0x8ED7D5, "derniere couleur vive")
    _eq($BONUS_HAIR_NORMAL_MAX, 13, "eleves ordinaires : coiffures 0..13")
    _ok(StringInStr(FileRead(@ScriptDir & "\..\src\StudentLook.au3"), "Random(0, $BONUS_HAIR_NORMAL_MAX, 1)") > 0, "la classe ne tire que les coiffures ordinaires (StudentLook_Roll, #1266)")

    ; --- 5. Frise ----------------------------------------------------------------
    _eq(BonusStudentRules_BaseCourses(6, 2), 4, "6 cours dont 2 bonus : 4 d'origine")
    _eq(BonusStudentRules_BaseCourses(1, 2), 1, "au moins un cours d'origine")

    ; --- 6. Cablage --------------------------------------------------------------
    Local $sMig = FileRead(@ScriptDir & "\..\src\SaveMigrations.au3")
    ; Sauvegardes de joueurs supprimees avant cette US : le schema v1 est refait
    ; (pas de migration), son instantane regenere. Les versions suivantes
    ; migrent depuis lui (issue #1431).
    _ok(StringRegExp($sMig, "Global Const \$SAVE_SCHEMA_VERSION = [1-9]"), "sauvegarde en schema v1 ou ulterieur")
    Local $sV1 = FileRead(@ScriptDir & "\fixtures\save_schema_v1.sql")
    _ok(StringInStr($sV1, "mission_bonus_students") > 0, "instantane v1 : table des eleves recus")
    _ok(StringInStr($sV1, "skin_tint") > 0, "instantane v1 : couleur de peau des eleves")
    Local $sUi = FileRead(@ScriptDir & "\..\lang\fr\ui.txt")
    Local $aKeys[8] = ["BonusStudent_Sender1", "BonusStudent_Sender2", "NewStudent", "NewStudentWithGift", _
            "NewStudentAnnounceMale", "NewStudentAnnounceFemale", "T_WelcomeNewStudent", "GiveGift"]
    Local $sMissing = ""
    For $i = 0 To UBound($aKeys) - 1
        If Not StringRegExp($sUi, "(?m)^" & $aKeys[$i] & "=") Then $sMissing &= " " & $aKeys[$i]
    Next
    _eq($sMissing, "", "cles i18n de l'eleve recu presentes")
    _ok(FileExists(@ScriptDir & "\..\" & StringReplace($SCS_SFX_POWER_UP_02, "/", "\")), "son powerUp02 present")
    Local $sHud = FileRead(@ScriptDir & "\..\src\MissionModel.au3")
    _ok(StringInStr($sHud, "Return BonusStudent_GetCount()") > 0, "un tour par cours et par objectif bonus")

    ; Issue #1334 : la classe en cours survit a la salle des profs, les calques
    ; du nouveau venu doivent etre faits dans toutes les scenes.
    Local $sBonus = FileRead(@ScriptDir & "\..\src\BonusStudent.au3")
    Local $iFunc = StringInStr($sBonus, "Func BonusStudent_Receive(", 1)
    Local $sReceive = StringMid($sBonus, $iFunc, StringInStr($sBonus, @LF & "EndFunc", 1, 1, $iFunc) - $iFunc)
    Local $iBuild = StringInStr($sReceive, "Student_BuildTintLayers()", 1)
    Local $iFlags = StringInStr($sReceive, "State_EnsureRuntimeFlagsSized()", 1)
    Local $iSchool = StringInStr($sReceive, "If Scene_IsSchool() Then", 1)
    _ok($iFunc > 0 And $iBuild > 0 And $iFlags > 0 And $iSchool > $iBuild And $iSchool > $iFlags, _
            "eleve recu hors classe : calques et drapeaux refaits avant le test de scene")
EndFunc
