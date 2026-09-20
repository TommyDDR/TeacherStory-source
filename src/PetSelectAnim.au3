#include-once

; Mise en scene du choix d'un chouchou (US #904).
;
; Comme les autres mises en scene de l'epic, elle passe par le pipeline
; SkillCast : James quitte le tableau, marche jusqu'au node ATTACK et se tourne
; vers l'eleve avant que quoi que ce soit ne parte. Il ne joue aucun geste
; d'attaque -- tout se passe du cote de l'eleve --, comme « Debout là-dedans ! ».
; C'est l'arrivee au node qui applique l'effet (SkillCast_ApplyPending), donc qui
; arme la reaction ci-dessous :
;
;   1. t=0    : l'eleve designe fait un hop sur place et ouvre la bouche, qu'il
;               garde ainsi toute la sequence.
;   2. t=500  : une charge jaune est aspiree vers sa tete (Fx_Charge) pendant
;               qu'un contour jaune d'UN pixel clignote cinq fois autour de lui.
;   3. t=1000 : le rire de l'eleve, 500 ms apres le debut de la charge.
;   4. t=2500 : fin. L'etat Chouchou est pose ici -- son buff sonore et son texte
;               flottant marquent donc la fin de la sequence, pas le clic -- et
;               l'overlay de deblocage (PetUnlockOverlay) tombe dans la meme
;               frame : ouvert plus tot, son assombrissement de toute la zone de
;               jeu masquerait la mise en scene. James ne repart au tableau
;               qu'apres.
;
; La reaction se solde d'elle-meme si la classe disparait sous elle (changement
; de scene, nouveau cours) sans jamais laisser une bouche figee derriere elle --
; mais l'overlay, lui, n'est ouvert que par le chemin normal.

;--- Constantes -------------------------------------------------------------

; Hop de l'eleve designe : hauteur en px monde et duree d'un aller-retour
; complet (courbe sinus, pic a mi-parcours). Pas de composante horizontale.
Global Const $PET_SELECT_HOP_PX = 3
Global Const $PET_SELECT_HOP_MS = 220

; Temps mort entre le depart du hop et la charge jaune. Plus long que le hop
; lui-meme : l'eleve est retombe sur sa chaise quand la charge part.
Global Const $PET_SELECT_HOP_TO_FX_MS = 500

