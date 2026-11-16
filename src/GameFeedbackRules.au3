#include-once
#include "SfxVariants.au3"

; Regles pures des retours de jeu (issue #1137).
;
; POURQUOI UN MODULE A PART : les retours de jeu (GameFeedback.au3) rejouent les
; cm.create de playLog (docs/client/src/Manager.hx, l. 4970) et de doneAnim
; (l. 4622). Leurs CHOIX -- quel texte, quelle couleur, quel son, combien de temps
; -- ne lisent aucun etat de jeu : ils vivent ici, incluables seuls depuis tests\,
; comme SfxVariants.au3 et TapScatter.au3. Le moteur et les partitions, eux,
; touchent aux eleves et a James.

;--- Nature d'un coup -------------------------------------------------------

; HitType de l'original : un coup ordinaire, un coup resiste (« Resiste »), un
; coup critique (texte suivi de « !! » sur James, mot « Critique » sur un eleve).
Global Enum $GFB_HIT_NORMAL = 0, $GFB_HIT_RESIST, $GFB_HIT_CRITIC

;--- Couleurs de Const.hx ---------------------------------------------------

Global Const $GFB_RGB_BASE_TXT = 0xD9DDEA   ; Const.BASE_TXT_COLOR
Global Const $GFB_RGB_ATK_TXT = 0xFF6000    ; Const.ATK_TXT_COLOR
Global Const $GFB_RGB_DMG_TXT = 0xEE1111    ; Const.DMG_TXT_COLOR
Global Const $GFB_RGB_HEAL_TXT = 0xE32857   ; Const.HEAL_TXT_COLOR

; fx.teint(s, 0xAC1313, 0.5, 1000) d'un eleve qui s'enerve (l. 5528).
Global Const $GFB_RGB_ANGRY_TEINT = 0xAC1313

;--- Durees -----------------------------------------------------------------

; L_StudentHit (l. 6004) : 350 ms quand la vie ou l'ennui bouge, 150 ms sinon.
Global Const $GFB_STUDENT_HIT_HOLD_MS = 350
Global Const $GFB_STUDENT_HIT_IDLE_MS = 150

; setTime (l. 4874) : le sable coule pendant 800 ms ; ses grains partent a 25 %
; de l'animation quand du temps est perdu, a 80 % quand il en est rendu.
Global Const $GFB_SAND_ANIM_MS = 800

;--- Reperes ----------------------------------------------------------------

; L_TeacherHeal (l. 5027) : James assis sur le canape decale l'eclat de 15 px.
Global Const $GFB_HEAL_SOFA_DX = -15

; setLife (l. 4904) : quatre gerbes de shineMC (10 points chacune), a x - 10 + i x 7,
; jaunes a la perte, blanches au gain.
Global Const $GFB_GAUGE_SHINE_BURSTS = 4
Global Const $GFB_GAUGE_SHINE_FIRST_DX = -10
Global Const $GFB_GAUGE_SHINE_STEP_DX = 7
Global Const $GFB_GAUGE_SHINE_COUNT = 10

; Etats que L_AddState / L_RemoveState mettent en scene et que main.au3 ne nomme
; pas encore.
Global Const $GFB_ETAT_SULK = 8         ; « Boude »
Global Const $GFB_ETAT_INVISIBLE = 9    ; « Invisible »

; Atk_Ps_6 de l'original, « Odeur deplaisante » chez nous : un eleve qu'elle
; touche est teinte de vert par la partition de l'attaque (issue #1136), il ne
; clignote pas (l. 5987).
Global Const $GFB_SMELL_ATTACK_ID = 52

;--- Sons -------------------------------------------------------------------

Global Const $GFB_SFX_BIG_HIT = "assets/sounds/sfx/61__SFX_bigHit03.wav"
Global Const $GFB_SFX_HEAL01 = "assets/sounds/sfx/69__SFX_heal01.wav"
Global Const $GFB_SFX_HEAL02 = "assets/sounds/sfx/104__SFX_heal02.wav"
Global Const $GFB_SFX_FLUX = "assets/sounds/sfx/52__SFX_flux01.wav"
Global Const $GFB_SFX_XP = "assets/sounds/sfx/37__SFX_xp.wav"
Global Const $GFB_SFX_LEVEL_UP = "assets/sounds/sfx/92__SFX_levelUp.wav"
Global Const $GFB_SFX_BUFF = "assets/sounds/sfx/94__SFX_buff.wav"
Global Const $GFB_SFX_DEBUFF02 = "assets/sounds/sfx/46__SFX_debuff02.wav"
Global Const $GFB_SFX_DEBUFF03 = "assets/sounds/sfx/73__SFX_debuff03.wav"
Global Const $GFB_SFX_LAUGH02 = "assets/sounds/sfx/55__SFX_laugh02.wav"
Global Const $GFB_SFX_LAUGH03 = "assets/sounds/sfx/75__SFX_laugh03.wav"
Global Const $GFB_SFX_POWER_UP05 = "assets/sounds/sfx/86__SFX_powerUp05.wav"
Global Const $GFB_SFX_TEACHER_ATTACK02 = "assets/sounds/sfx/67__SFX_teacherAttack02.wav"

; Volumes de l'original.
Global Const $GFB_VOL_BIG_HIT = 0.5
Global Const $GFB_VOL_HEAL01 = 0.4
Global Const $GFB_VOL_FLUX_XP = 0.2
Global Const $GFB_VOL_FLUX_REQUEST = 0.4
Global Const $GFB_VOL_BUFF = 0.8
Global Const $GFB_VOL_DEBUFF02 = 0.5
Global Const $GFB_VOL_LAUGH = 0.5
Global Const $GFB_VOL_POWER_UP05 = 0.3

;--- Regles -----------------------------------------------------------------

; addSign (l. 4588) : « +n » pour un nombre positif, le nombre tel quel sinon.
Func GameFeedbackRules_AddSign($n)
    If $n > 0 Then Return "+" & $n
    Return String($n)
EndFunc

; Texte du pop de James touche (l. 5000) : « -n », « Resiste » pour un coup
; resiste ($sResistText, le texte deja traduit), « -n!! » pour un critique.
Func GameFeedbackRules_TeacherHitText($iDamage, $iType, $sResistText)
    If $iType = $GFB_HIT_RESIST Then Return $sResistText
    Local $sText = GameFeedbackRules_AddSign(-Int($iDamage))
    If $iType = $GFB_HIT_CRITIC Then $sText &= "!!"
    Return $sText
EndFunc

; Couleur de ce pop : rouge quand le coup porte, gris sinon (l. 5006 et 5021).
Func GameFeedbackRules_TeacherHitRgb($iDamage)
    Return (Int($iDamage) > 0) ? $GFB_RGB_DMG_TXT : $GFB_RGB_BASE_TXT
EndFunc

; James reagit-il au coup (saut, surprise, clignotement, pose touche) ? Seulement
; si le coup porte et que l'attaque ne l'a pas deja mis en scene (le cd « hitSkip »
; de l'original, l'eclair chez nous).
Func GameFeedbackRules_TeacherHitReacts($iDamage, $bAttackStagesHit)
    Return (Int($iDamage) > 0 And Not $bAttackStagesHit)
EndFunc

; Mot d'un eleve touche (l. 6000) : cle i18n, "" pour un coup ordinaire.
Func GameFeedbackRules_StudentHitWordKey($iType)
    Switch $iType
        Case $GFB_HIT_RESIST
            Return "Resist"
        Case $GFB_HIT_CRITIC
            Return "Critic"
    EndSwitch
    Return ""
EndFunc

; Attente de la partition d'un eleve touche.
Func GameFeedbackRules_StudentHitHoldMs($iLifeLoss, $iBoredomLoss)
    If Int($iLifeLoss) <> 0 Or Int($iBoredomLoss) <> 0 Then Return $GFB_STUDENT_HIT_HOLD_MS
    Return $GFB_STUDENT_HIT_IDLE_MS
EndFunc

; L'eleve touche clignote-t-il ? L'original ne le fait que pour un coup venu d'une
; ACTION D'ELEVE (« if( from!=null ) »), et pas pour « Odeur deplaisante », qui le
; teinte a la place. $iAttackId = -1 : coup de James ou d'un effet du jeu.
Func GameFeedbackRules_StudentHitBlinks($iAttackId)
    If Int($iAttackId) < 0 Then Return False
    Return (Int($iAttackId) <> $GFB_SMELL_ATTACK_ID)
EndFunc

; Son d'un ennui qui change (L_SetBoredom, l. 6058) : un coup d'eleve au hasard
; quand il baisse, debuff03 quand il monte, rien s'il ne bouge pas.
Func GameFeedbackRules_BoredomSfx($iOld, $iNew)
    If Int($iNew) < Int($iOld) Then Return $SFX_FAMILY_STUDENT_HIT
    If Int($iNew) > Int($iOld) Then Return $GFB_SFX_DEBUFF03
    Return ""
EndFunc

; Son d'un etat pose (l. 5546) : buff a 0.8 pour un etat que James peut nettoyer
; (cleanable > 0, nos etats de type positif), debuff02 a 0.5 sinon.
Func GameFeedbackRules_StateSfx($bBuff)
    Return $bBuff ? $GFB_SFX_BUFF : $GFB_SFX_DEBUFF02
EndFunc

Func GameFeedbackRules_StateSfxVolume($bBuff)
    Return $bBuff ? $GFB_VOL_BUFF : $GFB_VOL_DEBUFF02
EndFunc

; Decalage de l'eclat et du « +n » d'un soin de James.
Func GameFeedbackRules_HealDx($bOnSofa)
    Return $bOnSofa ? $GFB_HEAL_SOFA_DX : 0
EndFunc

; Delai des grains de sable du sablier apres le changement de temps.
Func GameFeedbackRules_SandDelayMs($bLoss)
    Return Int($GFB_SAND_ANIM_MS * ($bLoss ? 0.25 : 0.8))
EndFunc

; Ecart horizontal de la $iBurst-ieme gerbe d'etincelles de la jauge.
Func GameFeedbackRules_GaugeShineDx($iBurst)
    Return $GFB_GAUGE_SHINE_FIRST_DX + Int($iBurst) * $GFB_GAUGE_SHINE_STEP_DX
EndFunc

; Le « -n » de self-control perdu (L_SelfControl, l. 5894) : hors de la classe
; seulement. En classe, un coup passe par L_TeacherHit, un cout par la seule jauge.
Func GameFeedbackRules_ShowsSelfControlPop($iDelta, $bInClass)
    Return (Int($iDelta) < 0 And Not $bInClass)
EndFunc
