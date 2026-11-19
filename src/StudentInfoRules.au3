#include-once
#include "SkillScoreUnits.au3"
#include "HtmlTextMarkup.au3"
#include "Localization.au3"

; ============================================================================
; Carte de survol et detail d'un eleve : choix purs (issue #1315)
; ----------------------------------------------------------------------------
; showStudentTip et showStudentDetails de l'original (Manager.hx l. 3191-3428),
; message(html, corner) (l. 3081) et LifeJauge.hx. Sans dependance au jeu hors
; textes (tests/test_student_info_rules.au3) : le rendu vit dans StudentInfo.au3.
;
; Ecart voulu : une action de chouchou pas encore debloquee s'affiche
; « Action inconnue » dans la carte de survol (l'original n'y mettait rien).
; ============================================================================

; --- Carte de survol (showStudentTip) ----------------------------------------
; Repere du wrapper de l'original : w = 250, mw = 36, h = 65 (+5 au-dela de deux
; etats). Le wrapper est aplati par Lib.flatten, dont les bornes partent du
; medaillon (x = mw - 3 - 23 x 2 = -13) et de son haut (y = -3) : pose en (5, 5),
; le wrapper tombe a l'ecran en (5 + 13, 5 + 3). Le flou (tip.x + 7, largeur
; tip.width - 7) s'arrete pile sur le bord droit du fond, ce qui confirme ces
; bornes.
Global Const $SINFO_TIP_W = 250
Global Const $SINFO_TIP_MW = 36
Global Const $SINFO_TIP_H = 65
Global Const $SINFO_TIP_H_MANY_STATES = 5
Global Const $SINFO_TIP_ORIGIN_X = 18
Global Const $SINFO_TIP_ORIGIN_Y = 8
; Position du sprite aplati (studentTip.x / .y) et largeur de ses bornes.
Global Const $SINFO_TIP_SPRITE_X = 5
Global Const $SINFO_TIP_SPRITE_Y = 5
Global Const $SINFO_TIP_SPRITE_W = 268
; Fond : drawRoundRect(-5, -2, w + 10, h + 4, 5, 5) ; bande : (-5, h - 10, w + 10, 12).
Global Const $SINFO_TIP_BG_DX = -5
Global Const $SINFO_TIP_BG_DY = -2
Global Const $SINFO_TIP_BAND_H = 12
Global Const $SINFO_TIP_ROUND = 5
; Champs de texte de l'original : marge interne (gutter) de 2 px du TextField.
Global Const $SINFO_TF_GUTTER = 2
; Jauge (LifeJauge non compacte) : (mw + 2, 19), une icone tous les 13 px.
Global Const $SINFO_TIP_GAUGE_DX = 2
Global Const $SINFO_TIP_GAUGE_Y = 19
Global Const $SINFO_GAUGE_SPACING = 13
; Etats : (mw, 30), largeur w - mw.
Global Const $SINFO_TIP_STATES_Y = 30
; Texte d'aide « Clic-droit » : (17, h - 12) ; action de chouchou en (w - largeur, h - 12).
Global Const $SINFO_TIP_HINT_X = 17
Global Const $SINFO_TIP_BOTTOM_DY = 12
; Icone souris : setCenter(0, 0.5) en (tip.x + 13, tip.y + h - 5).
Global Const $SINFO_TIP_MOUSE_DX = 13
Global Const $SINFO_TIP_MOUSE_DY = 5
; Flou d'arriere-plan : (tip.x + 7, tip.y), largeur tip.width - 7, hauteur h + 4.
Global Const $SINFO_TIP_BLUR_DX = 7
Global Const $SINFO_TIP_BLUR_ALPHA = 0.9
; Montee a l'apparition : studentTip.y += 5 puis retour en 200 ms.
Global Const $SINFO_TIP_RISE_PX = 5
Global Const $SINFO_TIP_APPEAR_MS = 200
Global Const $SINFO_TIP_MOUSE_APPEAR_MS = 500
Global Const $SINFO_HIDE_MS = 200

; --- Detail (showStudentDetails + message(html, true)) ------------------------
; SuperText big 16, largeur 300, marge 15 ; fond noir a 80 % ajuste au texte
; (largeur et hauteur du texte + 5, plus deux marges), en y = 10.
Global Const $SINFO_DETAIL_PAD = 15
Global Const $SINFO_DETAIL_TEXT_W = 300
Global Const $SINFO_DETAIL_TEXT_EXTRA = 5
Global Const $SINFO_DETAIL_Y = 10
Global Const $SINFO_DETAIL_MASK_MS = 500
Global Const $SINFO_DETAIL_SLIDE_MS = 250

