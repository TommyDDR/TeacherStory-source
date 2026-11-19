#include-once
#include "..\src\StudentInfoRules.au3"
#include "_assert.au3"

; Carte de survol et detail d'un eleve (issue #1315) : showStudentTip et
; showStudentDetails de l'original.
Func Test_StudentInfoRules()
    _Test_Section("StudentInfoRules")
    L10n_Init("fr")

    ; --- Textes HTML en markup --------------------------------------------------
    _eq(HtmlText_ToColorMarkup('Bêtise : <font color="#ED3D3D">3 {life2}</font>', "[0xAFBAC7]", "[0xFFFFFF]"), _
            "[0xAFBAC7]Bêtise : [0xED3D3D]3 {life2}[0xAFBAC7]", "html : font color=""#RRGGBB"" de textes.json")

    ; --- Etats ------------------------------------------------------------------
    _eq(Hex(StudentInfoRules_StateColorRgb(1), 6), "BFFE01", "etat positif : vert")
    _eq(Hex(StudentInfoRules_StateColorRgb(-1), 6), "FF5340", "etat critique : rouge")
    _eq(Hex(StudentInfoRules_StateColorRgb(0), 6), "FFC140", "etat neutre : orange")
    _eq(StudentInfoRules_StateIconToken(1), "{buff}", "icone buff si cleanable > 0")
    _eq(StudentInfoRules_StateIconToken(0), "{debuff}", "etat neutre : icone debuff")
    _eq(StudentInfoRules_StateIconToken(-1), "{debuff}", "etat critique : icone debuff")

    ; --- Carte de survol --------------------------------------------------------
    _eq(StudentInfoRules_TipHeight(0), 65, "carte : 65 px")
    _eq(StudentInfoRules_TipHeight(2), 65, "carte : deux etats, 65 px")
    _eq(StudentInfoRules_TipHeight(3), 70, "carte : +5 px au-dela de deux etats")
    _eq(StudentInfoRules_TipStatesUseSmallFont(2), False, "deux etats : police big")
    _eq(StudentInfoRules_TipStatesUseSmallFont(3), True, "trois etats : police small")

    Local $aStates[3][$SINFO_STATE_COLS] = [[5, "Attentif", "+1 {life}", 1], [7, "Dissipé", "Perte", -1], [9, "Bavard", "Parle", 0]]
    _eq(StudentInfoRules_TipStatesMarkup($aStates), _
            "[0xBFFE01]Attentif[0xFFFFFF], [0xFF5340]Dissipé[0xFFFFFF], [0xFFC140]Bavard", "carte : etats dans l'ordre, separes par une virgule blanche")

    _eq(StudentInfoRules_GaugeScaleX(5, 3, 214), 1, "jauge : 8 icones tiennent")
    _eq(StudentInfoRules_GaugeScaleX(10, 10, 214), 214 / 260, "jauge : 20 icones ecrasees a la largeur")
    _eq(StudentInfoRules_GaugeScaleX(0, 0, 214), 1, "jauge vide")

    ; --- Detail -----------------------------------------------------------------
    Local $aLines = StudentInfoRules_BuildDetailLines("Violette", "7", "Hyperactif", True, False, False, 3, 2, $aStates, _
            $SINFO_PET_KNOWN, "Alzheimer", "Nouveau tirage des actions.")
    _eq(UBound($aLines), 16, "detail en classe : 16 lignes")
    _eq($aLines[0][$SINFO_LINE_SIZE], 32, "prenom en 32")
    _eq($aLines[0][$SINFO_LINE_MARKUP], "[0x59ACFF]Violette", "prenom seul, bleu")
    _eq($aLines[1][$SINFO_LINE_MARKUP], "[0x395C91]Note : 7/20", "note")
    _eq($aLines[2][$SINFO_LINE_MARKUP], "", "ligne vide apres la note")
    _eq($aLines[3][$SINFO_LINE_MARKUP], "[0xAFBAC7]Caractère : [0xAF74BE]Hyperactif[0xAFBAC7]", "caractere")
    _eq($aLines[4][$SINFO_LINE_MARKUP], "[0xAFBAC7]Bêtise : [0xED3D3D]3 {life2}[0xAFBAC7]", "betise")
    _eq($aLines[5][$SINFO_LINE_MARKUP], "[0xAFBAC7]Ennui : [0xC1A79B]2 {boredom}[0xAFBAC7]", "ennui")
    _eq($aLines[6][$SINFO_LINE_MARKUP], "", "ligne vide apres l'ennui")
    _eq($aLines[7][$SINFO_LINE_MARKUP], "[0xBFFE01]{buff} Attentif[0xAFBAC7] : [0xFFFFFF]+1 {life}", "etat : icone, nom colore, deux-points, description blanche")
    _eq($aLines[7][$SINFO_LINE_TAG], "state:5", "etat : etiquette de debug")
    _eq($aLines[8][$SINFO_LINE_MARKUP], "[0xFF5340]{debuff} Dissipé[0xAFBAC7] : [0xFFFFFF]Perte", "etats dans l'ordre de pose")
    _eq($aLines[10][$SINFO_LINE_MARKUP], "", "ligne vide apres les etats")
    _eq($aLines[11][$SINFO_LINE_MARKUP], "[0x475463]" & $SINFO_SEPARATOR_TEXT, "separateur en tirets")
    _eq($aLines[13][$SINFO_LINE_MARKUP], "[0xF88614]Alzheimer", "action de chouchou connue")
    _eq($aLines[13][$SINFO_LINE_SIZE], 32, "titre de l'action en 32")
    _eq($aLines[13][$SINFO_LINE_TAG], "pet", "titre de l'action : etiquette")
    _eq($aLines[15][$SINFO_LINE_MARKUP], "[0xDE4F0A]Nouveau tirage des actions.", "description de l'action")
    Local $bHostile = False
    For $i = 0 To UBound($aLines) - 1
        If StringInStr($aLines[$i][$SINFO_LINE_MARKUP], "Hostile") Then $bHostile = True
    Next
    _eq($bHostile, False, "pas de ligne Hostile")

    ; Sans ennui.
    Local $aNoState[0][$SINFO_STATE_COLS]
    $aLines = StudentInfoRules_BuildDetailLines("Agathe", "13", "Violent", True, False, True, 3, 0, $aNoState, _
            $SINFO_PET_UNKNOWN, "Action inconnue", "Désignez cet élève.")
    _eq($aLines[5][$SINFO_LINE_MARKUP], "[0xAFBAC7]Ennui : [0xC1A79B]--[0xAFBAC7]", "ennui nul : --")
    _eq($aLines[7][$SINFO_LINE_MARKUP], "[0x475463]" & $SINFO_SEPARATOR_TEXT, "aucun etat : separateur juste apres la ligne vide")
    _eq($aLines[9][$SINFO_LINE_MARKUP], "[0x8F9EAF]Action inconnue", "action inconnue : titre gris")
    _eq($aLines[11][$SINFO_LINE_MARKUP], "[0x617287]Désignez cet élève.", "action inconnue : description")

    ; Eleve battu : texte de progression, plus d'etats.
    $aLines = StudentInfoRules_BuildDetailLines("Agathe", "13", "Violent", True, True, False, 0, 2, $aStates, $SINFO_PET_NONE, "", "")
    _eq($aLines[4][$SINFO_LINE_MARKUP], "", "battu : ligne vide")
    _eq($aLines[5][$SINFO_LINE_MARKUP], "[0xC9E041]" & L10n_Get("DetailsDoneFemale"), "battu : texte au feminin")
    _eq($aLines[6][$SINFO_LINE_MARKUP], "", "battu : ligne vide")
    _eq($aLines[7][$SINFO_LINE_MARKUP], "[0x475463]" & $SINFO_SEPARATOR_TEXT, "battu : pas d'etats")
    _eq(UBound($aLines), 9, "sans action de chouchou : pas de bloc")

    ; Hors classe : ni betise ni ennui, les etats restent.
    $aLines = StudentInfoRules_BuildDetailLines("Paul", "12", "Calme", False, False, True, 3, 2, $aStates, $SINFO_PET_NONE, "", "")
    _eq($aLines[4][$SINFO_LINE_TAG], "state:5", "hors classe : les etats suivent le caractere")
    _eq(UBound($aLines), 10, "hors classe : 10 lignes")

    _eq(StudentInfoRules_DetailPanelW(250), 285, "fond : texte + 5 + deux marges de 15")
    _eq(StudentInfoRules_DetailPanelH(100), 135, "fond : hauteur du texte + 5 + 30")

    ; --- Animations -------------------------------------------------------------
    _eq(StudentInfoRules_TipAlpha(0), 0, "carte : invisible au depart")
    _eq(StudentInfoRules_TipAlpha(200), 1, "carte : opaque a 200 ms")
    _eq(StudentInfoRules_TipRisePx(0), 5, "carte : 5 px plus bas au depart")
    _eq(StudentInfoRules_TipRisePx(200), 0, "carte : en place a 200 ms")
    _eq(StudentInfoRules_TipBlurAlpha(200), 0.9, "flou : 0.9 a 200 ms")
    _eq(StudentInfoRules_TipMouseAlpha(250), 0.5, "souris : TEase symetrique, moitie a mi-course")
    _eq(StudentInfoRules_TipMouseAlpha(500), 1, "souris : opaque a 500 ms")
    _eq(StudentInfoRules_FadeOutAlpha(0.8, 0), 0.8, "disparition : part de l'opacite du moment")
    _eq(StudentInfoRules_FadeOutAlpha(1, 200), 0, "disparition : finie a 200 ms")
    _eq(StudentInfoRules_IsFadeOutDone(199), False, "disparition en cours")
    _eq(StudentInfoRules_IsFadeOutDone(200), True, "disparition finie")
    _eq(StudentInfoRules_DetailMaskAlpha(500), 1, "voile : plein a 500 ms")
    _ok(StudentInfoRules_DetailMaskAlpha(100) > 0.4, "voile : TBurnIn, depart rapide")
    _eq(StudentInfoRules_DetailSlideX(300, 0), -300, "detail : hors ecran a gauche au depart")
    _eq(StudentInfoRules_DetailSlideX(300, 250), 0, "detail : en place a 250 ms")
EndFunc
