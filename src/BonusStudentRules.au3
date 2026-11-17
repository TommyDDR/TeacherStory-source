#include-once

; Envoi d'eleves : regles pures (issue #1187).
;
; Dans l'original, un ami pouvait vous envoyer un eleve. L'eleve recu remplit un
; des deux emplacements « Objectif bonus » de la mission : un tour de jeu en plus
; a chaque cours, un cours en plus pour finir la mission, et une recompense si
; son objectif est atteint (popup OutUi_BonusObjectivePopupL1). Le jeu n'ayant
; pas de multijoueur, on s'envoie l'eleve a soi-meme : l'envoyer, c'est le
; recevoir aussitot (BonusStudent.au3).
;
; Choix de l'utilisateur, l'original ne les connaissant que cote serveur :
;   - objectif « X/20 pour <prenom> », X tire entre sa note d'arrivee + 2 (au
;     moins 12) et 20 ;
;   - recompense : du budget proportionnel a la difficulte de la classe et un
;     objet de collection peu commun ;
;   - l'objectif principal atteint termine la mission : un objectif bonus pas
;     encore atteint est alors perdu ;
;   - cadeau a l'arrivee (L_StudentGoBack(sid, isNew, withGift), Manager.hx
;     l. 5676) : un consommable de James, une fois sur quatre ;
;   - expediteurs : « TommyDDR » pour le premier eleve recu, « Seleste » pour le
;     second (cles BonusStudent_Sender1 / 2 de ui.txt).
;
; Ce module ne lit aucun etat de jeu : il s'inclut seul depuis tests\
; (tests\test_bonus_student.au3).

; Deux emplacements « Objectif bonus » par mission.
Global Const $BONUS_STUDENT_MAX_SLOTS = 2

; Note visee : au moins la note d'arrivee + 2, jamais moins de 12, au plus 20.
Global Const $BONUS_TARGET_MIN = 12
Global Const $BONUS_TARGET_MAX = 20
Global Const $BONUS_TARGET_MARGIN = 2

; Budget de la recompense, par point de difficulte de la classe (1..4).
Global Const $BONUS_BUDGET_PER_DIFFICULTY = 10
; Rarete de l'objet de collection offert (0 = commun ... 5 = legendaire).
Global Const $BONUS_ITEM_RARITY = 1

; Cadeau a l'arrivee : une chance sur quatre, un des trois consommables de James
; (index du HUD : 0 = boisson, 1 = eponge, 2 = pilule).
Global Const $BONUS_GIFT_CHANCE = 0.25
Global Const $BONUS_GIFT_KINDS = 3

; Bulle d'annonce « Nouvel eleve ! » (Iso.event) : affichee 1200 + 50 ms par
; caractere, puis effacee en 500 ms.
Global Const $BONUS_EVENT_BASE_MS = 1700
Global Const $BONUS_EVENT_MS_PER_CHAR = 50

; Etat d'un objectif bonus.
Global Enum $BONUS_STATUS_ACTIVE = 0, $BONUS_STATUS_REACHED, $BONUS_STATUS_FAILED

; Borne basse de la note visee pour une note d'arrivee donnee.
Func BonusStudentRules_TargetMin($fArrivalGrade)
    Local $iMin = Ceiling(Number($fArrivalGrade) + $BONUS_TARGET_MARGIN)
    If $iMin < $BONUS_TARGET_MIN Then $iMin = $BONUS_TARGET_MIN
    If $iMin > $BONUS_TARGET_MAX Then $iMin = $BONUS_TARGET_MAX
    Return $iMin
EndFunc