; Couleurs des textes de showStudentDetails et de message().
Global Const $SINFO_MARKUP_NORMAL = "[0xAFBAC7]"
Global Const $SINFO_MARKUP_WHITE = "[0xFFFFFF]"
Global Const $SINFO_MARKUP_NAME = "[0x59ACFF]"
Global Const $SINFO_MARKUP_NOTE = "[0x395C91]"
Global Const $SINFO_MARKUP_DONE = "[0xC9E041]"
Global Const $SINFO_MARKUP_SEPARATOR = "[0x475463]"
Global Const $SINFO_MARKUP_PET_NAME = "[0xF88614]"
Global Const $SINFO_MARKUP_PET_DESC = "[0xDE4F0A]"
Global Const $SINFO_MARKUP_PET_UNKNOWN_NAME = "[0x8F9EAF]"
Global Const $SINFO_MARKUP_PET_UNKNOWN_DESC = "[0x617287]"
Global Const $SINFO_SEPARATOR_TEXT = "---------------------------------------------------------"

; Lignes du detail : taille de police (16 ou 32), markup couleur, etiquette (sert
; aux clics de debug F1 : "name", "grade", "character", "life", "boredom",
; "state:<id>", "pet" ; "" sinon).
Global Enum $SINFO_LINE_SIZE = 0, $SINFO_LINE_MARKUP, $SINFO_LINE_TAG, $SINFO_LINE_COLS
Global Const $SINFO_SIZE_NORMAL = 16
Global Const $SINFO_SIZE_TITLE = 32

; Etats passes au detail et a la carte : [n][4] = id, nom, description, cleanable.
Global Enum $SINFO_STATE_ID = 0, $SINFO_STATE_NAME, $SINFO_STATE_DESC, $SINFO_STATE_CLEANABLE, $SINFO_STATE_COLS

; Action de chouchou : aucune, connue, pas encore debloquee.
Global Const $SINFO_PET_NONE = 0
Global Const $SINFO_PET_KNOWN = 1
Global Const $SINFO_PET_UNKNOWN = 2

; --- Etats ------------------------------------------------------------------

; getStateColor : vert si l'etat se nettoie en bien, rouge en mal, orange sinon.
Func StudentInfoRules_StateColorRgb($iCleanable)
    If $iCleanable > 0 Then Return 0xBFFE01
    If $iCleanable < 0 Then Return 0xFF5340
    Return 0xFFC140
EndFunc

Func StudentInfoRules_StateColorMarkup($iCleanable)
    Return "[0x" & Hex(StudentInfoRules_StateColorRgb($iCleanable), 6) & "]"
EndFunc

; Icone devant le nom de l'etat : « buff » si cleanable > 0, « debuff » sinon
; (un etat neutre porte donc la fleche rouge).
Func StudentInfoRules_StateIconToken($iCleanable)
    Return ($iCleanable > 0) ? "{buff}" : "{debuff}"
EndFunc

; --- Carte de survol --------------------------------------------------------

Func StudentInfoRules_TipHeight($iStateCount)
    Return $SINFO_TIP_H + (($iStateCount > 2) ? $SINFO_TIP_H_MANY_STATES : 0)
EndFunc

; Police des etats : FBig jusqu'a deux etats, FSmall au-dela.
Func StudentInfoRules_TipStatesUseSmallFont($iStateCount)
    Return ($iStateCount > 2)
EndFunc

; Noms des etats colores separes par « , » dans la couleur du champ (blanc).
Func StudentInfoRules_TipStatesMarkup(ByRef $aStates)
    Local $sOut = ""
    For $i = 0 To UBound($aStates) - 1
        If $i > 0 Then $sOut &= $SINFO_MARKUP_WHITE & ", "
        $sOut &= StudentInfoRules_StateColorMarkup($aStates[$i][$SINFO_STATE_CLEANABLE]) & $aStates[$i][$SINFO_STATE_NAME]
    Next
    Return $sOut
EndFunc

; LifeJauge.update : la jauge est ecrasee horizontalement quand ses icones
; depassent maxWidth (w - mw).
Func StudentInfoRules_GaugeScaleX($iLife, $iBoredom, $fMaxWidth)
    If $iLife < 0 Then $iLife = 0
    If $iBoredom < 0 Then $iBoredom = 0
    Local $fWidth = ($iLife + $iBoredom) * $SINFO_GAUGE_SPACING
    If $fWidth <= $fMaxWidth Or $fWidth <= 0 Then Return 1
    Return $fMaxWidth / $fWidth
