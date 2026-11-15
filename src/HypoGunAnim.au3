#include-once

; Mise en scene du skill « Fusil hypodermique » ($g_aHypoGunSkillIds, US #940).
; Derniere US en date de l'epic « animations des attaques de James », apres
; « Volonté de fer » (#924), « Méditation » (#928), « Explications » (#930) et
; « Valium » (#938), la sixieme action de CHOUCHOU mise en scene.
;
; C'est la premiere de l'epic ou James SORT UN OBJET : la fouille de poche est
; jouee en entier avant qu'il ne braque le fusil, et c'est cette attente qui fait
; sursauter la classe.
;
;   1. Il marche jusqu'au node ATTACK et se tourne vers l'eleve vise.
;
;   2. $JAMES_ANIM_FRONT_POCHE, frames 0,1,2,3,4,3,4,3,2 : il fouille, trouve, hesite,
;      sort l'objet. Voir $HYPO_GUN_POCKET_FRAME_MS pour pourquoi chaque frame est
;      posee une par une plutot que par des plages.
;
;   3. $JAMES_ANIM_FRONT_STAND, un temps mort de $HYPO_GUN_POCKET_TO_FUSIL_MS, puis
;      $JAMES_ANIM_BACK_FUSIL. Ces deux clips n'ont qu'UNE image
;      (JamesClipsData.au3) : ce sont des poses, jouees par
;      $TCS_ANIM_FRAME, et la pose au fusil est tenue jusqu'au retour au tableau.
;
;   4. Toute la classe sursaute -- hop strictement vertical sur place, bouche
;      $STUDENT_MOUTH_O et yeux $STUDENT_EYES_ETONNE --, chaque eleve partant a un
;      instant TIRE dans une fenetre de $HYPO_GUN_HOP_WINDOW_MS. Les departs ne
;      sont pas cadences : deux eleves peuvent sauter ensemble et un autre tout
;      seul, comme dans « Exercice ».
;
;   5. Deux tirs a $HYPO_GUN_SHOT_INTERVAL_MS d'ecart. Chacun pose, sur la meme
;      frame : le glow au bout du canon, le coup de feu, un voile de flash plein
;      ecran, l'impact sur la cible, sa bouche $STUDENT_MOUTH_OOH, et un cran de
;      recul de plus.
;
; Comme toute attaque mise en scene, l'effet ne tombe qu'ensuite,
; $ATTACK_FX_TO_LOSS_MS plus tard -- ici l'etat « Ramollo », le skill ne faisant
; aucun degat --, et James ne repart au tableau qu'une fois toutes les animations
; declenchees finies.
;
; Le recul de la cible est CUMULATIF : chaque tir ajoute son cran, la cible tient
; sa place decalee, puis elle revient en $HYPO_GUN_RECOIL_RETURN_MS -- resorption
; armee explicitement APRES l'application de l'effet, pour qu'elle soit vue
; pendant que James est encore devant elle et non une fois qu'il a tourne les
; talons.
;
; Les visages, eux, sont tenus jusqu'a la FIN de la mise en scene : c'est
; HypoGun_Reset (appelee par SkillCast_Reset) qui les rend au jeu, pas la
; retombee du hop. La cible fait exception sans qu'on ait rien a faire :
; l'etat « Ramollo » pose par l'effet est en $STATE_VFX_TIER_FORCE
; ($STATE_VFX_TABLE, StudentStateVfx.au3), son visage ramolli reprend donc la
; main sur le « ooh » du tir des que SkillCast_ApplyPending passe.
;
; Ce module porte un etat avance par frame (la vague de hops) et un offset de
; rendu (le recul) : HypoGun_Update est appelee par la boucle de jeu,
; HypoGun_Reset par SkillCast_Reset et HypoGun_ResetForNewCourse par le
; changement de cours. Rien a ajouter en revanche dans
; SkillCast_ArePostAnimationsDone : la vague est deja attendue par son propre
; $TCS_WAIT_CALL, et les visages sont tenus volontairement jusqu'au bout.
;
; Rendu du hop et du recul : un eleve assis est cuit dans le composite de sa
; table. Les deux mouvements sortent donc sa table du cache le temps de la
; sequence (meme echappatoire que les US precedentes, cf. Render_DrawTableGroup)
; et ne sont appliques qu'aux couches de l'eleve : chaise, plateau et sac ne
; bougent pas.

;--- Constantes -------------------------------------------------------------

; $g_aHypoGunSkillIds est declare dans la section d'en-tete de main.au3 :
; SkillCast.au3, inclus avant ce module, y fait reference pour aiguiller vers
; HypoGun_BuildCutscene.

; Fouille de poche : les frames de $JAMES_ANIM_FRONT_POCHE dans l'ordre EXACT ou elles
; sont jouees, et le temps que chacune est tenue.
;
; Ce n'est pas une plage : la sequence revient en arriere puis repart. Et le
; chainage de $TCS_ANIM_RANGE (patron de Livreur.au3:331-333) ne convient pas non
; plus, car un RANGE AVALE sa frame de fin -- il la pose et rend la main dans la
; meme frame (TeacherCutscene.au3:1241-1243), le moteur enchaine alors le step
; suivant sans qu'elle ait ete affichee. On perdrait les deux frames 4 et la 2
; finale. Chaque frame est donc posee par un $TCS_ANIM_FRAME puis TENUE par un
; $TCS_WAIT.
;
; La liste n'est pas lue par le code : elle documente la table de steps, qui
; l'ecrit en clair (un litteral par frame, comme partout dans l'epic).
;   0, 1, 2, 3, 4, 3, 4, 3, 2
Global Const $HYPO_GUN_POCKET_FRAME_MS = 150

; Temps mort entre la fouille et le fusil braque : James se redresse, la classe a
; le temps de voir ce qu'il tient.
Global Const $HYPO_GUN_POCKET_TO_FUSIL_MS = 250

; Hop d'un eleve : hauteur en px monde et duree d'un aller-retour complet (courbe
; sinus, pic a mi-parcours). Pas de composante horizontale, il est cueilli sur
; place (meme profil qu'« Exercice » et « Punition generale »).
Global Const $HYPO_GUN_HOP_PX = 3
Global Const $HYPO_GUN_HOP_MS = 220

; Fenetre dans laquelle le depart de CHAQUE eleve est tire, en ms depuis le debut
; de la phase. Pas de cadence : le tirage est independant d'un eleve a l'autre.
Global Const $HYPO_GUN_HOP_WINDOW_MS = 250

; Les deux tirs. Chacun a son son (issue #1130) : gun01 au premier, gun02 au
; second. Le step CALL passe le numero du tir a HypoGun_OnShot.
Global Const $HYPO_GUN_SHOT_INTERVAL_MS = 200
Global Const $HYPO_GUN_SHOT_1_SFX = "assets/sounds/sfx/28__SFX_gun01.wav"
Global Const $HYPO_GUN_SHOT_2_SFX = "assets/sounds/sfx/23__SFX_gun02.wav"

; Voile de flash plein ecran, memes valeurs que les deux flashs de « Sacrifice ».
; Sous $CFG_FLASHBANG_MIN_FPS le voile est purement et simplement saute par
; Tween_FlashBang, garde-fou fidele au source : la sequence ne doit donc jamais
; dependre de lui pour etre lisible, et elle n'en depend pas.
Global Const $HYPO_GUN_FLASH_ALPHA = 0.5
Global Const $HYPO_GUN_FLASH_MS = 200

; Bout du canon, en pixels de la FRAME de James (origine = coin haut-gauche du
; cadre logique 26x37, mesure sur le clip $JAMES_ANIM_BACK_FUSIL, #1141 : le canon
; deborde le cadre). C'est le seul repere fiable :
; le fusil pointe en haut a droite, bien au-dela de la main. Le passage en
; coordonnees monde reprend mot pour mot le calcul d'origine du sprite
; (Teacher_ComputeSpriteOrigin / Teacher_GetHeadAnchorWorldPoint).
Global Const $HYPO_GUN_MUZZLE_FRAME_X = 30
Global Const $HYPO_GUN_MUZZLE_FRAME_Y = 14

; Recul de la cible, PAR TIR et en px monde, cumulatif sur les deux : elle tient
; sa place decalee, puis revient en $HYPO_GUN_RECOIL_RETURN_MS.
;
; L'axe X est compte dans le sens ou James TIRE -- il part donc vers la gauche
; quand le sprite est retourne, sans quoi le deuxieme tir pousserait l'eleve VERS
; le fusil (meme regle que le recul de James dans « Hurler le cours »,
; cf. $SHOUT_ATTACK_SHOOT_OFFSET_X).
Global Const $HYPO_GUN_RECOIL_X = 2
Global Const $HYPO_GUN_RECOIL_Y = -1
Global Const $HYPO_GUN_RECOIL_RETURN_MS = 150

;--- Etat -------------------------------------------------------------------

; Vague de hops : file des eleves, instant de depart de chacun, correspondance
; table -> place dans la file, nombre d'eleves deja partis (donc dont le visage
; est pose) et fin de la phase (dernier depart + hop).
Global $g_aHypoGunStudents[0]
Global $g_aHypoGunStartMs[0]
Global $g_aHypoGunHopSlot[0]
Global $g_iHypoGunStartedCount = 0
Global $g_bHypoGunHopsActive = False
Global $g_fHypoGunHopsMs = 0
Global $g_iHypoGunHopsDurationMs = 0

; Recul de la cible : nombre de tirs encaisses, interpolation de l'offset (point
; de depart, cible, duree) et son horloge. Timer a 0 = aucun recul en cours.
Global $g_iHypoGunRecoilStudent = -1
Global $g_iHypoGunRecoilShots = 0
Global $g_fHypoGunRecoilFromX = 0
Global $g_fHypoGunRecoilFromY = 0
Global $g_fHypoGunRecoilToX = 0
Global $g_fHypoGunRecoilToY = 0
Global $g_iHypoGunRecoilMs = 0
Global $g_hHypoGunRecoilTimer = 0

;--- Cinematique de James ---------------------------------------------------

Func HypoGun_IsSkill($iSkillId)
    Return SkillAnim_IsSkillInList($g_aHypoGunSkillIds, $iSkillId)
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Les steps
; encadrants (application de l'effet, attente des animations, retour au tableau)
; sont les memes que la cinematique generique. Le MOVE_NODE de l'aller est
; bloquant, comme tout step de deplacement : rien ne part pendant le trajet, mais
; bien une fois James plante face a l'eleve.
;
; Le skill vise une cible unique (target_type 'student') : $bFlipX est reellement
; calcule et James se tourne vers l'eleve, comme « Méditation ».
Func HypoGun_BuildCutscene($bFlipX)
    Local $aSteps[35][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_FRAME, $JAMES_ANIM_FRONT_POCHE, 0, 0, 0, $bFlipX, 0, 0], _
            [$TCS_WAIT, $HYPO_GUN_POCKET_FRAME_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_FRAME, $JAMES_ANIM_FRONT_POCHE, 1, 0, 0, $bFlipX, 0, 0], _
            [$TCS_WAIT, $HYPO_GUN_POCKET_FRAME_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_FRAME, $JAMES_ANIM_FRONT_POCHE, 2, 0, 0, $bFlipX, 0, 0], _
            [$TCS_WAIT, $HYPO_GUN_POCKET_FRAME_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_FRAME, $JAMES_ANIM_FRONT_POCHE, 3, 0, 0, $bFlipX, 0, 0], _
            [$TCS_WAIT, $HYPO_GUN_POCKET_FRAME_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_FRAME, $JAMES_ANIM_FRONT_POCHE, 4, 0, 0, $bFlipX, 0, 0], _
            [$TCS_WAIT, $HYPO_GUN_POCKET_FRAME_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_FRAME, $JAMES_ANIM_FRONT_POCHE, 3, 0, 0, $bFlipX, 0, 0], _
            [$TCS_WAIT, $HYPO_GUN_POCKET_FRAME_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_FRAME, $JAMES_ANIM_FRONT_POCHE, 4, 0, 0, $bFlipX, 0, 0], _
            [$TCS_WAIT, $HYPO_GUN_POCKET_FRAME_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_FRAME, $JAMES_ANIM_FRONT_POCHE, 3, 0, 0, $bFlipX, 0, 0], _
            [$TCS_WAIT, $HYPO_GUN_POCKET_FRAME_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_FRAME, $JAMES_ANIM_FRONT_POCHE, 2, 0, 0, $bFlipX, 0, 0], _
            [$TCS_WAIT, $HYPO_GUN_POCKET_FRAME_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_FRAME, $JAMES_ANIM_FRONT_STAND, 0, 0, 0, $bFlipX, 0, 0], _
            [$TCS_WAIT, $HYPO_GUN_POCKET_TO_FUSIL_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_FRAME, $JAMES_ANIM_BACK_FUSIL, 0, 0, 0, $bFlipX, 0, 0], _
            [$TCS_CALL, "HypoGun_OnClassReact", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "HypoGun_AreHopsDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "HypoGun_OnShot", 1, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $HYPO_GUN_SHOT_INTERVAL_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "HypoGun_OnShot", 2, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $ATTACK_FX_TO_LOSS_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "SkillCast_ApplyPending", 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "HypoGun_OnRecenter", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $HYPO_GUN_RECOIL_RETURN_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "SkillCast_ArePostAnimationsDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD, 0, 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Les points d'entree des steps CALL. Un step CALL passe TOUJOURS quatre
; arguments : ces fonctions les portent meme si elles n'en lisent aucun.

; La classe voit le fusil.
Func HypoGun_OnClassReact($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    HypoGun_StartHops()
EndFunc

; Step WAIT_CALL : vrai quand toute la classe est retombee.
Func HypoGun_AreHopsDone()
    Return Not $g_bHypoGunHopsActive
EndFunc

; Un tir. Tout part sur la meme frame ; seul le recul dure. $iArg1 = numero du
; tir (1 ou 2), qui choisit son son.
Func HypoGun_OnShot($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    HypoGun_PlayMuzzleLight()
    Sound_PlaySfx(Int($iArg1) = 1 ? $HYPO_GUN_SHOT_1_SFX : $HYPO_GUN_SHOT_2_SFX)
    Gfx_PlayScreen($TCS_GFX_FLASH_BANG, -1, $HYPO_GUN_FLASH_ALPHA, $HYPO_GUN_FLASH_MS)
    HypoGun_HitTarget()
EndFunc

; Resorption du recul : la cible revient a sa place.
Func HypoGun_OnRecenter($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    HypoGun_StartRecoilOffset(0, 0, $HYPO_GUN_RECOIL_RETURN_MS)
EndFunc

; Glow au bout du canon. L'emetteur palmLight decale LUI-MEME le point recu de
; ($CFG_PALMLIGHT_OFFSET_X, $CFG_PALMLIGHT_OFFSET_Y) -- c'est du source, il vise
; la main tendue depuis la tete --, on lui rend donc un point recule d'autant
; pour que son decalage interne retombe pile sur le canon. Contrairement a
; « Enseigner » ou « Interroger », qui lui passent l'ancre de tete et corrigent le
; miroir en soustrayant deux fois l'offset, on calcule ici le point VISE en
; absolu : le miroir est deja pris en compte dans la frame, et la soustraction
; vaut alors dans les deux sens.
;
; Couleur laissee a la SOURCE de l'emetteur ($FX_COL_PALMLIGHT) : c'est deja
; l'orange voulu, il n'y a aucune couleur a imposer.
Func HypoGun_PlayMuzzleLight()
    ; Le sprite est miroite d'un bloc : la colonne du canon se lit depuis l'autre
    ; bord de la frame quand James est retourne.
    Local $iFrameX = $HYPO_GUN_MUZZLE_FRAME_X
    If $g_tScene[$SCENE_PROF_FLIP_X] Then
        $iFrameX = $JAMES_FRAME_WIDTH - 1 - $HYPO_GUN_MUZZLE_FRAME_X
    EndIf

    ; Meme passage frame -> monde que Teacher_GetHeadAnchorWorldPoint.
    Local $iMuzzleX = Int($g_tScene[$SCENE_PROF_X]) - Int($JAMES_FRAME_WIDTH / 2) + $iFrameX
    Local $iMuzzleY = Int($g_tScene[$SCENE_PROF_Y]) - $JAMES_FRAME_HEIGHT + 4 + $HYPO_GUN_MUZZLE_FRAME_Y

    Gfx_PlayAtWorld($TCS_GFX_PALM_LIGHT, $iMuzzleX - $CFG_PALMLIGHT_OFFSET_X, _
            $iMuzzleY - $CFG_PALMLIGHT_OFFSET_Y, 0, $PAL_SOURCE)
EndFunc

; Ce que le tir fait a la cible : l'impact, la bouche, et un cran de recul de
; plus. Cible unique : « Fusil hypodermique » est un target_type 'student'. Sans
; cible valide rien n'est joue -- l'effet, lui, reste applique. L'ancre par
; defaut d'un effet pose sur un eleve est sa TETE, ce qu'attend hit : aucun offset
; a regler.
Func HypoGun_HitTarget()
    If Not Scene_IsSchool() Then Return
    If $g_iSkillCastArg1 < 0 Or $g_iSkillCastArg1 >= UBound($g_aStudents) Then Return

    Local $iStudent = Int($g_iSkillCastArg1)
    Gfx_PlayAtStudent($TCS_GFX_HIT, $iStudent)
    ; Les yeux restent ceux poses par le sursaut, seule la bouche encaisse.
    Student_SetExpression($iStudent, $STUDENT_MOUTH_OOH, $STUDENT_EYES_ETONNE, -1)

    $g_iHypoGunRecoilStudent = $iStudent
    $g_iHypoGunRecoilShots += 1

    ; Recul sec (0 ms) : c'est le TIR qui pousse, pas une glissade. Le cumul se
    ; lit dans le nombre de tirs encaisses.
    Local $fOffsetX = $HYPO_GUN_RECOIL_X * $g_iHypoGunRecoilShots
    If $g_tScene[$SCENE_PROF_FLIP_X] Then $fOffsetX = -$fOffsetX
    HypoGun_StartRecoilOffset($fOffsetX, $HYPO_GUN_RECOIL_Y * $g_iHypoGunRecoilShots, 0)
EndFunc

;--- Vague de hops ----------------------------------------------------------

; Arme la vague. Toute la classe reagit, pas seulement la cible : la file rejoue
; la resolution du pipeline de degats (State_IsStudentActive). Sans eleve actif
; rien n'est joue -- l'effet, lui, reste applique.
Func HypoGun_StartHops()
    HypoGun_Reset()
    If Not Scene_IsSchool() Then Return

    Local $iTotal = UBound($g_aStudents)
    If $iTotal = 0 Then Return

    Local $aStudents[$iTotal]
    Local $iCount = 0
    For $i = 0 To $iTotal - 1
        If Not State_IsStudentActive($i) Then ContinueLoop
        $aStudents[$iCount] = $i
        $iCount += 1
    Next
    If $iCount = 0 Then Return
    ReDim $aStudents[$iCount]

    ; Un tirage INDEPENDANT par eleve, sans cumul : les departs ne suivent aucune
    ; cadence. La phase dure jusqu'a la retombee du dernier parti.
    Local $aStartMs[$iCount]
    Local $iLastStartMs = 0
    For $i = 0 To $iCount - 1
        $aStartMs[$i] = Random(0, $HYPO_GUN_HOP_WINDOW_MS, 1)
        If Int($aStartMs[$i]) > $iLastStartMs Then $iLastStartMs = Int($aStartMs[$i])
    Next

    ; La file est parcourue dans l'ordre des departs : le visage de chaque eleve
    ; est pose quand SON hop commence, pas tous d'un bloc -- ce qui etale aussi le
    ; recuit de composite que chaque expression declenche.
    HypoGun_SortByStartMs($aStudents, $aStartMs)

    $g_aHypoGunStudents = $aStudents
    $g_aHypoGunStartMs = $aStartMs
    $g_iHypoGunHopsDurationMs = $iLastStartMs + $HYPO_GUN_HOP_MS
    HypoGun_BuildHopSlots($aStudents)

    $g_iHypoGunStartedCount = 0
    $g_bHypoGunHopsActive = True
    $g_fHypoGunHopsMs = 0
EndFunc

; Tri croissant des deux tableaux sur l'instant de depart. Tri par insertion :
; une classe compte au plus quelques dizaines d'eleves, et le tri n'a lieu qu'une
; fois, a l'armement.
Func HypoGun_SortByStartMs(ByRef $aStudents, ByRef $aStartMs)
    For $i = 1 To UBound($aStartMs) - 1
        Local $iStart = Int($aStartMs[$i])
        Local $iStudent = Int($aStudents[$i])
        Local $j = $i - 1
        While $j >= 0 And Int($aStartMs[$j]) > $iStart
            $aStartMs[$j + 1] = $aStartMs[$j]
            $aStudents[$j + 1] = $aStudents[$j]
            $j -= 1
        WEnd
        $aStartMs[$j + 1] = $iStart
        $aStudents[$j + 1] = $iStudent
    Next
EndFunc

; Table de correspondance table -> place dans la file, cuite une fois pour toutes :
; le rendu teste chaque table a chaque frame, il ne doit pas parcourir la file.
; Un eleve debout (couloir, tableau) n'a pas de table : il est simplement absent de
; la correspondance et ne saute pas -- il prend quand meme le visage etonne.
Func HypoGun_BuildHopSlots(ByRef $aStudents)
    Local $iTables = UBound($g_aTables)
    ReDim $g_aHypoGunHopSlot[$iTables]
    For $i = 0 To $iTables - 1
        $g_aHypoGunHopSlot[$i] = -1
    Next

    For $i = 0 To UBound($aStudents) - 1
        Local $iStudent = Int($aStudents[$i])
        If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then ContinueLoop
        If Not $g_aStudents[$iStudent][$STUDENT_SEATED] Then ContinueLoop

        Local $iTable = Scene_FindTableIndex(Int($g_aStudents[$iStudent][$STUDENT_ROW]), _
                Int($g_aStudents[$iStudent][$STUDENT_COL]))
        If $iTable < 0 Or $iTable >= $iTables Then ContinueLoop
        $g_aHypoGunHopSlot[$iTable] = $i
    Next
EndFunc

;--- Avancee par frame ------------------------------------------------------

Func HypoGun_Update()
    If Not $g_bHypoGunHopsActive Then Return
    If Not Scene_IsSchool() Then
        HypoGun_Reset()
        Return
    EndIf

    $g_fHypoGunHopsMs += $g_tEngine[$ENGINE_DELTA_MS]

    ; Le visage de chaque eleve est pose a SON depart. La file etant triee, il
    ; suffit d'avancer le compteur tant que l'instant est atteint -- plusieurs
    ; eleves peuvent partir dans la meme frame, leurs tirages etant independants.
    While $g_iHypoGunStartedCount < UBound($g_aHypoGunStudents) _
            And $g_fHypoGunHopsMs >= Int($g_aHypoGunStartMs[$g_iHypoGunStartedCount])
        Local $iStudent = Int($g_aHypoGunStudents[$g_iHypoGunStartedCount])
        If $iStudent >= 0 And $iStudent < UBound($g_aStudents) Then
            ; Les bras sont laisses au jeu (-1) : l'US ne demande qu'un visage.
            Student_SetExpression($iStudent, $STUDENT_MOUTH_O, $STUDENT_EYES_ETONNE, -1)
        EndIf
        $g_iHypoGunStartedCount += 1
    WEnd

    If $g_fHypoGunHopsMs < $g_iHypoGunHopsDurationMs Then Return
    ; La vague est finie, mais les visages restent : seule la phase s'eteint.
    $g_bHypoGunHopsActive = False
EndFunc

;--- Recul de la cible ------------------------------------------------------

; Arme une interpolation de l'offset courant vers ($fToX, $fToY) en $iMs ms
; (0 = instantane). Le point de depart est l'offset AFFICHE a cet instant : deux
; interpolations qui s'enchainent ne sautent pas.
Func HypoGun_StartRecoilOffset($fToX, $fToY, $iMs)
    Local $fCurrentX = 0
    Local $fCurrentY = 0
    HypoGun_GetRecoilWorldOffset($fCurrentX, $fCurrentY)

    $g_fHypoGunRecoilFromX = $fCurrentX
    $g_fHypoGunRecoilFromY = $fCurrentY
    $g_fHypoGunRecoilToX = $fToX
    $g_fHypoGunRecoilToY = $fToY
    $g_iHypoGunRecoilMs = $iMs
    $g_hHypoGunRecoilTimer = TimerInit()
EndFunc

; Offset courant en unites MONDE (non arrondi : l'appelant l'echelonne puis
; arrondit). False quand il n'y a rien a decaler.
Func HypoGun_GetRecoilWorldOffset(ByRef $fDx, ByRef $fDy)
    $fDx = 0
    $fDy = 0
    If $g_hHypoGunRecoilTimer = 0 Then Return False
    ; Filet : une cinematique peut etre coupee net sans passer par son callback de
    ; fin (editeur de cinematiques, sortie de scene). Le recul ne survit alors pas
    ; a la mise en scene qui l'a arme, l'eleve ne reste pas decale.
    If Not TeacherCutscene_IsActive() Then Return False

    Local $fProgress = 1.0
    If $g_iHypoGunRecoilMs > 0 Then
        $fProgress = TimerDiff($g_hHypoGunRecoilTimer) / $g_iHypoGunRecoilMs
        If $fProgress < 0 Then $fProgress = 0
        If $fProgress > 1 Then $fProgress = 1
    EndIf

    $fDx = $g_fHypoGunRecoilFromX + ($g_fHypoGunRecoilToX - $g_fHypoGunRecoilFromX) * $fProgress
    $fDy = $g_fHypoGunRecoilFromY + ($g_fHypoGunRecoilToY - $g_fHypoGunRecoilFromY) * $fProgress
    Return True
EndFunc

;--- Rendu du mouvement des eleves ------------------------------------------

; Decalage, en pixels ECRAN, a appliquer aux couches de l'eleve de cette table
; (0 quand elle ne bouge pas). Une seule porte d'entree pour les deux mouvements
; du module : le hop de la classe, puis le recul de la cible. Ils ne se
; chevauchent jamais -- les tirs ne partent qu'une fois toute la classe retombee.
;
; Le recul retourne True des qu'il est arme, MEME quand le decalage vaut zero :
; sa resorption finit sur zero, et rendre la table au cache a cet instant-la la
; ferait clignoter.
; Sorties par $g_iSkillAnimMoveDx/Dy et non par ByRef : ce hook est appele par
; Call() depuis le registre, qui ne sait pas passer de reference (US #978).
; Prefiltre du dispatch de decalage de table (issue #1032) : la moitie du test
; ci-dessous qui ne depend pas de la table, evaluee une fois par frame.
; Deux mouvements possibles, chacun avec son propre armement : le recul du tir
; et la vague de sauts.
Func HypoGun_IsTableMoveActive()
    Return ($g_bHypoGunHopsActive Or $g_hHypoGunRecoilTimer <> 0)
EndFunc

Func HypoGun_GetTableMoveOffset($iTableIndex)
    $g_iSkillAnimMoveDx = 0
    $g_iSkillAnimMoveDy = 0
    If $iTableIndex < 0 Then Return False

    If HypoGun_IsRecoilTable($iTableIndex) Then
        Local $fWorldDx = 0
        Local $fWorldDy = 0
        If HypoGun_GetRecoilWorldOffset($fWorldDx, $fWorldDy) Then
            $g_iSkillAnimMoveDx = Utils_Round($fWorldDx * $WORLD_RENDER_SCALE)
            $g_iSkillAnimMoveDy = Utils_Round($fWorldDy * $WORLD_RENDER_SCALE)
            Return True
        EndIf
    EndIf

    ; Demi-sinus vertical, sans composante horizontale : l'eleve est cueilli sur
    ; place et revient EXACTEMENT a sa place a la fin de la courbe.
    Local $fProgress = HypoGun_GetHopProgress($iTableIndex)
    If $fProgress < 0 Then Return False
    $g_iSkillAnimMoveDy = SkillHop_OffsetY($fProgress, $HYPO_GUN_HOP_PX, $WORLD_RENDER_SCALE)
    Return True
EndFunc

; La table de la cible, pendant que son recul est arme. Un eleve debout n'a pas
; de table : il encaisse le tir sans reculer.
Func HypoGun_IsRecoilTable($iTableIndex)
    If $g_hHypoGunRecoilTimer = 0 Then Return False
    If $g_iHypoGunRecoilStudent < 0 Or $g_iHypoGunRecoilStudent >= UBound($g_aStudents) Then Return False
    If Not $g_aStudents[$g_iHypoGunRecoilStudent][$STUDENT_SEATED] Then Return False

    Return (Scene_FindTableIndex(Int($g_aStudents[$g_iHypoGunRecoilStudent][$STUDENT_ROW]), _
            Int($g_aStudents[$g_iHypoGunRecoilStudent][$STUDENT_COL])) = $iTableIndex)
EndFunc

; Avancement du hop de l'eleve de cette table, dans [0, 1] -- ou -1 quand elle ne
; saute pas (hors sequence, table sans eleve de la file, ou hop pas encore commence
; / deja fini). Appelee par table ET par frame : le test de phase sort tout de
; suite hors sequence, et la file n'est jamais parcourue (correspondance cuite a
; l'armement).
Func HypoGun_GetHopProgress($iTableIndex)
    If Not $g_bHypoGunHopsActive Then Return -1
    If $iTableIndex < 0 Or $iTableIndex >= UBound($g_aHypoGunHopSlot) Then Return -1

    Local $iSlot = Int($g_aHypoGunHopSlot[$iTableIndex])
    If $iSlot < 0 Then Return -1

    Local $fElapsed = $g_fHypoGunHopsMs - Int($g_aHypoGunStartMs[$iSlot])
    If $fElapsed < 0 Or $fElapsed >= $HYPO_GUN_HOP_MS Then Return -1
    Return ($fElapsed / $HYPO_GUN_HOP_MS)
EndFunc

;--- Reset ------------------------------------------------------------------

; Mise en scene finie ou soldee en cours de route : la classe retrouve ses
; visages et la cible sa place. C'est ICI, et nulle part ailleurs, que les
; bouches et les yeux poses par le sursaut sont rendus au jeu -- l'US les veut
; tenus jusqu'au bout de la sequence.
Func HypoGun_Reset()
    For $i = 0 To $g_iHypoGunStartedCount - 1
        If $i >= UBound($g_aHypoGunStudents) Then ExitLoop
        Local $iStudent = Int($g_aHypoGunStudents[$i])
        If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then ContinueLoop
        Student_ClearExpression($iStudent)
    Next
    ; Filet : la cible a pris sa bouche « ooh » au tir, pas au sursaut. Elle est
    ; normalement dans la file ci-dessus (elle est active, sinon le skill n'aurait
    ; pas de cible), mais rien ici ne le garantit -- et une bouche figee coute plus
    ; cher qu'un Student_ClearExpression de trop.
    If $g_iHypoGunRecoilStudent >= 0 And $g_iHypoGunRecoilStudent < UBound($g_aStudents) Then
        Student_ClearExpression($g_iHypoGunRecoilStudent)
    EndIf

    ReDim $g_aHypoGunStudents[0]
    ReDim $g_aHypoGunStartMs[0]
    ReDim $g_aHypoGunHopSlot[0]
    $g_iHypoGunStartedCount = 0
    $g_bHypoGunHopsActive = False
    $g_fHypoGunHopsMs = 0
    $g_iHypoGunHopsDurationMs = 0

    $g_iHypoGunRecoilStudent = -1
    $g_iHypoGunRecoilShots = 0
    $g_fHypoGunRecoilFromX = 0
    $g_fHypoGunRecoilFromY = 0
    $g_fHypoGunRecoilToX = 0
    $g_fHypoGunRecoilToY = 0
    $g_iHypoGunRecoilMs = 0
    $g_hHypoGunRecoilTimer = 0
EndFunc

; Nouveau cours : la sequence vise l'ancienne classe, on la jette sans jouer.
Func HypoGun_ResetForNewCourse()
    HypoGun_Reset()
EndFunc
