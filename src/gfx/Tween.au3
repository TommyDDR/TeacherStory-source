#include-once
#include <GDIPlus.au3>
#include "Utils.au3"
#include "Renderer.au3"

; =====================================================================================
;  Tween.au3
;  Brique "tween" de BRIQUES-BLOQUANTES.md §7 : l'interpolateur de mt.deepnight.Tweenie,
;  son ordonnanceur de delais (Delayer.hx), et les OBJETS D'AFFICHAGE qu'ils animent.
;
;  POURQUOI LES DEUX MOITIES SONT DANS LE MEME FICHIER
;  ---------------------------------------------------
;  Un tween ne sert a rien sans quelque chose a animer, et les trois objets d'affichage
;  de Fx.hx (le voile de flashBang, la banniere de bigText, le sprite que blinkMC et
;  teint filtrent) ne bougent que par tween. Les separer creerait deux modules qui
;  s'appellent l'un l'autre - l'interpolateur pour ecrire les valeurs, les objets pour
;  enchainer les tweens de fin. Ils sont donc ensemble, comme Text.au3 tient a la fois le
;  cache de bitmaps et la cuisson des halos.
;
;  CE QUI SEPARE CETTE BRIQUE DE TOUTES LES AUTRES
;  -----------------------------------------------
;  AUCUN de ces effets n'emet de particule. Ils ne passent ni par le pool, ni par la
;  boucle chaude, ni par la chaine de glow : ils coutent zero par particule, et zero
;  quand aucun n'est actif. C'est pour cela que BRIQUES-BLOQUANTES annonce qu'ils
;  peuvent s'inserer sans risque de regression - le profiler ne doit rien voir bouger.
;
;  LE MODELE : DES RECETTES TYPEES, PAS DES CLOTURES
;  --------------------------------------------------
;  Le Haxe pose des callbacks (onEnd, onUpdateT) et le delayer prend une fonction. AutoIt
;  n'a pas de cloture, et Call() par frame est ce que PORTAGE-FX §5 range en dernier. La
;  meme reponse que pour l'onBounce de sand est reprise ici : chaque callback devient un
;  DISCRIMINANT lu au moment ou il se declenche - jamais dans une boucle. Quatre suffisent
;  pour les quatre effets portes, et ils sont enumeres plus bas ($TW_UPD_*, $TW_END_*,
;  $DLY_*).
;
;  L'ONSTART DE multiHits TOMBE SANS DISCRIMINANT DU TOUT, et c'est le cinquieme hook de
;  Fx.hx porte sans un seul Call() : son declenchement (delay = i*3 + rnd(0,2)) est CONNU
;  A L'EMISSION, l'emetteur inscrit donc directement le flash au delayer au lieu de le
;  faire porter par la particule. Aucun champ par particule n'a ete ajoute au pool.
;
;  LA BASE DE TEMPS EST CELLE DES PARTICULES : Tweenie tourne a baseFPS = 30, exactement
;  $CFG_SIM_FPS. Tween_Update() et Delayer_Update() recoivent donc le meme $fStep que
;  Particle_UpdateAndEmit(), et une duree en millisecondes de Fx.hx se convertit une fois
;  pour toutes en vitesse par frame Flash.
; =====================================================================================

; ---- Courbes (Tweenie.getInterpolateFunction) ---------------------------------------
; Les quatre seules dont les effets a porter aient besoin. TEase est le defaut du source.
Global Const $TW_LINEAR   = 0
Global Const $TW_EASE     = 1
Global Const $TW_EASE_IN  = 2
Global Const $TW_EASE_OUT = 3

; ---- Champ anime d'un objet d'affichage ---------------------------------------------
; $TW_FIELD_T n'existe pas cote Flash : c'est le {t:0.} anonyme de blink, blinkMC et
; teint, dont la seule utilite est de faire avancer un onUpdateT.
Global Const $TW_FIELD_X      = 0                  ; abscisse de l'objet
Global Const $TW_FIELD_ALPHA  = 1
Global Const $TW_FIELD_INNER_X = 2                 ; bmp.x : le bitmap DANS le wrapper
Global Const $TW_FIELD_T      = 3
Global Const $TW_FIELD_COUNT  = 4

; ---- Recettes de onUpdateT ------------------------------------------------------------
Global Const $TW_UPD_NONE  = 0
Global Const $TW_UPD_BLINK = 1                     ; blink / blinkMC : |sin(count*3.14*t)|
Global Const $TW_UPD_TEINT = 2                     ; teint   : ratio * sin(3.14*t)

