#include-once

; Mise en scene du skill « Sonnerie » ($g_aSonnerieSkillIds, US #942).
; Derniere US en date de l'epic « animations des attaques de James », apres
; « Volonté de fer » (#924), « Méditation » (#928), « Explications » (#930),
; « Valium » (#938) et « Fusil hypodermique » (#940) : la septieme action de
; CHOUCHOU mise en scene.
;
;   1. James marche jusqu'au node ATTACK. Le skill vise 'all_students' : sans
;      eleve cible, le $bFlipX calcule par SkillCast_BuildCutscene vaut 0 et il
;      reste face aux tables (meme cas qu'« Exercice » ou « Punition generale »).
;
;   2. Sur la MEME frame : la replique [T_WakeUp] en asynchrone, le souffle
;      devant lui (Fx_AirWave) et son bruit de vent, puis $JAMES_ANIM_FINGER --
;      frame 1, tenue $SONNERIE_FINGER_FRAME_MS, puis frame 2, FIGEE et tenue
;      jusqu'au retour au tableau.
;
;   3. $SONNERIE_RING_DELAY_MS de silence : le temps que la classe voie le doigt
;      leve sans encore savoir ce qui l'attend.
;
;   4. La sonnerie. Sur la meme frame : le voile de flash, le premier des trois
;      coups d'alarme, et le sursaut de TOUTE la classe -- hop strictement
;      vertical sur place, chaque eleve partant a un instant TIRE dans une
;      fenetre de $SONNERIE_HOP_WINDOW_MS. Les departs ne sont pas cadences :
;      deux eleves peuvent sauter ensemble et un autre tout seul, comme dans
;      « Exercice ». Aucun visage n'est pose : l'US ne veut que le mouvement.
;
;   5. Comme toute attaque mise en scene, l'effet ne tombe qu'ensuite,
;      $ATTACK_FX_TO_LOSS_MS apres la retombee du dernier eleve -- ici le reveil
;      des dormeurs et l'etat « Attentif », le skill ne faisant aucun degat --,
;      et James ne repart au tableau qu'une fois la sonnerie eteinte et toutes
;      les animations declenchees finies.
;
; C'EST LA PREMIERE MISE EN SCENE DE L'EPIC OU LES ELEVES BATTUS REAGISSENT.
; Toutes les precedentes filtrent leur file sur State_IsStudentActive, qui ecarte
; les eleves a 0 point de vie ; l'US demande ici que la classe ENTIERE sursaute,
; le filtre est donc le seul drapeau $STUDENT_SEATED (cf. Sonnerie_StartHops).
;
; Les trois coups d'alarme s'enchainent BOUT A BOUT : le suivant part quand le
; precedent se termine, sans intervalle fixe. La fin d'un clip se lit par
; Sound_IsSfxPlaying, la chaine est donc avancee par frame et non par des steps
; (cf. Sonnerie_UpdateAlarm).
;
; Ce module porte un etat avance par frame (la vague de hops et la chaine
; d'alarmes) : Sonnerie_Update est appelee par la boucle de jeu, Sonnerie_Reset
; par SkillCast_Reset et Sonnerie_ResetForNewCourse par le changement de cours.
; Rien a ajouter en revanche dans SkillCast_ArePostAnimationsDone : les deux
; phases sont deja attendues par leur propre $TCS_WAIT_CALL.
;
; Rendu du hop : un eleve assis est cuit dans le composite de sa table. Le hop
; sort donc sa table du cache le temps de la sequence (meme echappatoire que les
; US precedentes, cf. Render_DrawTableGroup) et n'est applique qu'aux couches de
; l'eleve : chaise, plateau et sac ne bougent pas.

;--- Constantes -------------------------------------------------------------

; $g_aSonnerieSkillIds est declare dans la section d'en-tete de main.au3 :
; SkillCast.au3, inclus avant ce module, y fait reference pour aiguiller vers
; Sonnerie_BuildCutscene.

; Le doigt leve : la frame 1 est tenue ce temps-la, puis la frame 2 est posee et
; FIGEE. Ce ne sont que deux poses, jouees par $TCS_ANIM_FRAME (instantane, il
; fige l'avancee du frame) et separees par un $TCS_WAIT.
;
; Ni $TCS_ANIM_ONCE ni $TCS_ANIM_RANGE ne conviennent : le premier repart de la
; frame 0, et le second AVALE sa frame de fin -- il la pose et rend la main dans
; la meme frame (TeacherCutscene.au3:1241-1243), on perdrait la pose finale
; (piege deja documente dans HypoGunAnim.au3).
Global Const $SONNERIE_FINGER_FRAME_MS = 150

; Duree de la replique, la meme que partout dans l'epic.
Global Const $SONNERIE_SAY_MS = 2000

; Le souffle, lance en meme temps que la replique. Memes reperes que « Grand
; nettoyage » : point de depart compte depuis l'ancre de TETE de James (celle que
; prennent tous les effets joues sur un personnage), devant lui, dans le sens ou
; il regarde. airWave descend lui-meme son lot de $CFG_AIRWAVE_OFFSET_Y, il n'y a
; pas de correction de hauteur a ajouter ici.
Global Const $SONNERIE_WIND_SFX = "assets/sounds/sfx/45__SFX_windShort.wav"
Global Const $SONNERIE_WIND_DIR = $FX_DIR_UP_RIGHT
Global Const $SONNERIE_WIND_OFFSET_X = 12
Global Const $SONNERIE_WIND_OFFSET_Y = 0

; Temps mort entre le geste et la sonnerie.
Global Const $SONNERIE_RING_DELAY_MS = 500

; La sonnerie : trois coups enchaines bout a bout.
Global Const $SONNERIE_ALARM_SFX = "assets/sounds/sfx/71__SFX_alarm.wav"
Global Const $SONNERIE_ALARM_COUNT = 3

; Plancher avant de tester la fin du coup en cours. Garde-fou, et non une
; cadence : sans lui, un Sound_PlaySfx sans effet (son non initialise, ou
; Game_IsMusicBlocked hors ecran de jeu) ferait s'effondrer les trois coups dans
; la meme frame. Il borne aussi le cout du sondage, Sound_IsSfxPlaying passant
; par un appel MCI bloquant.
Global Const $SONNERIE_ALARM_MIN_MS = 100

; Voile de flash plein ecran, memes valeurs que les flashs de « Sacrifice » et du
; « Fusil hypodermique ». Sous $CFG_FLASHBANG_MIN_FPS le voile est purement et
; simplement saute par Tween_FlashBang, garde-fou fidele au source : la sequence
; ne doit donc jamais dependre de lui pour etre lisible, et elle n'en depend pas
; -- la sonnerie s'entend et le sursaut se voit sans lui.
Global Const $SONNERIE_FLASH_ALPHA = 0.5
Global Const $SONNERIE_FLASH_MS = 200

; Hop d'un eleve : hauteur en px monde et duree d'un aller-retour complet (courbe
; sinus, pic a mi-parcours). Pas de composante horizontale, il est cueilli sur
; place (meme profil qu'« Exercice » et « Fusil hypodermique »).
Global Const $SONNERIE_HOP_PX = 3
Global Const $SONNERIE_HOP_MS = 220

; Fenetre dans laquelle le depart de CHAQUE eleve est tire, en ms depuis le debut
; de la phase. Pas de cadence : le tirage est independant d'un eleve a l'autre.
Global Const $SONNERIE_HOP_WINDOW_MS = 250

Global Const $SONNERIE_PI = 3.14159265358979

;--- Etat -------------------------------------------------------------------

; Phase des hops : instant de depart de chaque eleve (par place dans la file),
; correspondance table -> place, et fin de la phase (dernier depart + hop).
Global $g_aSonnerieHopStartMs[0]
Global $g_aSonnerieHopSlot[0]
Global $g_bSonnerieHopsActive = False
Global $g_fSonnerieHopsMs = 0
Global $g_iSonnerieHopsDurationMs = 0

; Chaine des coups d'alarme : nombre de coups deja lances et horloge du coup en
; cours.
Global $g_bSonnerieAlarmActive = False
Global $g_iSonnerieAlarmPlayed = 0
Global $g_fSonnerieAlarmMs = 0

; Eleves reveilles par la sonnerie, releves et sortis du sommeil au moment du hop.
; C'est cette liste que l'effet du skill rendra « Attentifs » quand il tombera,
; $ATTACK_FX_TO_LOSS_MS plus tard : « Endormi » ayant deja ete retire, plus rien
; ne dirait alors qui dormait. Le drapeau est distinct de la taille de la liste --
; une sonnerie qui ne reveille personne est armee avec une liste vide, et ne doit
; pas etre confondue avec l'absence de mise en scene.
Global $g_aSonnerieWokenStudents[0]
Global $g_bSonnerieWokenArmed = False

;--- Cinematique de James ---------------------------------------------------

Func Sonnerie_IsSkill($iSkillId)
    For $i = 0 To UBound($g_aSonnerieSkillIds) - 1
        If Int($g_aSonnerieSkillIds[$i]) = Int($iSkillId) Then Return True
    Next
    Return False
EndFunc

; Steps de la mise en scene, consommes par SkillCast_BuildCutscene. Les steps
; encadrants (application de l'effet, attente des animations, retour au tableau)
; sont les memes que la cinematique generique.
;
; La replique est ASYNCHRONE (col 3 = 1) et les deux steps qui suivent sont
; instantanes : le souffle et la premiere pose du doigt tombent donc sur la meme
; frame qu'elle, la bulle expirant seule pendant que la sequence avance.
;
; La sonnerie est attendue APRES l'application de l'effet : le reveil de la
; classe ne doit pas attendre la fin des trois coups (l'US le veut a la retombee
; des hops), mais James, lui, ne tourne pas les talons pendant que ca sonne.
Func Sonnerie_BuildCutscene($bFlipX)
    Local $aSteps[16][$TCS_COLS] = [ _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_ATTACK, 0, 0, 0, 0, 0], _
            [$TCS_FACE, 0, $bFlipX, 0, 0, 0, 0, 0], _
            [$TCS_SAY, L10n_Get("T_WakeUp"), $SONNERIE_SAY_MS, 1, 0, 0, 0, 0], _
            [$TCS_CALL, "Sonnerie_OnGesture", 0, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_FRAME, $JAMES_ANIM_FINGER, 1, 0, 0, $bFlipX, 0, 0], _
            [$TCS_WAIT, $SONNERIE_FINGER_FRAME_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_ANIM_FRAME, $JAMES_ANIM_FINGER, 2, 0, 0, $bFlipX, 0, 0], _
            [$TCS_WAIT, $SONNERIE_RING_DELAY_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "Sonnerie_OnRing", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "Sonnerie_AreHopsDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_WAIT, $ATTACK_FX_TO_LOSS_MS, 0, 0, 0, 0, 0, 0], _
            [$TCS_CALL, "SkillCast_ApplyPending", 0, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "Sonnerie_IsAlarmDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_WAIT_CALL, "SkillCast_ArePostAnimationsDone", $SKILL_CAST_WAIT_TIMEOUT_MS, 0, 0, 0, 0, 0], _
            [$TCS_MOVE_NODE, $SCENE_TYPE_SCHOOL, $SCHOOL_PATH_NODE_BACKBOARD, 0, 0, 0, 0, 0], _
            [$TCS_END, 0, 0, 0, 0, 0, 0, 0] _
            ]
    Return $aSteps
EndFunc

; Les points d'entree des steps CALL. Un step CALL passe TOUJOURS quatre
; arguments : ces fonctions les portent meme si elles n'en lisent aucun.

; Le souffle, lance avec la replique.
Func Sonnerie_OnGesture($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Sound_PlaySfx($SONNERIE_WIND_SFX)
    Sonnerie_PlayWind()
EndFunc

; La sonnerie : tout part sur la meme frame, le reveil compris.
Func Sonnerie_OnRing($iArg1 = 0, $iArg2 = 0, $iArg3 = 0, $iArg4 = 0)
    Gfx_PlayScreen($TCS_GFX_FLASH_BANG, -1, $SONNERIE_FLASH_ALPHA, $SONNERIE_FLASH_MS)
    Sonnerie_StartAlarm()
    Sonnerie_StartHops()
    Sonnerie_WakeSleepers()
EndFunc

; Step WAIT_CALL : vrai quand toute la classe est retombee.
Func Sonnerie_AreHopsDone()
    Return Not $g_bSonnerieHopsActive
EndFunc

; Step WAIT_CALL : vrai quand les trois coups ont fini de sonner.
Func Sonnerie_IsAlarmDone()
    Return Not $g_bSonnerieAlarmActive
EndFunc

; Vrai tant qu'une des deux phases du module joue. Non lu par
; SkillCast_ArePostAnimationsDone (chacune a son propre step d'attente), mais
; garde la porte ouverte et sert de garde-fou au module.
Func Sonnerie_IsActive()
    Return ($g_bSonnerieHopsActive Or $g_bSonnerieAlarmActive)
EndFunc

; Le souffle part devant James, a hauteur de son ancre de tete. Son offset X est
; compte dans le sens ou il regarde ; sa DIRECTION, elle, ne bouge pas. Couleur
; laissee a la SOURCE de l'effet, comme partout ailleurs.
Func Sonnerie_PlayWind()
    Local $iHeadX = 0
    Local $iHeadY = 0
    If Not Teacher_GetHeadAnchorWorldPoint($iHeadX, $iHeadY) Then Return

    Local $iWindX = $SONNERIE_WIND_OFFSET_X
    If $g_tScene[$SCENE_PROF_FLIP_X] Then $iWindX = -$iWindX

    Gfx_PlayAtWorld($TCS_GFX_AIRWAVE, $iHeadX + $iWindX, $iHeadY + $SONNERIE_WIND_OFFSET_Y, _
            $SONNERIE_WIND_DIR)
EndFunc

;--- Reveil de la classe ----------------------------------------------------

; Sort du sommeil tous les eleves endormis, sur la frame du hop : c'est la
; sonnerie qui reveille, pas l'effet du skill. La liste est retenue pour l'effet,
; qui tombera $ATTACK_FX_TO_LOSS_MS plus tard et posera « Attentif » sur elle --
; a cet instant plus rien ne dirait qui dormait.
;
; La resolution reprend celle du pipeline d'effets (State_IsStudentActive) et non
; celle du hop : un eleve battu sursaute mais ne se reveille pas, il n'a aucun
; etat a perdre.
Func Sonnerie_WakeSleepers()
    ReDim $g_aSonnerieWokenStudents[0]
    $g_bSonnerieWokenArmed = True
    If Not Scene_IsSchool() Then Return

    For $i = 0 To UBound($g_aStudents) - 1
        If Not State_IsStudentActive($i) Then ContinueLoop
        If Not Skills_IsSleepingStudent($i) Then ContinueLoop
        ReDim $g_aSonnerieWokenStudents[UBound($g_aSonnerieWokenStudents) + 1]
        $g_aSonnerieWokenStudents[UBound($g_aSonnerieWokenStudents) - 1] = $i
    Next

    For $i = 0 To UBound($g_aSonnerieWokenStudents) - 1
        State_RemoveActiveState($g_aSonnerieWokenStudents[$i], $SKILLS_STATE_SLEEPING)
    Next
EndFunc

; Rend la liste des eleves reveillés a l'effet du skill et la desarme (elle ne
; vaut que pour CETTE sonnerie). False quand la mise en scene n'a pas joue : la
; resolution directe du skill releve alors les dormeurs elle-meme.
Func Sonnerie_TakeWokenStudents(ByRef $aStudents)
    If Not $g_bSonnerieWokenArmed Then Return False

    $aStudents = $g_aSonnerieWokenStudents
    ReDim $g_aSonnerieWokenStudents[0]
    $g_bSonnerieWokenArmed = False
    Return True
EndFunc

;--- Chaine des coups d'alarme ----------------------------------------------

; Arme la chaine et lance le premier coup. Les deux suivants partiront chacun a
; la fin du precedent (cf. Sonnerie_UpdateAlarm).
Func Sonnerie_StartAlarm()
    Sound_PlaySfx($SONNERIE_ALARM_SFX)
    $g_iSonnerieAlarmPlayed = 1
    $g_fSonnerieAlarmMs = 0
    $g_bSonnerieAlarmActive = True
EndFunc

; Enchaine les coups bout a bout : des que le coup en cours ne sonne plus, le
; suivant part. Le plancher $SONNERIE_ALARM_MIN_MS evite a la fois de sonder MCI
; a chaque frame et de tout jouer d'un bloc si le son ne part pas du tout.
Func Sonnerie_UpdateAlarm()
    If Not $g_bSonnerieAlarmActive Then Return

    $g_fSonnerieAlarmMs += $g_tEngine[$ENGINE_DELTA_MS]
    If $g_fSonnerieAlarmMs < $SONNERIE_ALARM_MIN_MS Then Return
    If Sound_IsSfxPlaying($SONNERIE_ALARM_SFX) Then Return

    ; Le dernier coup vient de s'eteindre : la sonnerie est finie.
    If $g_iSonnerieAlarmPlayed >= $SONNERIE_ALARM_COUNT Then
        $g_bSonnerieAlarmActive = False
        $g_iSonnerieAlarmPlayed = 0
        $g_fSonnerieAlarmMs = 0
        Return
    EndIf

    Sound_PlaySfx($SONNERIE_ALARM_SFX)
    $g_iSonnerieAlarmPlayed += 1
    $g_fSonnerieAlarmMs = 0
EndFunc

;--- Vague de hops ----------------------------------------------------------

; Arme la vague. Le skill vise 'all_students', mais la file NE REJOUE PAS la
; resolution du pipeline de degats : l'US veut voir sursauter la classe entiere,
; eleves BATTUS COMPRIS. Le filtre est donc le seul drapeau $STUDENT_SEATED et
; non State_IsStudentActive, contrairement a toutes les autres mises en scene de
; l'epic -- c'est deliberé.
;
; Ce drapeau ecarte au passage, et gratuitement, ceux qui ne sont pas a leur
; place : retardataire, exclu, parti aux toilettes, ou debout au tableau. Le
; rendu, lui, sait deja dessiner un eleve battu hors cache
; (Render_DrawTableGroupDirect recoit son etat de defaite).
;
; Sans aucun eleve assis rien n'est joue -- l'effet, lui, reste applique.
Func Sonnerie_StartHops()
    Sonnerie_ResetHops()
    If Not Scene_IsSchool() Then Return

    Local $iTotal = UBound($g_aStudents)
    Local $aStudents[$iTotal + 1]
    Local $iCount = 0
    For $i = 0 To $iTotal - 1
        If Not $g_aStudents[$i][$STUDENT_SEATED] Then ContinueLoop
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
        $aStartMs[$i] = Random(0, $SONNERIE_HOP_WINDOW_MS, 1)
        If Int($aStartMs[$i]) > $iLastStartMs Then $iLastStartMs = Int($aStartMs[$i])
    Next

    $g_aSonnerieHopStartMs = $aStartMs
    $g_iSonnerieHopsDurationMs = $iLastStartMs + $SONNERIE_HOP_MS
    Sonnerie_BuildHopSlots($aStudents)

    $g_bSonnerieHopsActive = True
    $g_fSonnerieHopsMs = 0
EndFunc

; Table de correspondance table -> place dans la file, cuite une fois pour toutes :
; le rendu teste chaque table a chaque frame, il ne doit pas parcourir la file.
Func Sonnerie_BuildHopSlots(ByRef $aStudents)
    Local $iTables = UBound($g_aTables)
    ReDim $g_aSonnerieHopSlot[$iTables]
    For $i = 0 To $iTables - 1
        $g_aSonnerieHopSlot[$i] = -1
    Next

    For $i = 0 To UBound($aStudents) - 1
        Local $iStudent = Int($aStudents[$i])
        If $iStudent < 0 Or $iStudent >= UBound($g_aStudents) Then ContinueLoop

        Local $iTable = Scene_FindTableIndex(Int($g_aStudents[$iStudent][$STUDENT_ROW]), _
                Int($g_aStudents[$iStudent][$STUDENT_COL]))
        If $iTable < 0 Or $iTable >= $iTables Then ContinueLoop
        $g_aSonnerieHopSlot[$iTable] = $i
    Next
EndFunc

;--- Avancee par frame ------------------------------------------------------

Func Sonnerie_Update()
    Sonnerie_UpdateHops()
    Sonnerie_UpdateAlarm()
EndFunc

Func Sonnerie_UpdateHops()
    If Not $g_bSonnerieHopsActive Then Return
    If Not Scene_IsSchool() Then
        Sonnerie_ResetHops()
        Return
    EndIf

    $g_fSonnerieHopsMs += $g_tEngine[$ENGINE_DELTA_MS]
    If $g_fSonnerieHopsMs < $g_iSonnerieHopsDurationMs Then Return
    Sonnerie_ResetHops()
EndFunc

;--- Rendu du hop des eleves ------------------------------------------------

; True tant que la table porte un eleve en train de sauter : elle est alors
; dessinee en direct (hors cache de composite), le temps de son hop seulement.
; Plusieurs tables sautent en meme temps, les departs etant tires dans une meme
; fenetre.
Func Sonnerie_IsHoppingTable($iTableIndex)
    Return (Sonnerie_GetHopProgress($iTableIndex) >= 0)
EndFunc

; Decalage vertical, en pixels ECRAN, a appliquer aux couches de l'eleve de cette
; table (0 quand elle ne saute pas). Demi-sinus, sans composante horizontale :
; l'eleve est cueilli sur place. Arrondi signe : Int() tronque vers zero et
; ecraserait la moitie basse de la courbe (cf. issue #591).
Func Sonnerie_GetTableHopOffsetY($iTableIndex)
    Local $fProgress = Sonnerie_GetHopProgress($iTableIndex)
    If $fProgress < 0 Then Return 0

    Local $fScaled = -$SONNERIE_HOP_PX * Sin($SONNERIE_PI * $fProgress) * $WORLD_RENDER_SCALE
    If $fScaled >= 0 Then Return Int($fScaled + 0.5)
    Return -Int(-$fScaled + 0.5)
EndFunc

; Avancement du hop de l'eleve de cette table, dans [0, 1] -- ou -1 quand elle ne
; saute pas (hors sequence, table sans eleve de la file, ou hop pas encore commence
; / deja fini). Appelee par table ET par frame : le test de phase sort tout de
; suite hors sequence, et la file n'est jamais parcourue (correspondance cuite a
; l'armement).
Func Sonnerie_GetHopProgress($iTableIndex)
    If Not $g_bSonnerieHopsActive Then Return -1
    If $iTableIndex < 0 Or $iTableIndex >= UBound($g_aSonnerieHopSlot) Then Return -1

    Local $iSlot = Int($g_aSonnerieHopSlot[$iTableIndex])
    If $iSlot < 0 Then Return -1

    Local $fElapsed = $g_fSonnerieHopsMs - Int($g_aSonnerieHopStartMs[$iSlot])
    If $fElapsed < 0 Or $fElapsed >= $SONNERIE_HOP_MS Then Return -1
    Return ($fElapsed / $SONNERIE_HOP_MS)
EndFunc

;--- Reset ------------------------------------------------------------------

Func Sonnerie_ResetHops()
    ReDim $g_aSonnerieHopStartMs[0]
    ReDim $g_aSonnerieHopSlot[0]
    $g_bSonnerieHopsActive = False
    $g_fSonnerieHopsMs = 0
    $g_iSonnerieHopsDurationMs = 0
EndFunc

; Mise en scene finie ou soldee en cours de route : la classe retombe et la
; sonnerie se tait. Le son est coupe explicitement, sans quoi une cinematique
; interrompue laisserait l'alarme sonner par-dessus la suite.
Func Sonnerie_Reset()
    Sonnerie_ResetHops()

    If $g_bSonnerieAlarmActive Then Sound_StopSfx($SONNERIE_ALARM_SFX)
    $g_bSonnerieAlarmActive = False
    $g_iSonnerieAlarmPlayed = 0
    $g_fSonnerieAlarmMs = 0

    ; La liste ne vaut que pour la sonnerie qui l'a relevee. Une cinematique
    ; soldee entre le hop et l'application de l'effet laisse donc des eleves
    ; reveilles mais pas « Attentifs » : le reveil, lui, a bien eu lieu et n'est
    ; pas repris.
    ReDim $g_aSonnerieWokenStudents[0]
    $g_bSonnerieWokenArmed = False
EndFunc

; Nouveau cours : la vague vise l'ancienne classe, on la jette sans jouer.
Func Sonnerie_ResetForNewCourse()
    Sonnerie_Reset()
EndFunc