EndFunc

; --- Detail -----------------------------------------------------------------

; Lignes de showStudentDetails, dans l'ordre. $bInClass : at(Class) (betise,
; ennui et texte « progresse » n'existent qu'en classe) ; $bDone : isDone()
; (betise a zero) ; $aStates dans l'ordre de pose.
Func StudentInfoRules_BuildDetailLines($sFirstName, $sRank, $sCharacter, $bInClass, $bDone, $bMale, $iLife, $iBoredom, _
        ByRef $aStates, $iPetMode, $sPetName, $sPetDesc)
    Local $aLines[0][$SINFO_LINE_COLS]

    StudentInfoRules__Add($aLines, $SINFO_SIZE_TITLE, $SINFO_MARKUP_NAME & $sFirstName, "name")
    StudentInfoRules__Add($aLines, $SINFO_SIZE_NORMAL, $SINFO_MARKUP_NOTE & L10n_Get("DetailsNote", __L10n_P("rank", $sRank)), "grade")
    StudentInfoRules__Add($aLines, $SINFO_SIZE_NORMAL, "", "")
    StudentInfoRules__Add($aLines, $SINFO_SIZE_NORMAL, StudentInfoRules__Html(L10n_Get("DetailsPersonality", __L10n_P("list", $sCharacter))), "character")

    If $bInClass Then
        If $bDone Then
            StudentInfoRules__Add($aLines, $SINFO_SIZE_NORMAL, "", "")
            StudentInfoRules__Add($aLines, $SINFO_SIZE_NORMAL, _
                    $SINFO_MARKUP_DONE & L10n_Get($bMale ? "DetailsDoneMale" : "DetailsDoneFemale"), "life")
        Else
            StudentInfoRules__Add($aLines, $SINFO_SIZE_NORMAL, StudentInfoRules__Html(L10n_Get("DetailsLife", __L10n_P("life", $iLife))), "life")
            If $iBoredom > 0 Then
                StudentInfoRules__Add($aLines, $SINFO_SIZE_NORMAL, StudentInfoRules__Html(L10n_Get("DetailsBoredom", __L10n_P("bore", $iBoredom))), "boredom")
            Else
                StudentInfoRules__Add($aLines, $SINFO_SIZE_NORMAL, StudentInfoRules__Html(L10n_Get("DetailsBoredomNone")), "boredom")
            EndIf
        EndIf
        StudentInfoRules__Add($aLines, $SINFO_SIZE_NORMAL, "", "")
    EndIf

    If Not $bDone And UBound($aStates) > 0 Then
        For $i = 0 To UBound($aStates) - 1
            StudentInfoRules__Add($aLines, $SINFO_SIZE_NORMAL, StudentInfoRules_DetailStateMarkup($aStates, $i), _
                    "state:" & Int($aStates[$i][$SINFO_STATE_ID]))
        Next
        StudentInfoRules__Add($aLines, $SINFO_SIZE_NORMAL, "", "")
    EndIf

    StudentInfoRules__Add($aLines, $SINFO_SIZE_NORMAL, $SINFO_MARKUP_SEPARATOR & $SINFO_SEPARATOR_TEXT, "")
    StudentInfoRules__Add($aLines, $SINFO_SIZE_NORMAL, "", "")

    If $iPetMode <> $SINFO_PET_NONE Then
        Local $bKnown = ($iPetMode = $SINFO_PET_KNOWN)
        StudentInfoRules__Add($aLines, $SINFO_SIZE_TITLE, ($bKnown ? $SINFO_MARKUP_PET_NAME : $SINFO_MARKUP_PET_UNKNOWN_NAME) & $sPetName, "pet")
        StudentInfoRules__Add($aLines, $SINFO_SIZE_NORMAL, "", "")
        Local $sDescColor = ($bKnown ? $SINFO_MARKUP_PET_DESC : $SINFO_MARKUP_PET_UNKNOWN_DESC)
        StudentInfoRules__Add($aLines, $SINFO_SIZE_NORMAL, HtmlText_ToColorMarkup($sPetDesc, $sDescColor, $SINFO_MARKUP_WHITE), "")
    EndIf
    Return $aLines
EndFunc