; ---- Halos cuits de l'objet temoin -----------------------------------------------------
; blink et blinkMC posent le MEME |sin| sur des GlowFilter differents (2,2,5 contre 8,8,2,
; cf. le pave BLINK d'Utils.au3). Un flou cuit ne se reregle pas au blit : le temoin porte
; donc les deux bitmaps, cuits ensemble, et l'objet d'affichage designe celui qu'il veut.
Global Const $SI_GLOW_MC    = 0                    ; blinkMC : blur 8
Global Const $SI_GLOW_ISO   = 1                    ; blink   : blur 2
Global Const $SI_GLOW_COUNT = 2

; ---- Recettes de onEnd -----------------------------------------------------------------
Global Const $TW_END_NONE    = 0
Global Const $TW_END_KILL    = 1                   ; l'objet disparait (voile, temoin, banniere)
Global Const $TW_END_BIGTEXT = 2                   ; inscrit le delai d'attente de bigText

; ---- Recettes du delayer ----------------------------------------------------------------
Global Const $DLY_NONE           = 0
Global Const $DLY_BIGTEXT_WHITE  = 1               ; ColorTransform blanc + lancement du fondu
Global Const $DLY_FLASHBANG      = 2               ; l'onStart de multiHits ET de slices
Global Const $DLY_CROSSFADE_BACK = 3               ; le second fondu de crossFade

; ---- Objets d'affichage ------------------------------------------------------------------
Global Const $OVL_NONE   = 0
Global Const $OVL_VEIL   = 1                       ; man.flashBang
Global Const $OVL_BANNER = 2                       ; le wrapper de bigText
Global Const $OVL_STANDIN = 3                      ; l'objet filtre par blinkMC / teint
; Le voile des TROIS FONDUS. Meme trace que $OVL_VEIL - un quad plein buffer - mais un
; genre a part, et ce n'est pas cosmetique : le source cree un `new Sprite()` a chaque
; appel la ou flashBang reutilise man.flashBang, et les deux garde-fous de flashBang (la
; cadence, l'alpha deja en cours) ne doivent pas s'appliquer a un fondu. Overlay_Find du
; voile ne voit donc jamais un fondu, et reciproquement.
Global Const $OVL_FADE   = 4                       ; fadeIn / fadeOut / crossFade

; =====================================================================================
;  ETAT
; =====================================================================================

; ---- Tweens ---------------------------------------------------------------------------
Global $g_aiTwObj[$CFG_TWEEN_MAX]                  ; objet d'affichage vise, -1 = libre
Global $g_aiTwField[$CFG_TWEEN_MAX]
Global $g_afTwFrom[$CFG_TWEEN_MAX]
Global $g_afTwTo[$CFG_TWEEN_MAX]
Global $g_afTwSpeed[$CFG_TWEEN_MAX]                ; 1 / (duree_ms * baseFPS / 1000)
Global $g_afTwLn[$CFG_TWEEN_MAX]                   ; progression BRUTE, 0..1
Global $g_aiTwType[$CFG_TWEEN_MAX]
Global $g_aiTwUpdMode[$CFG_TWEEN_MAX]
Global $g_afTwUpdParam[$CFG_TWEEN_MAX]
Global $g_aiTwEndMode[$CFG_TWEEN_MAX]
Global $g_afTwEndParam[$CFG_TWEEN_MAX]
Global $g_iTwLiveCount = 0

; ---- Delais -------------------------------------------------------------------------
Global $g_aiDlyMode[$CFG_DELAYER_MAX]              ; $DLY_NONE = libre
Global $g_aiDlyObj[$CFG_DELAYER_MAX]
Global $g_afDlyLeft[$CFG_DELAYER_MAX]              ; frames Flash restantes
Global $g_afDlyParamA[$CFG_DELAYER_MAX]
Global $g_afDlyParamB[$CFG_DELAYER_MAX]
Global $g_iDlyLiveCount = 0

; ---- Objets d'affichage ---------------------------------------------------------------
Global $g_aiOvlKind[$CFG_OVERLAY_MAX]              ; $OVL_NONE = libre
Global $g_afOvlX[$CFG_OVERLAY_MAX]
Global $g_afOvlY[$CFG_OVERLAY_MAX]
Global $g_afOvlAlpha[$CFG_OVERLAY_MAX]
Global $g_afOvlInnerX[$CFG_OVERLAY_MAX]            ; banniere : bmp.x dans le wrapper
Global $g_afOvlT[$CFG_OVERLAY_MAX]                 ; le {t:0.} des deux effets de filtre
Global $g_aiOvlCore[$CFG_OVERLAY_MAX]              ; RGB du coeur (ou du voile)
Global $g_aiOvlShadow[$CFG_OVERLAY_MAX]            ; RGB de l'ombre portee (banniere)
Global $g_aiOvlGlow[$CFG_OVERLAY_MAX]              ; RGB du halo
Global $g_afOvlGlowAmp[$CFG_OVERLAY_MAX]           ; blink / blinkMC : |sin(...)|, 0 = pas de halo
; Les trois nombres du GlowFilter que blink et blinkMC ne partagent pas : le halo cuit a
; blitter, le facteur d'amplitude (le "1 *" ou "0.9 *" du source) et le strength.
Global $g_aiOvlGlowVar[$CFG_OVERLAY_MAX]           ; $SI_GLOW_*
Global $g_afOvlGlowMax[$CFG_OVERLAY_MAX]
Global $g_afOvlGlowGain[$CFG_OVERLAY_MAX]
Global $g_afOvlTint[$CFG_OVERLAY_MAX]              ; teint : le f de la colorisation
Global $g_bOvlWhite[$CFG_OVERLAY_MAX]              ; bigText : ColorTransform(+255,+255,+255)
Global $g_aiOvlBanner[$CFG_OVERLAY_MAX]            ; entree du cache de bannieres, -1 sinon
Global $g_iOvlLiveCount = 0

; ---- Cache de bannieres (bigText) -----------------------------------------------------
; Le source fait bmp.bitmapData.dispose() a la fin de l'effet ; ici les deux bitmaps
; agrandis sont GARDES, exactement comme les bitmaps de Text.au3 : la cle est le slot de
; cache de la chaine, et rejouer la meme banniere ne recuit rien. C'est la meme reponse
; que l'onKill de notes - le moteur partage une image immuable, il n'y a rien a liberer.
Global Const $TW_BANNER_MAX = 4
Global $g_aiBannerKey[$TW_BANNER_MAX]              ; slot de Text.au3, 0 = entree libre
Global $g_ahBannerCore[$TW_BANNER_MAX]             ; coeur agrandi x$CFG_BIGTEXT_SCALE
Global $g_aiBannerW[$TW_BANNER_MAX]
Global $g_aiBannerH[$TW_BANNER_MAX]
Global $g_ahBannerGlow[$TW_BANNER_MAX]             ; halo agrandi, 0 s'il n'y en a pas
Global $g_aiBannerGlowW[$TW_BANNER_MAX]
Global $g_aiBannerGlowH[$TW_BANNER_MAX]
Global $g_aiBannerGlowPad[$TW_BANNER_MAX]          ; debordement du halo, DEJA agrandi
Global $g_iBannerCount = 0

; ---- Objet temoin de blinkMC et de teint ------------------------------------------------
; La demo n'a pas de personnage a filtrer (cf. le pave TEINT / BLINKMC d'Utils.au3) : cet
; objet d'affichage RECONSTITUE est une frame de l'atlas, agrandie une fois pour toutes.
Global $g_hStandInBmp = 0
Global $g_iStandInW = 0
Global $g_iStandInH = 0
; Un halo cuit par rayon de flou demande ($SI_GLOW_*), pas un seul.
Global $g_ahStandInGlow[$SI_GLOW_COUNT]
Global $g_aiStandInGlowW[$SI_GLOW_COUNT]
Global $g_aiStandInGlowH[$SI_GLOW_COUNT]
Global $g_aiStandInGlowPad[$SI_GLOW_COUNT]
Global $g_bStandInTried = False                    ; cuisson tentee (reussie ou non)

; Cadence courante, pour le garde-fou fps<20 de flashBang. Posee par le moteur a chaque
; frame : le voile plein ecran est ce qui coute le plus cher a composer, et le source
; refuse de le declencher quand la machine peine deja.
Global $g_fTweenFps = $CFG_FPS

; =====================================================================================
;  CYCLE DE VIE
; =====================================================================================

Func Tween_Startup()
	Tween_Clear()
	Utils_RegisterDisposer("Tween_Dispose")
EndFunc   ;==>Tween_Startup

; Vide tweens, delais et objets d'affichage SANS liberer les bitmaps caches : ceux-ci
; survivent a un vidage de scene, comme le cache de Text.au3.
Func Tween_Clear()
	For $i = 0 To $CFG_TWEEN_MAX - 1
		$g_aiTwObj[$i] = -1
	Next
	For $i = 0 To $CFG_DELAYER_MAX - 1
		$g_aiDlyMode[$i] = $DLY_NONE
	Next
	For $i = 0 To $CFG_OVERLAY_MAX - 1
		$g_aiOvlKind[$i] = $OVL_NONE
	Next
	$g_iTwLiveCount = 0
	$g_iDlyLiveCount = 0
	$g_iOvlLiveCount = 0
EndFunc   ;==>Tween_Clear

; Ce qui vit dans la brique "tween", tous compteurs confondus. Sert au test de repos
; du moteur (Engine_IsIdle) : un delai en attente n'affiche rien mais fera naitre un
; objet plus tard, il compte donc autant qu'un voile visible.
Func Tween_GetCount()
	Return $g_iTwLiveCount + $g_iDlyLiveCount + $g_iOvlLiveCount
EndFunc   ;==>Tween_GetCount

; Idempotent et independant de l'ordre, comme tous les disposers (PORTAGE-FX §3.8).
Func Tween_Dispose()
	Tween_Clear()
	For $i = 0 To $TW_BANNER_MAX - 1
		If $g_ahBannerCore[$i] <> 0 Then
			_GDIPlus_ImageDispose($g_ahBannerCore[$i])
			$g_ahBannerCore[$i] = 0
		EndIf
		If $g_ahBannerGlow[$i] <> 0 Then
			_GDIPlus_ImageDispose($g_ahBannerGlow[$i])
			$g_ahBannerGlow[$i] = 0
		EndIf
		$g_aiBannerKey[$i] = 0
	Next
	$g_iBannerCount = 0

	If $g_hStandInBmp <> 0 Then
		_GDIPlus_ImageDispose($g_hStandInBmp)
		$g_hStandInBmp = 0
	EndIf
	For $i = 0 To $SI_GLOW_COUNT - 1
		If $g_ahStandInGlow[$i] <> 0 Then
			_GDIPlus_ImageDispose($g_ahStandInGlow[$i])
			$g_ahStandInGlow[$i] = 0
		EndIf
	Next
	$g_bStandInTried = False
EndFunc   ;==>Tween_Dispose

; Cadence mesuree, pour le garde-fou de flashBang.
Func Tween_SetFps($fFps)
	$g_fTweenFps = $fFps
EndFunc   ;==>Tween_SetFps

; =====================================================================================
;  INTERPOLATION
; =====================================================================================

; Bezier cubique de Tweenie, sur la progression normalisee.
Func Tween_Bezier($fT, $fP0, $fP1, $fP2, $fP3)
	Local $fU = 1 - $fT
	Return $fU * $fU * $fU * $fP0 + 3 * $fT * $fU * $fU * $fP1 + _
			3 * $fT * $fT * $fU * $fP2 + $fT * $fT * $fT * $fP3
EndFunc   ;==>Tween_Bezier

Func Tween_Interpolate($iType, $fT)
	Switch $iType
		Case $TW_LINEAR
			Return $fT
		Case $TW_EASE_IN
			Return Tween_Bezier($fT, 0, 0, 0.5, 1)
		Case $TW_EASE_OUT
			Return Tween_Bezier($fT, 0, 0.5, 1, 1)
		Case Else                                  ; TEase, le defaut du source
			Return Tween_Bezier($fT, 0, 0, 1, 1)
	EndSwitch
EndFunc   ;==>Tween_Interpolate

; =====================================================================================
;  TWEENS
; =====================================================================================

; create(objet, champ, cible, type, duree_ms) de Tweenie. Rend l'index du tween, ou -1.
;
; Comme le source, un tween deja pose sur le MEME couple (objet, champ) est remplace sans
; que ses callbacks soient appeles. Le raffinement de Tweenie qui transforme un TEase en
; TEaseOut dans ce cas n'est pas reproduit : aucun des quatre effets portes ne re-cree un
; tween sur un champ deja anime.
Func Tween_Create($iObj, $iField, $fTo, $iType = $TW_EASE, $fDurationMs = 1000)
	If $iObj < 0 Or $iObj >= $CFG_OVERLAY_MAX Then Return -1
	If $g_aiOvlKind[$iObj] = $OVL_NONE Then Return -1
	If $fDurationMs <= 0 Then $fDurationMs = 1000   ; DEFAULT_DURATION de Tweenie

	Local $iAt = -1
	For $i = 0 To $CFG_TWEEN_MAX - 1
		If $g_aiTwObj[$i] = $iObj And $g_aiTwField[$i] = $iField Then
			$iAt = $i                              ; on ecrase le precedent
			ExitLoop
		EndIf
		If $g_aiTwObj[$i] < 0 And $iAt < 0 Then $iAt = $i
	Next
	If $iAt < 0 Then Return -1                     ; table pleine : l'effet perd son tween

	If $g_aiTwObj[$iAt] < 0 Then $g_iTwLiveCount += 1
	$g_aiTwObj[$iAt] = $iObj
	$g_aiTwField[$iAt] = $iField
	$g_afTwFrom[$iAt] = Tween_GetField($iObj, $iField)
	$g_afTwTo[$iAt] = $fTo
	$g_afTwSpeed[$iAt] = 1 / ($fDurationMs * $CFG_SIM_FPS / 1000)
	$g_afTwLn[$iAt] = 0
	$g_aiTwType[$iAt] = $iType
	$g_aiTwUpdMode[$iAt] = $TW_UPD_NONE
	$g_afTwUpdParam[$iAt] = 0
	$g_aiTwEndMode[$iAt] = $TW_END_NONE
	$g_afTwEndParam[$iAt] = 0
	Return $iAt
EndFunc   ;==>Tween_Create

; onUpdateT : la recette appelee A CHAQUE PAS avec la progression BRUTE (cf. le pave
; TWEEN d'Utils.au3 - ce n'est PAS la valeur interpolee).
Func Tween_SetUpdate($iTween, $iMode, $fParam = 0)
	If $iTween < 0 Then Return
	$g_aiTwUpdMode[$iTween] = $iMode
	$g_afTwUpdParam[$iTween] = $fParam
EndFunc   ;==>Tween_SetUpdate

; onEnd : la recette appelee UNE fois, quand la progression atteint 1.
Func Tween_SetEnd($iTween, $iMode, $fParam = 0)
	If $iTween < 0 Then Return
	$g_aiTwEndMode[$iTween] = $iMode
	$g_afTwEndParam[$iTween] = $fParam
EndFunc   ;==>Tween_SetEnd

; killWithoutCallbacks(objet) : oublie tous les tweens d'un objet, sans rien appeler.
Func Tween_KillObject($iObj)
	For $i = 0 To $CFG_TWEEN_MAX - 1
		If $g_aiTwObj[$i] = $iObj Then
			$g_aiTwObj[$i] = -1
			$g_iTwLiveCount -= 1
		EndIf
	Next
EndFunc   ;==>Tween_KillObject

; terminate(objet) de Tweenie : chaque tween de l'objet saute a sa valeur finale, son
; onUpdateT est appele avec 1 et son onEnd se declenche. C'est ce que flashBang fait avant
; de relancer un flash - sans quoi le tween precedent continuerait a eteindre le voile
; qu'on vient de rallumer.
Func Tween_TerminateObject($iObj)
	For $i = 0 To $CFG_TWEEN_MAX - 1
		If $g_aiTwObj[$i] <> $iObj Then ContinueLoop
		Tween_Finish($i)
	Next
EndFunc   ;==>Tween_TerminateObject

; Pose la valeur finale, joue les deux callbacks, libere le slot.
Func Tween_Finish($iTween)
	Local $iObj = $g_aiTwObj[$iTween]
	Local $iEnd = $g_aiTwEndMode[$iTween]
	Local $fEndParam = $g_afTwEndParam[$iTween]

	Tween_SetField($iObj, $g_aiTwField[$iTween], _
			$g_afTwFrom[$iTween] + ($g_afTwTo[$iTween] - $g_afTwFrom[$iTween]) * _
			Tween_Interpolate($g_aiTwType[$iTween], 1))
	Tween_RunUpdate($g_aiTwUpdMode[$iTween], $iObj, $g_afTwUpdParam[$iTween], 1)

	; Le slot est libere AVANT la recette de fin : celle-ci peut creer un tween sur le
	; meme objet (c'est tout l'enchainement de bigText) et doit pouvoir reprendre ce slot.
	$g_aiTwObj[$iTween] = -1
	$g_iTwLiveCount -= 1
	Tween_RunEnd($iEnd, $iObj, $fEndParam)
EndFunc   ;==>Tween_Finish

; Un pas de Tweenie.update(), en frames Flash.
Func Tween_Update($fStep)
	If $g_iTwLiveCount = 0 Then Return
	Local $fLn, $iObj
	For $i = 0 To $CFG_TWEEN_MAX - 1
		$iObj = $g_aiTwObj[$i]
		If $iObj < 0 Then ContinueLoop

		$fLn = $g_afTwLn[$i] + $g_afTwSpeed[$i] * $fStep
		$g_afTwLn[$i] = $fLn
		If $fLn < 1 Then
			Tween_SetField($iObj, $g_aiTwField[$i], $g_afTwFrom[$i] + _
					($g_afTwTo[$i] - $g_afTwFrom[$i]) * Tween_Interpolate($g_aiTwType[$i], $fLn))
			Tween_RunUpdate($g_aiTwUpdMode[$i], $iObj, $g_afTwUpdParam[$i], $fLn)
		Else
			Tween_Finish($i)
		EndIf
	Next
EndFunc   ;==>Tween_Update

; ---- Les deux tables de recettes -----------------------------------------------------

; onUpdateT. $fT est la progression BRUTE.
Func Tween_RunUpdate($iMode, $iObj, $fParam, $fT)
	Switch $iMode
		Case $TW_UPD_BLINK
			; mc.filters = [ GlowFilter(col, 1 * abs(sin(count*3.14*t)), 8,8,2) ] chez
			; blinkMC, et 0.9 * ... avec un flou de 2 chez blink : SEUL le facteur
			; d'amplitude differe ici, le rayon et le strength sont portes par l'objet.
			; A t = 1 le source vide les filtres : l'amplitude tombe a zero, et l'objet
			; temoin disparait par la recette de fin.
			If $fT < 1 Then
				$g_afOvlGlowAmp[$iObj] = $g_afOvlGlowMax[$iObj] * _
						Abs(Sin($fParam * $CFG_BLINK_PI * $fT))
			Else
				$g_afOvlGlowAmp[$iObj] = 0
			EndIf
		Case $TW_UPD_TEINT
			; f = ratio * sin(t*3.14), puis colorize(col, f, 1-f).
			If $fT < 1 Then
				$g_afOvlTint[$iObj] = $fParam * Sin($fT * $CFG_BLINK_PI)
			Else
				$g_afOvlTint[$iObj] = 0
			EndIf
	EndSwitch
EndFunc   ;==>Tween_RunUpdate

; onEnd.
Func Tween_RunEnd($iMode, $iObj, $fParam)
	Switch $iMode
		Case $TW_END_KILL
			Overlay_Free($iObj)
		Case $TW_END_BIGTEXT
			; man.delayer.add(..., duration) : l'attente avant le blanchiment et le fondu.
			Delayer_Add($DLY_BIGTEXT_WHITE, $iObj, $fParam)
	EndSwitch
EndFunc   ;==>Tween_RunEnd

; =====================================================================================
;  DELAYER
;  Delayer.hx compte en FRAMES (t = now + ms/1000*fps, now++ a chaque update) : le delai
;  est donc stocke en frames Flash et decremente du meme $fStep que tout le reste.
; =====================================================================================

Func Delayer_Add($iMode, $iObj, $fMs, $fParamA = 0, $fParamB = 0)
	Return Delayer_AddFrames($iMode, $iObj, $fMs * $CFG_SIM_FPS / 1000, $fParamA, $fParamB)
EndFunc   ;==>Delayer_Add

; addFrame() de Delayer : le delai est deja en frames Flash. C'est cette entree qu'utilise
; l'onStart de multiHits, dont le declenchement est un delai de particule (i*3 + rnd(0,2)).
Func Delayer_AddFrames($iMode, $iObj, $fFrames, $fParamA = 0, $fParamB = 0)
	For $i = 0 To $CFG_DELAYER_MAX - 1
		If $g_aiDlyMode[$i] <> $DLY_NONE Then ContinueLoop
		$g_aiDlyMode[$i] = $iMode
		$g_aiDlyObj[$i] = $iObj
		$g_afDlyLeft[$i] = $fFrames
		$g_afDlyParamA[$i] = $fParamA
		$g_afDlyParamB[$i] = $fParamB
		$g_iDlyLiveCount += 1
		Return $i
	Next
	Return -1                                      ; table pleine : le delai est perdu
EndFunc   ;==>Delayer_Add

Func Delayer_Update($fStep)
	If $g_iDlyLiveCount = 0 Then Return
	Local $iMode, $iObj, $fA, $fB
	For $i = 0 To $CFG_DELAYER_MAX - 1
		If $g_aiDlyMode[$i] = $DLY_NONE Then ContinueLoop
		$g_afDlyLeft[$i] -= $fStep
		If $g_afDlyLeft[$i] > 0 Then ContinueLoop

		; Le slot est libere AVANT la recette : celle-ci peut en reprendre un.
		$iMode = $g_aiDlyMode[$i]
		$iObj = $g_aiDlyObj[$i]
		$fA = $g_afDlyParamA[$i]
		$fB = $g_afDlyParamB[$i]
		$g_aiDlyMode[$i] = $DLY_NONE
		$g_iDlyLiveCount -= 1

		Switch $iMode
			Case $DLY_BIGTEXT_WHITE
				; bmp.transform.colorTransform = ColorTransform(1,1,1,1, 255,255,255) :
				; les trois couches saturent en blanc, halo et ombre compris - le
				; colorTransform porte sur le bitmap APLATI, pas sur le seul coeur.
				If $g_aiOvlKind[$iObj] = $OVL_BANNER Then
					$g_bOvlWhite[$iObj] = True
					; tw.create(wrapper, "alpha", 0, 400) : sans type, donc TEase.
					Tween_SetEnd(Tween_Create($iObj, $TW_FIELD_ALPHA, 0, $TW_EASE, _
							$CFG_BIGTEXT_FADE_MS), $TW_END_KILL)
				EndIf
			Case $DLY_FLASHBANG
				; L'onStart de multiHits et de slices, inscrit a l'emission (cf. le pave
				; en tete).
				Tween_FlashBang($fA, $fB)
			Case $DLY_CROSSFADE_BACK
				; crossFade : le retour, inscrit a gapDuration + fadeDuration - donc mesure
				; depuis le DEBUT du premier fondu, pas depuis sa fin.
				;
				; Le genre est reverifie : un pave num. - entre-temps a pu liberer le voile
				; et un autre effet reprendre son slot. Sans ce test, le retour eteindrait
				; l'objet du voisin.
				If $g_aiOvlKind[$iObj] = $OVL_FADE Then _
						Tween_SetEnd(Tween_Create($iObj, $TW_FIELD_ALPHA, 0, $TW_EASE, $fA), _
						$TW_END_KILL)
		EndSwitch
	Next
EndFunc   ;==>Delayer_Update

; =====================================================================================
;  OBJETS D'AFFICHAGE
; =====================================================================================

Func Overlay_Alloc($iKind)
	For $i = 0 To $CFG_OVERLAY_MAX - 1
		If $g_aiOvlKind[$i] <> $OVL_NONE Then ContinueLoop
		$g_aiOvlKind[$i] = $iKind
		$g_afOvlX[$i] = 0
		$g_afOvlY[$i] = 0
		$g_afOvlAlpha[$i] = 1
		$g_afOvlInnerX[$i] = 0
		$g_afOvlT[$i] = 0
		$g_aiOvlCore[$i] = 0xFFFFFF
		$g_aiOvlShadow[$i] = 0xFFFFFF
		$g_aiOvlGlow[$i] = 0xFFFFFF
		$g_afOvlGlowAmp[$i] = 0
		; Les defauts sont ceux de blinkMC : blink les remplace par Tween_SetStandInGlow.
		$g_aiOvlGlowVar[$i] = $SI_GLOW_MC
		$g_afOvlGlowMax[$i] = $CFG_BLINKMC_ALPHA
		$g_afOvlGlowGain[$i] = $CFG_BLINKMC_GLOW_GAIN
		$g_afOvlTint[$i] = 0
		$g_bOvlWhite[$i] = False
		$g_aiOvlBanner[$i] = -1
		$g_iOvlLiveCount += 1
		Return $i
	Next
	Return -1
EndFunc   ;==>Overlay_Alloc

; Retire l'objet de la scene. Ses bitmaps ne sont PAS liberes : ils appartiennent au cache
; de bannieres ou au temoin, tous deux partages (cf. le pave du cache).
Func Overlay_Free($iObj)
	If $iObj < 0 Or $iObj >= $CFG_OVERLAY_MAX Then Return
	If $g_aiOvlKind[$iObj] = $OVL_NONE Then Return
	Tween_KillObject($iObj)
	$g_aiOvlKind[$iObj] = $OVL_NONE
	$g_iOvlLiveCount -= 1
EndFunc   ;==>Overlay_Free

; Premier objet vivant d'un genre donne, ou -1. Le voile est unique par construction :
; c'est man.flashBang, un seul Bitmap pour tout le jeu.
Func Overlay_Find($iKind)
	For $i = 0 To $CFG_OVERLAY_MAX - 1
		If $g_aiOvlKind[$i] = $iKind Then Return $i
	Next
	Return -1
EndFunc   ;==>Overlay_Find

Func Tween_GetField($iObj, $iField)
	Switch $iField
		Case $TW_FIELD_X
			Return $g_afOvlX[$iObj]
		Case $TW_FIELD_ALPHA
			Return $g_afOvlAlpha[$iObj]
		Case $TW_FIELD_INNER_X
			Return $g_afOvlInnerX[$iObj]
		Case Else
			Return $g_afOvlT[$iObj]
	EndSwitch
EndFunc   ;==>Tween_GetField

Func Tween_SetField($iObj, $iField, $fValue)
	Switch $iField
		Case $TW_FIELD_X
			$g_afOvlX[$iObj] = $fValue
		Case $TW_FIELD_ALPHA
			$g_afOvlAlpha[$iObj] = $fValue
		Case $TW_FIELD_INNER_X
			$g_afOvlInnerX[$iObj] = $fValue
		Case Else
			$g_afOvlT[$iObj] = $fValue
	EndSwitch
EndFunc   ;==>Tween_SetField

; =====================================================================================
;  LE VOILE : Fx.flashBang(alpha, duration)
;
;  Transcription complete dans le pave FLASHBANG d'Utils.au3. Les deux garde-fous du
;  source sont ici, le troisieme (man.cm.turbo) est un reglage de qualite du jeu que la
;  demo n'a pas.
; =====================================================================================
Func Tween_FlashBang($fAlpha, $fDurationMs)
	If $g_fTweenFps < $CFG_FLASHBANG_MIN_FPS Then Return   ; if( man.fps<20 ) return

	Local $iObj = Overlay_Find($OVL_VEIL)
	If $iObj >= 0 Then
		; if( spr.visible && spr.alpha>alpha ) return : un flash faible n'ecrase pas un
		; flash fort deja en cours. multiHits en declenche un par impact.
		If $g_afOvlAlpha[$iObj] > $fAlpha Then Return
		Tween_TerminateObject($iObj)               ; man.tw.terminate(spr)
		; Le tween d'extinction porte $TW_END_KILL : terminate() vient donc de liberer
		; l'objet. Le Free ci-dessous ne sert que si la table de tweens etait pleine au
		; moment du flash precedent - sans lui, le voile resterait allume pour toujours.
		Overlay_Free($iObj)
	EndIf

	$iObj = Overlay_Alloc($OVL_VEIL)
	If $iObj < 0 Then Return
	$g_aiOvlCore[$iObj] = $CFG_FLASHBANG_COLOR
	$g_afOvlAlpha[$iObj] = $fAlpha

	; tw.create(spr, "alpha", 0, TEaseIn, duration).onEnd = spr.visible = false
	Tween_SetEnd(Tween_Create($iObj, $TW_FIELD_ALPHA, 0, $TW_EASE_IN, $fDurationMs), $TW_END_KILL)
EndFunc   ;==>Tween_FlashBang

; =====================================================================================
;  LES TROIS FONDUS : Fx.fadeIn, Fx.fadeOut et Fx.crossFade
;
;  Transcription complete dans le pave FADEIN / FADEOUT / CROSSFADE d'Utils.au3. Les trois
;  posent le MEME objet - un quad plein buffer, genre $OVL_FADE - et ne different que par
;  le sens de leur tween et par ce qui se passe a la fin.
;
;  AUCUN GARDE-FOU ICI, contrairement a flashBang : le source n'en pose pas (hors turbo,
;  qui est un reglage de qualite que la demo n'a pas). Un fondu s'empile donc sur un autre,
;  et c'est ce que fait le jeu quand deux transitions se suivent.
; =====================================================================================

; fadeIn(col, duration) : le voile nait OPAQUE et s'efface, puis disparait.
Func Tween_FadeIn($iRgb, $fDurationMs)
	Local $iObj = Overlay_Alloc($OVL_FADE)
	If $iObj < 0 Then Return
	$g_aiOvlCore[$iObj] = $iRgb
	$g_afOvlAlpha[$iObj] = 1                       ; beginFill(col,1), spr.alpha implicite

	; tw.create(spr, "alpha", 0, TEase, duration).onEnd = removeChild(spr)
	Tween_SetEnd(Tween_Create($iObj, $TW_FIELD_ALPHA, 0, $TW_EASE, $fDurationMs), $TW_END_KILL)
EndFunc   ;==>Tween_FadeIn

; Le voile colore de Manager.ring (issue #1138) : beginFill(col, alpha), puis
; tw.create(s, "alpha", 0, duration) -- le fadeIn ci-dessus, a l'opacite de depart
; pres. Le source le pose en BlendMode.ADD ; il est compose ici en SourceOver,
; comme le voile de flashBang (cf. le pave TRACE).
Func Tween_ColorVeil($iRgb, $fAlpha, $fDurationMs)
	Local $iObj = Overlay_Alloc($OVL_FADE)
	If $iObj < 0 Then Return
	$g_aiOvlCore[$iObj] = $iRgb
	$g_afOvlAlpha[$iObj] = $fAlpha

	Tween_SetEnd(Tween_Create($iObj, $TW_FIELD_ALPHA, 0, $TW_EASE, $fDurationMs), $TW_END_KILL)
EndFunc   ;==>Tween_ColorVeil

; fadeOut(col, duration) : le voile nait TRANSPARENT et s'opacifie - et il RESTE. Le source
; ne pose aucun onEnd : dans le jeu, la scene change dessous. Le pave num. - le retire.
Func Tween_FadeOut($iRgb, $fDurationMs)
	Local $iObj = Overlay_Alloc($OVL_FADE)
	If $iObj < 0 Then Return
	$g_aiOvlCore[$iObj] = $iRgb
	$g_afOvlAlpha[$iObj] = 0                       ; spr.alpha = 0

	Tween_Create($iObj, $TW_FIELD_ALPHA, 1, $TW_EASE, $fDurationMs)
EndFunc   ;==>Tween_FadeOut

; crossFade(col, fadeDuration, gapDuration) : le fondu de fadeOut, puis le retour inscrit
; au delayer. Le delai est gapDuration + fadeDuration, mesure depuis MAINTENANT.
Func Tween_CrossFade($iRgb, $fFadeMs, $fGapMs)
	Local $iObj = Overlay_Alloc($OVL_FADE)
	If $iObj < 0 Then Return
	$g_aiOvlCore[$iObj] = $iRgb
	$g_afOvlAlpha[$iObj] = 0

	Tween_Create($iObj, $TW_FIELD_ALPHA, 1, $TW_EASE, $fFadeMs)
	; La duree du second fondu voyage en parametre A du delai (cf. Delayer_Update).
	Delayer_Add($DLY_CROSSFADE_BACK, $iObj, $fGapMs + $fFadeMs, $fFadeMs)
EndFunc   ;==>Tween_CrossFade

; =====================================================================================
;  LA BANNIERE : Fx.bigText(str, col, duration)
;
;  Transcription complete dans le pave BIGTEXT d'Utils.au3 : les trois couches, les deux
;  tweens paralleles, l'attente et le blanchiment y sont detailles, ainsi que les deux
;  ecarts assumes (le DropShadowFilter interieur, et le halo cuit sur les glyphes seuls).
;
;  $iTextSlot vient de Text_GetSlot : c'est l'emetteur qui rasterise la chaine, comme pour
;  les six effets de texte, et ce module ne fait qu'en agrandir les bitmaps.
; =====================================================================================
Func Tween_BigText($iTextSlot, $iCoreRgb, $iShadowRgb, $iGlowRgb, $fHoldMs)
	Local $iBanner = Tween_GetBanner($iTextSlot)
	If $iBanner < 0 Then Return -1

	; Une seule banniere a la fois : rejouer l'effet remplace la precedente. Le source
	; empilerait deux wrappers ; ils se recouvriraient exactement au bout de 200 ms.
	Local $iOld = Overlay_Find($OVL_BANNER)
	If $iOld >= 0 Then Overlay_Free($iOld)

	Local $iObj = Overlay_Alloc($OVL_BANNER)
	If $iObj < 0 Then Return -1

	$g_aiOvlBanner[$iObj] = $iBanner
	$g_aiOvlCore[$iObj] = $iCoreRgb
	$g_aiOvlShadow[$iObj] = $iShadowRgb
	$g_aiOvlGlow[$iObj] = $iGlowRgb
	; wrapper.x vaut 0 a la creation (le defaut d'un Sprite), wrapper.y est fixe.
	$g_afOvlX[$iObj] = 0
	$g_afOvlY[$iObj] = Int($CFG_LOGICAL_HEIGHT * $CFG_BIGTEXT_Y_RATIO)
	; bmp.x = Std.int(-bmp.width*0.5), largeur DEJA agrandie (Flash lit bmp.width apres
	; la mise a l'echelle).
	$g_afOvlInnerX[$iObj] = Int(-$g_aiBannerW[$iBanner] * 0.5)

	; tw.create(bmp, "x", bmp.x+20, TEaseOut, 1500) : une derive lente, sur le BITMAP.
	Tween_Create($iObj, $TW_FIELD_INNER_X, $g_afOvlInnerX[$iObj] + $CFG_BIGTEXT_DRIFT_X, _
			$TW_EASE_OUT, $CFG_BIGTEXT_DRIFT_MS)

	; tw.create(wrapper, "x", Std.int(WID*0.5), TLinear, 200).onEnd = delayer.add(...)
	Tween_SetEnd(Tween_Create($iObj, $TW_FIELD_X, _
			Int($CFG_LOGICAL_WIDTH * $CFG_BIGTEXT_X_RATIO), $TW_LINEAR, $CFG_BIGTEXT_SLIDE_MS), _
			$TW_END_BIGTEXT, $fHoldMs)
	Return $iObj
EndFunc   ;==>Tween_BigText

; Entree de cache des deux bitmaps agrandis d'une chaine, en les cuisant au besoin. -1 si
; la chaine n'a pas de bitmap ou si le cache est plein.
;
; L'AGRANDISSEMENT EST CUIT, JAMAIS FAIT PAR FRAME (invariant §3.1) et il passe par la
; boucle de pixels de Sprite.au3 plutot que par GDI+ : c'est le voisin le plus proche que
; Flash applique a un Bitmap a smoothing = false, et son cout est proportionnel a la
; surface au lieu d'etre le cout fixe du redimensionneur GDI+.
Func Tween_GetBanner($iTextSlot)
	If $iTextSlot <= 0 Then Return -1
	For $i = 0 To $TW_BANNER_MAX - 1
		If $g_aiBannerKey[$i] = $iTextSlot Then Return $i
	Next
	If $g_iBannerCount >= $TW_BANNER_MAX Then Return -1

	Local $iCoreW = $g_aiTextW[$iTextSlot], $iCoreH = $g_aiTextH[$iTextSlot]
	Local $aPix = Sprite_ReadPixels($g_ahTextBmp[$iTextSlot], $iCoreW, $iCoreH)
	If Not IsArray($aPix) Then Return -1

	Local $iW = 0, $iH = 0
	Local $hCore = Sprite_BakeTransformed($aPix, $iCoreW, $iCoreH, $CFG_BIGTEXT_SCALE, 0, $iW, $iH)
	If $hCore = 0 Then Return -1

	Local $iSlot = $g_iBannerCount
	$g_aiBannerKey[$iSlot] = $iTextSlot
	$g_ahBannerCore[$iSlot] = $hCore
	$g_aiBannerW[$iSlot] = $iW
	$g_aiBannerH[$iSlot] = $iH
	$g_ahBannerGlow[$iSlot] = 0
	$g_iBannerCount += 1

	; Le halo est cuit par Text.au3 dans l'espace du CHAMP, puis agrandi comme le coeur :
	; c'est bien ce que fait Flash, qui applique les filtres au champ AVANT de mettre le
	; bitmap aplati a l'echelle. Le flou est donc lui aussi en pixels de 5x5.
	Local $hGlowSrc = $g_ahTextGlowBmp[$iTextSlot]
	If $hGlowSrc <> 0 Then
		Local $iGSrcW = $g_aiTextGlowW[$iTextSlot], $iGSrcH = $g_aiTextGlowH[$iTextSlot]
		Local $aGlowPix = Sprite_ReadPixels($hGlowSrc, $iGSrcW, $iGSrcH)
		If IsArray($aGlowPix) Then
			Local $iGW = 0, $iGH = 0
			Local $hGlow = Sprite_BakeTransformed($aGlowPix, $iGSrcW, $iGSrcH, _
					$CFG_BIGTEXT_SCALE, 0, $iGW, $iGH)
			If $hGlow <> 0 Then
				$g_ahBannerGlow[$iSlot] = $hGlow
				$g_aiBannerGlowW[$iSlot] = $iGW
				$g_aiBannerGlowH[$iSlot] = $iGH
				$g_aiBannerGlowPad[$iSlot] = $g_aiTextGlowPad[$iTextSlot] * $CFG_BIGTEXT_SCALE
			EndIf
		EndIf
	EndIf
	Return $iSlot
EndFunc   ;==>Tween_GetBanner

; =====================================================================================
;  L'OBJET TEMOIN : Fx.blinkMC(mc, col, count, duration) et Fx.teint(iso, col, ratio, ...)
;
;  Les deux sources filtrent un objet d'affichage du JEU. La demo n'en a pas : le temoin
;  est une frame de l'atlas agrandie, posee au curseur, qui vit le temps du tween (cf. le
;  pave TEINT / BLINKMC d'Utils.au3). C'est la reconstitution la plus visible de tout le
;  portage, et elle est ici, en un seul endroit.
; =====================================================================================

; Pose le temoin et rend son index, ou -1. Un seul a la fois : rejouer l'effet remplace le
; precedent. $iRgb est le `col` des deux sources - la couleur du GlowFilter pour blinkMC,
; celle de la colorisation pour teint.
Func Tween_ShowStandIn($fX, $fY, $iRgb)
	If Not Tween_BuildStandIn() Then Return -1

	Local $iOld = Overlay_Find($OVL_STANDIN)
	If $iOld >= 0 Then Overlay_Free($iOld)

	Local $iObj = Overlay_Alloc($OVL_STANDIN)
	If $iObj < 0 Then Return -1
	$g_afOvlX[$iObj] = $fX
	$g_afOvlY[$iObj] = $fY
	$g_aiOvlCore[$iObj] = $iRgb
	$g_aiOvlGlow[$iObj] = $iRgb
	Return $iObj
EndFunc   ;==>Tween_ShowStandIn

; Choisit le GlowFilter que le temoin porte : le halo cuit ($SI_GLOW_*), le facteur
; d'amplitude (le "1 *" de blinkMC ou le "0.9 *" de blink) et le strength. Les valeurs par
; defaut d'Overlay_Alloc sont celles de blinkMC ; seul blink appelle cette fonction.
Func Tween_SetStandInGlow($iObj, $iVar, $fMax, $fGain)
	If $iObj < 0 Or $iObj >= $CFG_OVERLAY_MAX Then Return
	$g_aiOvlGlowVar[$iObj] = $iVar
	$g_afOvlGlowMax[$iObj] = $fMax
	$g_afOvlGlowGain[$iObj] = $fGain
EndFunc   ;==>Tween_SetStandInGlow

; Cuit le temoin la premiere fois qu'on le demande - depuis un emetteur, jamais depuis la
; frame de rendu. Rend False si l'atlas manque (le repli habituel : l'effet ne montre
; rien, mais aucun handle mort).
Func Tween_BuildStandIn()
	If $g_hStandInBmp <> 0 Then Return True
	If $g_bStandInTried Then Return False
	$g_bStandInTried = True

	Local $iFrame = Sprite_GetFrame($SPR_GROUP_NOTE, 0)
	If $iFrame <= 0 Then Return False

	$g_hStandInBmp = Sprite_BakeFrame($iFrame, $CFG_STANDIN_SCALE, 0, $g_iStandInW, $g_iStandInH)
	If $g_hStandInBmp = 0 Then Return False

	; Les GlowFilter de blinkMC (blur 8) et de blink (blur 2) sont cuits une fois : l'objet
	; ne bouge ni ne tourne, c'est exactement le cas "filtre pose sur un enfant immobile"
	; des effets de texte. Seule leur AMPLITUDE change par frame, et elle est portee par
	; l'alpha du blit. DEUX bitmaps et non un seul : un flou cuit ne se reregle pas au blit,
	; et les deux rayons different d'un facteur quatre (cf. le pave BLINK d'Utils.au3).
	Local $aBlur[$SI_GLOW_COUNT] = [$CFG_BLINKMC_GLOW_BLUR, $CFG_BLINK_GLOW_BLUR]
	Local $iPad, $iGW, $iGH
	For $i = 0 To $SI_GLOW_COUNT - 1
		; Les deux sorties passent par des temporaires : un element de tableau ne se passe
		; pas a un parametre ByRef.
		$iPad = $aBlur[$i] * $CFG_TEXT_GLOW_PAD_FACTOR
		$iGW = 0
		$iGH = 0
		$g_ahStandInGlow[$i] = Text_CreateGlowBitmap($g_hStandInBmp, $g_iStandInW, _
				$g_iStandInH, $aBlur[$i], $iPad, $iGW, $iGH)
		$g_aiStandInGlowPad[$i] = $iPad
		$g_aiStandInGlowW[$i] = $iGW
		$g_aiStandInGlowH[$i] = $iGH
	Next
	Return True
EndFunc   ;==>Tween_BuildStandIn

; =====================================================================================
;  TRACE
;
;  Appele une fois par frame, APRES le coeur net des particules : ces objets sont dans la
;  couche d'interface (Const.DP_INTERF cote Flash), donc au-dessus de tout.
;
;  ECART ASSUME, LE MEME QUE POUR LES PARTICULES : le voile est en BlendMode.ADD cote
;  Flash et il est compose ici en SourceOver. Sur le fond noir de la demo les deux donnent
;  le meme resultat ; la ou une particule brille, l'additif eclaircirait quand le
;  SourceOver assombrit un peu - de 5 a 10 % pour les flashs de multiHits, les seuls que
;  la demo declenche par un effet.
; =====================================================================================
Func Tween_DrawOverlays($hGfx)
	If $g_iOvlLiveCount = 0 Then Return

	Local $iBanner, $fAlpha, $iA, $iCore, $iShadow, $iGlow, $iX, $iY, $iGlowVar
	For $i = 0 To $CFG_OVERLAY_MAX - 1
		Switch $g_aiOvlKind[$i]
			; Le voile de flashBang et celui des trois fondus : le MEME quad plein buffer.
			; Deux genres, un seul trace - ce qui les separe est la mecanique d'emission,
			; pas le dessin.
			Case $OVL_VEIL, $OVL_FADE
				$iA = Int($g_afOvlAlpha[$i] * 255 + 0.5)
				If $iA < 1 Then ContinueLoop
				If $iA > 255 Then $iA = 255
				Renderer_FillRect($hGfx, 0, 0, $CFG_LOGICAL_WIDTH, $CFG_LOGICAL_HEIGHT, _
						$iA * 0x1000000 + $g_aiOvlCore[$i])

			Case $OVL_BANNER
				$iBanner = $g_aiOvlBanner[$i]
				If $iBanner < 0 Then ContinueLoop
				$fAlpha = $g_afOvlAlpha[$i]
				$iA = Int($fAlpha * 255 + 0.5)
				If $iA < 1 Then ContinueLoop
				If $iA > 255 Then $iA = 255

				; Le colorTransform de fin sature les TROIS couches en blanc.
				$iCore = $g_aiOvlCore[$i]
				$iShadow = $g_aiOvlShadow[$i]
				$iGlow = $g_aiOvlGlow[$i]
				If $g_bOvlWhite[$i] Then
					$iCore = 0xFFFFFF
					$iShadow = 0xFFFFFF
					$iGlow = 0xFFFFFF
				EndIf

				; POSITION ENTIERE : wrapper.x + bmp.x, tous deux tweenes en flottant.
				$iX = Int($g_afOvlX[$i] + $g_afOvlInnerX[$i])
				$iY = Int($g_afOvlY[$i])

				; 1. le halo (GlowFilter), 2. l'ombre portee (DropShadowFilter a flou nul,
				; donc le coeur reblitte plus bas), 3. le coeur. L'ordre des filtres du
				; source, du plus exterieur au plus interieur. Le halo est cuit PAR EFFET
				; (0 = le source n'en pose pas) : aucun drapeau global ne le coupe.
				If $g_ahBannerGlow[$iBanner] <> 0 Then
					Renderer_SetTextTint($iA * 0x1000000 + $iGlow, $CFG_BIGTEXT_GLOW_GAIN)
					Renderer_BlitTinted($hGfx, $g_ahBannerGlow[$iBanner], _
							$iX - $g_aiBannerGlowPad[$iBanner], $iY - $g_aiBannerGlowPad[$iBanner], _
							$g_aiBannerGlowW[$iBanner], $g_aiBannerGlowH[$iBanner])
				EndIf

				Renderer_SetTextTint($iA * 0x1000000 + $iShadow, 1)
				Renderer_BlitTinted($hGfx, $g_ahBannerCore[$iBanner], _
						$iX, $iY + $CFG_BIGTEXT_SHADOW_DY * $CFG_BIGTEXT_SCALE, _
						$g_aiBannerW[$iBanner], $g_aiBannerH[$iBanner])

				Renderer_SetTextTint($iA * 0x1000000 + $iCore, 1)
				Renderer_BlitTinted($hGfx, $g_ahBannerCore[$iBanner], $iX, $iY, _
						$g_aiBannerW[$iBanner], $g_aiBannerH[$iBanner])

			Case $OVL_STANDIN
				If $g_hStandInBmp = 0 Then ContinueLoop
				$iX = Int($g_afOvlX[$i]) - Int($g_iStandInW * 0.5)
				$iY = Int($g_afOvlY[$i]) - Int($g_iStandInH * 0.5)

				; Le halo de blink ou de blinkMC : son amplitude est le |sin| du tween, son
				; strength le gain du blit, et son RAYON le bitmap cuit que l'objet designe.
				; teint n'en pose aucun, son amplitude reste nulle - c'est elle qui encode
				; la fidelite au source, aucun drapeau global ne s'y superpose.
				If $g_afOvlGlowAmp[$i] > 0 Then
					$iGlowVar = $g_aiOvlGlowVar[$i]
					If $g_ahStandInGlow[$iGlowVar] <> 0 Then
						$iA = Int($g_afOvlGlowAmp[$i] * 255 + 0.5)
						If $iA > 255 Then $iA = 255
						If $iA > 0 Then
							Renderer_SetTextTint($iA * 0x1000000 + $g_aiOvlGlow[$i], $g_afOvlGlowGain[$i])
							Renderer_BlitTinted($hGfx, $g_ahStandInGlow[$iGlowVar], _
									$iX - $g_aiStandInGlowPad[$iGlowVar], _
									$iY - $g_aiStandInGlowPad[$iGlowVar], _
									$g_aiStandInGlowW[$iGlowVar], $g_aiStandInGlowH[$iGlowVar])
						EndIf
					EndIf
				EndIf

				; Le coeur : colorise par la matrice de teint (ratio nul = image d'origine).
				Renderer_SetColorizeTint($g_aiOvlCore[$i], $g_afOvlTint[$i], _
						1 - $g_afOvlTint[$i], 1)
				Renderer_BlitTinted($hGfx, $g_hStandInBmp, $iX, $iY, $g_iStandInW, $g_iStandInH)
				; Les six coefficients croises sont rendus a zero : la matrice est partagee
				; avec les textes et les sprites, qui n'ecrivent que la diagonale.
				Renderer_ResetTintMatrix()
		EndSwitch
	Next
EndFunc   ;==>Tween_DrawOverlays