; Note visee, tiree uniformement dans [borne basse, 20]. $fRand dans [0, 1[.
Func BonusStudentRules_PickTarget($fArrivalGrade, $fRand)
    Local $iMin = BonusStudentRules_TargetMin($fArrivalGrade)
    Local $iSpan = $BONUS_TARGET_MAX - $iMin + 1
    Local $iPick = $iMin + Int(Number($fRand) * $iSpan)
    If $iPick > $BONUS_TARGET_MAX Then $iPick = $BONUS_TARGET_MAX
    Return $iPick
EndFunc

Func BonusStudentRules_IsReached($fGrade, $iTarget)
    Return (Number($fGrade) >= Int($iTarget))
EndFunc

; Budget gagne quand l'objectif est atteint.
Func BonusStudentRules_BudgetReward($iDifficulty)
    Local $iDiff = Int($iDifficulty)
    If $iDiff < 1 Then $iDiff = 1
    If $iDiff > 4 Then $iDiff = 4
    Return $iDiff * $BONUS_BUDGET_PER_DIFFICULTY
EndFunc

; Cadeau a l'arrivee : index HUD du consommable, -1 sans cadeau. $fChanceRand et
; $fKindRand dans [0, 1[.
Func BonusStudentRules_RollGift($fChanceRand, $fKindRand)
    If Number($fChanceRand) >= $BONUS_GIFT_CHANCE Then Return -1
    Local $iKind = Int(Number($fKindRand) * $BONUS_GIFT_KINDS)
    If $iKind >= $BONUS_GIFT_KINDS Then $iKind = $BONUS_GIFT_KINDS - 1
    Return $iKind
EndFunc

; Cle i18n du nom de l'expediteur de l'eleve d'un emplacement (0 ou 1).
Func BonusStudentRules_SenderKey($iSlot)
    Return "BonusStudent_Sender" & (Int($iSlot) + 1)
EndFunc

; Eleve envoye par un autre joueur (iso/Student.hx, isSpecial() = data.fromUser !=
; null) : une coiffure reservee (images 14..21 d'un garcon, 14..23 d'une fille,
; au lieu de 0..13) et une couleur de cheveux vive (HAIR_COLORS_SPECIAL).
Global Const $BONUS_HAIR_NORMAL_MAX = 13
Global Const $BONUS_HAIR_SPECIAL_MIN = 14
Global Const $BONUS_HAIR_SPECIAL_MAX_MALE = 21
Global Const $BONUS_HAIR_SPECIAL_MAX_FEMALE = 23
Global Const $BONUS_HAIR_COLORS_SPECIAL[12] = [0xAB0C0C, 0x9BC223, 0x1ECEBC, 0xB194EF, 0x3FD68E, 0xE232D0, _
        0xB923F1, 0x5992FB, 0xBEE34F, 0x4268FF, 0xDDACDD, 0x8ED7D5]

; Coiffure reservee : $fRand dans [0, 1[.
Func BonusStudentRules_PickSpecialHair($bFemale, $fRand)
    Local $iMax = $bFemale ? $BONUS_HAIR_SPECIAL_MAX_FEMALE : $BONUS_HAIR_SPECIAL_MAX_MALE
    Local $iSpan = $iMax - $BONUS_HAIR_SPECIAL_MIN + 1
    Local $iPick = $BONUS_HAIR_SPECIAL_MIN + Int(Number($fRand) * $iSpan)
    If $iPick > $iMax Then $iPick = $iMax
    Return $iPick
EndFunc

; Couleur de cheveux vive (RGB) : $fRand dans [0, 1[.
Func BonusStudentRules_PickSpecialHairColor($fRand)
    Local $iIndex = Int(Number($fRand) * UBound($BONUS_HAIR_COLORS_SPECIAL))
    If $iIndex >= UBound($BONUS_HAIR_COLORS_SPECIAL) Then $iIndex = UBound($BONUS_HAIR_COLORS_SPECIAL) - 1
    Return $BONUS_HAIR_COLORS_SPECIAL[$iIndex]
EndFunc

; Sexe de l'eleve d'un emplacement : il porte le prenom de son expediteur, absent
; de la table des prenoms. TommyDDR est un garcon, Seleste une fille.
Func BonusStudentRules_SenderIsFemale($iSlot)
    Return (Int($iSlot) = 1)
EndFunc

; Cle i18n de l'annonce « Nouvel eleve ! » selon le sexe (1 = fille).
Func BonusStudentRules_AnnounceKey($bFemale)
    Return $bFemale ? "NewStudentAnnounceFemale" : "NewStudentAnnounceMale"
EndFunc

; Cle i18n du message d'arrivee, avec ou sans cadeau.
Func BonusStudentRules_MessageKey($iGift)
    Return (Int($iGift) >= 0) ? "NewStudentWithGift" : "NewStudent"
EndFunc

; Nombre de cours de la mission avant tout objectif bonus.
Func BonusStudentRules_BaseCourses($iMaxRounds, $iBonusCount)
    Local $iBase = Int($iMaxRounds) - Int($iBonusCount)
    If $iBase < 1 Then $iBase = 1
    Return $iBase
EndFunc

; Le texte de message de l'original est en HTML (« <br/> », « <font color=...> »)
; et met le prenom en gras (« ** ») : on le traduit dans le markup couleur du jeu
; ([0xRRGGBB] + sauts de ligne). Le gras de l'original est blanc sur fond gris.
Func BonusStudentRules_HtmlToMarkup($sHtml, $sNormal = "[0xAFBAC7]", $sBold = "[0xFFFFFF]")
    Local $s = StringRegExpReplace(String($sHtml), "(?i)<br\s*/?>", @LF)
    $s = StringRegExpReplace($s, "(?i)<font color='0x([0-9A-Fa-f]{6})'>(.*?)</font>", "[0x$1]$2" & $sNormal)
    Local $aParts = StringSplit($s, "**", 1)
    Local $sOut = $sNormal
    For $i = 1 To $aParts[0]
        If Mod($i, 2) = 0 Then
            $sOut &= $sBold & $aParts[$i] & $sNormal
        Else
            $sOut &= $aParts[$i]
        EndIf
    Next
    Return $sOut
EndFunc