; « {buff|debuff} Nom : description » : nom dans la couleur de l'etat, « : »
; dans la couleur du texte, description en blanc.
Func StudentInfoRules_DetailStateMarkup(ByRef $aStates, $i)
    Local $iCleanable = $aStates[$i][$SINFO_STATE_CLEANABLE]
    Return StudentInfoRules_StateColorMarkup($iCleanable) & StudentInfoRules_StateIconToken($iCleanable) & " " & _
            $aStates[$i][$SINFO_STATE_NAME] & $SINFO_MARKUP_NORMAL & " : " & _
            HtmlText_ToColorMarkup($aStates[$i][$SINFO_STATE_DESC], $SINFO_MARKUP_WHITE, $SINFO_MARKUP_WHITE)
EndFunc

; Taille du fond de message() pour un texte de $iTextW x $iTextH.
Func StudentInfoRules_DetailPanelW($iTextW)
    Return $iTextW + $SINFO_DETAIL_TEXT_EXTRA + 2 * $SINFO_DETAIL_PAD
EndFunc

Func StudentInfoRules_DetailPanelH($iTextH)
    Return $iTextH + $SINFO_DETAIL_TEXT_EXTRA + 2 * $SINFO_DETAIL_PAD
EndFunc

; --- Animations (tweens de l'original) --------------------------------------

; TEase de Tweenie : bezier(0, 0, 1, 1).
Func StudentInfoRules_Ease($fT)
    Return SkillScoreUnits_Bezier($fT, 0, 0, 1, 1)
EndFunc

; Carte : alpha 0 -> 1 en 200 ms (TEaseOut).
Func StudentInfoRules_TipAlpha($fMs)
    Return SkillScoreUnits_EaseOut($fMs / $SINFO_TIP_APPEAR_MS)
EndFunc

; Carte : decalage vertical, 5 px -> 0 en 200 ms (TEaseOut).
Func StudentInfoRules_TipRisePx($fMs)
    Return Round($SINFO_TIP_RISE_PX * (1 - SkillScoreUnits_EaseOut($fMs / $SINFO_TIP_APPEAR_MS)))
EndFunc

; Flou : alpha 0 -> 0.9 en 200 ms (TEase).
Func StudentInfoRules_TipBlurAlpha($fMs)
    Return $SINFO_TIP_BLUR_ALPHA * StudentInfoRules_Ease($fMs / $SINFO_TIP_APPEAR_MS)
EndFunc

; Icone souris : alpha 0 -> 1 en 500 ms (TEase, le type par defaut).
Func StudentInfoRules_TipMouseAlpha($fMs)
    Return StudentInfoRules_Ease($fMs / $SINFO_TIP_MOUSE_APPEAR_MS)
EndFunc

; Disparition (carte, flou, detail) : alpha courant -> 0 en 200 ms (TEaseOut).
Func StudentInfoRules_FadeOutAlpha($fFromAlpha, $fMs)
    Return $fFromAlpha * (1 - SkillScoreUnits_EaseOut($fMs / $SINFO_HIDE_MS))
EndFunc

Func StudentInfoRules_IsFadeOutDone($fMs)
    Return ($fMs >= $SINFO_HIDE_MS)
EndFunc

; Voile du detail : alpha 0 -> 1 en 500 ms (TBurnIn).
Func StudentInfoRules_DetailMaskAlpha($fMs)
    Return SkillScoreUnits_BurnIn($fMs / $SINFO_DETAIL_MASK_MS)
EndFunc

; Panneau du detail : x = -largeur -> 0 en 250 ms (TBurnIn).
Func StudentInfoRules_DetailSlideX($iPanelW, $fMs)
    Return Round(-$iPanelW * (1 - SkillScoreUnits_BurnIn($fMs / $SINFO_DETAIL_SLIDE_MS)))
EndFunc

; --- Interne ----------------------------------------------------------------

Func StudentInfoRules__Html($sHtml)
    Return HtmlText_ToColorMarkup($sHtml, $SINFO_MARKUP_NORMAL, $SINFO_MARKUP_WHITE)
EndFunc

Func StudentInfoRules__Add(ByRef $aLines, $iSize, $sMarkup, $sTag)
    Local $n = UBound($aLines)
    ReDim $aLines[$n + 1][$SINFO_LINE_COLS]
    $aLines[$n][$SINFO_LINE_SIZE] = $iSize
    $aLines[$n][$SINFO_LINE_MARKUP] = $sMarkup
    $aLines[$n][$SINFO_LINE_TAG] = $sTag
EndFunc