; Sons de la sequence : la surprise de l'eleve au hop, la charge, puis son rire
; un demi-battement plus tard. La polyphonie de Sound_PlaySfx (US #846) les laisse
; se recouvrir.
Global Const $PET_SELECT_HOP_SFX = "assets/sounds/sfx/84__SFX_handUp03.wav"
Global Const $PET_SELECT_CHARGE_SFX = "assets/sounds/sfx/19__SFX_powerUp02.wav"
Global Const $PET_SELECT_LAUGH_SFX = "assets/sounds/sfx/55__SFX_laugh02.wav"
Global Const $PET_SELECT_CHARGE_TO_LAUGH_MS = 500

; Le moteur de particules ne prend pas d'ARGB libre mais un index de sa palette :
; $FX_COL_NOVA est son jaune dore (0xFFD900), la teinte la plus proche du jaune
; de marque. C'est aussi celle du contour ci-dessous, lui dessine en GDI+ et donc
; exact ($STUDENT_PET_GLOW_COLOR_RGB).
Global Const $PET_SELECT_FX_COLOR = $FX_COL_NOVA

; Contour jaune : allume/eteint toutes les $PET_SELECT_GLOW_BLINK_MS, cinq fois
; (donc dix changements d'etat, 1000 ms en tout). Sa couleur et son unique anneau
; sont declares avec les autres glows d'eleve, dans l'en-tete de main.au3
; ($STUDENT_PET_GLOW_COLOR_RGB / $STUDENT_PET_GLOW_RING_COUNT).
Global Const $PET_SELECT_GLOW_BLINK_COUNT = 5
Global Const $PET_SELECT_GLOW_BLINK_MS = 100

; Temps de lecture laisse entre la fin du clignotement et l'ouverture de
; l'overlay de deblocage, qui assombrit toute la zone de jeu.
Global Const $PET_SELECT_BLINK_TO_OVERLAY_MS = 1000

; Duree de la phase de charge : le clignotement, puis ce temps de lecture.
Global Const $PET_SELECT_FX_MS = _
        ($PET_SELECT_GLOW_BLINK_COUNT * 2 * $PET_SELECT_GLOW_BLINK_MS) + $PET_SELECT_BLINK_TO_OVERLAY_MS

Global Enum _
        $PET_SELECT_PHASE_IDLE = 0, _
        $PET_SELECT_PHASE_HOP, _
        $PET_SELECT_PHASE_FX

;--- Etat -------------------------------------------------------------------

; La phase de la reaction, son horloge et l'eleve designe vivent dans le slot
; $SKILLHOP_SLOT_PET_SELECT de la table partagee (US #978, cf. SkillAnimKit.au3).

; Caractere debloque, mis de cote pour l'overlay ouvert en fin de sequence.
Global $g_iPetSelectCharacterId = -1
; Le rire ne part qu'une fois, au milieu de la phase de charge.
Global $g_bPetSelectLaughPlayed = False
; Pose de l'etat Chouchou encore due : elle est repoussee a la fin de la
; sequence, en meme temps que l'overlay.
Global $g_bPetSelectStatePending = False

;--- Cinematique de James ---------------------------------------------------

; Un seul skill porte cette logique (« Choisir un chouchou ») : le test passe par
; sa logic key plutot que par un id en dur, comme SkillCast_ShouldWalkForSkill.
Func PetSelect_IsSkill($iSkillId)
    Return (StringLower(String(Skills_GetSkillLogicKey($iSkillId))) = "select_favorite")
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Aucun geste
; d'attaque : James avance, se tourne, et l'application de l'effet arme la
; reaction de l'eleve. Le retour au tableau attend qu'elle soit entierement
; jouee, overlay de deblocage compris.
Func PetSelect_BuildCutscene($bFlipX)
    Local $aSteps[7][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "SkillCast_ApplyPending", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "PetSelect_IsSequenceDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "SkillCast_ArePostAnimationsDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD, 0, 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Step WAIT_CALL : la reaction de l'eleve est finie et l'overlay est ouvert.
Func PetSelect_IsSequenceDone()
    Return Not SkillAnim_HopIsActive($SKILLHOP_SLOT_PET_SELECT)
EndFunc

;--- Reaction de l'eleve ----------------------------------------------------

Func PetSelect_IsActive()
    Return SkillAnim_HopIsActive($SKILLHOP_SLOT_PET_SELECT)
EndFunc

; Arme la mise en scene. Retourne False quand elle ne peut pas jouer (hors
; ecole, index invalide, eleve debout) : l'appelant ouvre alors l'overlay tout de
; suite, comme avant l'US.
Func PetSelect_Start($iStudent, $iCharacterId)
    PetSelect_Reset()
    If Not Scene_IsSchool() Then Return False
    If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then Return False
    If Not $g_aStudents[$iStudent][$STUDENT_SEATED] Then Return False

    SkillAnim_HopSetStudent($SKILLHOP_SLOT_PET_SELECT, $iStudent)
    SkillAnim_HopSetCurve($SKILLHOP_SLOT_PET_SELECT, $PET_SELECT_PHASE_HOP, $PET_SELECT_HOP_MS, $PET_SELECT_HOP_PX)
    $g_iPetSelectCharacterId = Int($iCharacterId)

    ; La bouche AVANT le contour : le glow est cuit a partir du composite, il
    ; doit epouser la silhouette qui sera affichee. Les yeux et les bras sont
    ; laisses au jeu (-1).
    Student_SetExpression(SkillAnim_HopGetStudent($SKILLHOP_SLOT_PET_SELECT), $STUDENT_MOUTH_OUVERTE, -1, -1)
    Student_EnsurePetGlowBitmap(SkillAnim_HopGetStudent($SKILLHOP_SLOT_PET_SELECT))

    Sound_PlaySfx($PET_SELECT_HOP_SFX)
    $g_bPetSelectStatePending = True
    SkillAnim_HopSetPhase($SKILLHOP_SLOT_PET_SELECT, $PET_SELECT_PHASE_HOP)
    Return True
EndFunc

Func PetSelect_Update()
    If Not SkillAnim_HopIsActive($SKILLHOP_SLOT_PET_SELECT) Then Return
    If Not Scene_IsSchool() Then
        PetSelect_Reset()
        Return
    EndIf

    SkillAnim_HopAdvance($SKILLHOP_SLOT_PET_SELECT, $g_tEngine[$ENGINE_DELTA_MS])

    Switch SkillAnim_HopGetPhase($SKILLHOP_SLOT_PET_SELECT)
        Case $PET_SELECT_PHASE_HOP
            If SkillAnim_HopGetMs($SKILLHOP_SLOT_PET_SELECT) < $PET_SELECT_HOP_TO_FX_MS Then Return
            PetSelect_PlayCharge()
            SkillAnim_HopSetPhase($SKILLHOP_SLOT_PET_SELECT, $PET_SELECT_PHASE_FX)

        Case $PET_SELECT_PHASE_FX
            ; Le rire, un demi-battement apres le debut de la charge.
            If Not $g_bPetSelectLaughPlayed And SkillAnim_HopGetMs($SKILLHOP_SLOT_PET_SELECT) >= $PET_SELECT_CHARGE_TO_LAUGH_MS Then
                $g_bPetSelectLaughPlayed = True
                Sound_PlaySfx($PET_SELECT_LAUGH_SFX)
            EndIf
            If SkillAnim_HopGetMs($SKILLHOP_SLOT_PET_SELECT) < $PET_SELECT_FX_MS Then Return
            PetSelect_Finish()
    EndSwitch
EndFunc

; La charge aspiree vers l'eleve. Aucun offset : l'ancre d'un eleve est deja sa
; tete ($GFX_STUDENT_ANCHOR_OFFSET_X/_Y).
Func PetSelect_PlayCharge()
    Local $iStudent = SkillAnim_HopGetStudent($SKILLHOP_SLOT_PET_SELECT)
    If $iStudent < 0 Then Return
    Sound_PlaySfx($PET_SELECT_CHARGE_SFX)
    Gfx_PlayAtStudent($TCS_GFX_CHARGE, $iStudent, 0, 0, 0, $PET_SELECT_FX_COLOR)
EndFunc

; Fin normale de la sequence : l'etat Chouchou est pose (son buff et son texte
; flottant partent donc ici, pas au clic) et l'overlay de deblocage prend la
; main, dans la meme frame.
Func PetSelect_Finish()
    Local $iStudent = SkillAnim_HopGetStudent($SKILLHOP_SLOT_PET_SELECT)
    Local $iCharacterId = $g_iPetSelectCharacterId
    $g_bPetSelectStatePending = False
    PetSelect_Reset()

    Skills_ApplyFavoriteState($iStudent)
    If $iCharacterId >= 0 Then
        PetUnlockOverlay_Show($iCharacterId)
    EndIf
EndFunc

; Sequence finie ou soldee en cours de route : l'eleve ne garde pas sa bouche
; figee. N'ouvre JAMAIS l'overlay (cf. PetSelect_Finish).
; Soldee AVANT la fin, la pose de l'etat n'a pas encore eu lieu : elle est
; rattrapee ici, sans son overlay. Le skill est consomme des le clic, perdre la
; designation en meme temps que la mise en scene serait un vol.
Func PetSelect_Reset()
    ; L'eleve est releve AVANT SkillAnim_HopClear, qui l'oublie -- et l'etat en
    ; attente est pose APRES, dans l'ordre d'origine : le retour a l'expression de
    ; jeu d'abord, la pose de l'etat Chouchou ensuite.
    Local $iStudent = SkillAnim_HopGetStudent($SKILLHOP_SLOT_PET_SELECT)
    Local $bStatePending = $g_bPetSelectStatePending
    SkillAnim_HopClear($SKILLHOP_SLOT_PET_SELECT)

    If $bStatePending And $iStudent >= 0 And $iStudent < UBound($g_aStudents) Then
        Skills_ApplyFavoriteState($iStudent)
    EndIf

    $g_iPetSelectCharacterId = -1
    $g_bPetSelectStatePending = False
    $g_bPetSelectLaughPlayed = False
EndFunc

; Nouveau cours : la mise en scene vise l'ancienne classe, on la jette sans
; jouer -- overlay compris, il porterait sur un eleve qui n'est plus la. L'etat
; en attente tombe avec elle : l'indice ne designe plus le meme eleve.
Func PetSelect_ResetForNewCourse()
    $g_bPetSelectStatePending = False
    PetSelect_Reset()
EndFunc

;--- Rendu ------------------------------------------------------------------

; Hooks de rendu du registre. La mecanique est celle du slot partage : la table
; sort du cache de composite le temps du hop, et le decalage est le demi-sinus de
; SkillHopCurve.au3.
; Prefiltre du dispatch de decalage de table (issue #1032) : la moitie du test
; ci-dessous qui ne depend pas de la table, evaluee une fois par frame.
Func PetSelect_IsTableMoveActive()
    Return SkillAnim_HopIsSlotHopping($SKILLHOP_SLOT_PET_SELECT)
EndFunc

Func PetSelect_IsHoppingTable($iTableIndex)
    Return SkillAnim_HopIsHoppingTable($SKILLHOP_SLOT_PET_SELECT, $iTableIndex)
EndFunc

Func PetSelect_GetTableHopOffsetY($iTableIndex)
    Return SkillAnim_HopGetTableOffsetY($SKILLHOP_SLOT_PET_SELECT, $iTableIndex)
EndFunc

; Vrai quand le contour jaune doit etre dessine autour de cet eleve : il clignote
; $PET_SELECT_GLOW_BLINK_COUNT fois pendant la phase de charge. Appelee par frame
; et par eleve (Render_GetStudentGlowKind) : le test de phase sort tout de suite
; hors sequence, et un seul eleve est concerne.
; Garde sans eleve du clignotement, pour le prefiltre par frame (issue #1033).
Func PetSelect_IsGlowSequenceActive()
    Return (SkillAnim_HopGetPhase($SKILLHOP_SLOT_PET_SELECT) = $PET_SELECT_PHASE_FX)
EndFunc

Func PetSelect_IsStudentGlowing($iIndex)
    If SkillAnim_HopGetPhase($SKILLHOP_SLOT_PET_SELECT) <> $PET_SELECT_PHASE_FX Then Return False
    If $iIndex < 0 Or $iIndex <> SkillAnim_HopGetStudent($SKILLHOP_SLOT_PET_SELECT) Then Return False

    Local $iState = Int(SkillAnim_HopGetMs($SKILLHOP_SLOT_PET_SELECT) / $PET_SELECT_GLOW_BLINK_MS)
    If $iState >= ($PET_SELECT_GLOW_BLINK_COUNT * 2) Then Return False
    Return (Mod($iState, 2) = 0)
EndFunc
