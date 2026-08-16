#include-once
#include <GDIPlus.au3>

; =====================================================================
;  HitTest.au3 - coeur generique de hit-test / occlusion pour jeu 2D
;                AutoIt + GDI+.
;
;  PORTABILITE : ce fichier ne reference AUCUN global du projet
;  (pas de $g_aAssets, $g_tEngine, $WORLD_RENDER_SCALE, ni Render_*).
;  Tout entre par parametre. Il est donc copiable tel quel dans un
;  autre jeu AutoIt+GDI+ ; seule la couche d'adaptation (transformee
;  monde->ecran + construction des listes de candidats) est a
;  reecrire cote projet.
;
;  Trois briques :
;    1. Geometrie pure (rectangles).
;    2. Test pixel-perfect sur un bitmap GDI+ (lecture d'un seul pixel,
;       pre-filtre par la boite de dessin).
;    3. Resolveur d'occlusion : sur une liste de candidats ordonnee
;       arriere->avant, renvoie le premier touche en partant de l'avant
;       (l'objet devant gagne). Survol / popup / glow / clic consomment
;       ce meme resultat -> coherence garantie, plus de double popup.
;  (issue #721)
; =====================================================================

; ---------------------------------------------------------------------
;  1. Geometrie pure
; ---------------------------------------------------------------------

; Point ecran a l'interieur d'un rectangle [l,t]-[r,b]. Bornes inclusives.
; Un rectangle degenere (r<=l ou b<=t) ne contient rien.
Func HitTest_PointInRect($iPointX, $iPointY, $iLeft, $iTop, $iRight, $iBottom)
    If $iRight <= $iLeft Or $iBottom <= $iTop Then
        Return False
    EndIf
    Return ($iPointX >= $iLeft And $iPointX <= $iRight And $iPointY >= $iTop And $iPointY <= $iBottom)
EndFunc

; Point ecran a l'interieur d'un rectangle donne en (x, y, largeur, hauteur).
; ATTENTION : la convention n'est PAS celle de HitTest_PointInRect ci-dessus.
; Ici gauche/haut sont INCLUSIFS et droite/bas EXCLUSIFS ($iX + $iW n'appartient
; pas au rectangle), qui est la convention naturelle d'un rectangle de largeur w :
; deux rectangles jointifs ne se recouvrent pas d'un pixel. HitTest_PointInRect,
; lui, a ses 4 bornes inclusives.
; Choisir l'un ou l'autre selon l'operateur du site d'origine, jamais par
; uniformisation :  mx <= X+W -> PointInRect  /  mx < X+W -> PointInRectWH.
; Un rectangle degenere ($iW <= 0 ou $iH <= 0) ne contient rien.
Func HitTest_PointInRectWH($iPointX, $iPointY, $iX, $iY, $iW, $iH)
    If $iW <= 0 Or $iH <= 0 Then
        Return False
    EndIf
    Return ($iPointX >= $iX And $iPointX < $iX + $iW And $iPointY >= $iY And $iPointY < $iY + $iH)
EndFunc

; Chevauchement de deux rectangles (utile pour trier/valider des candidats).
Func HitTest_RectsOverlap($iL1, $iT1, $iR1, $iB1, $iL2, $iT2, $iR2, $iB2)
    Return Not ($iR1 < $iL2 Or $iR2 < $iL1 Or $iB1 < $iT2 Or $iB2 < $iT1)
EndFunc

; ---------------------------------------------------------------------
;  2. Test pixel-perfect sur un bitmap GDI+
; ---------------------------------------------------------------------

; Vrai si le point ecran ($iPx,$iPy) tombe sur un pixel OPAQUE (alpha>0)
; du bitmap dessine.
;
;   $hBitmap  handle GDI+ du bitmap source (0 -> False).
;   $iDstX/Y  coin haut-gauche ECRAN ou le bitmap (ou la cellule) est dessine.
;   $iDstW/H  taille ECRAN du dessin (deja mise a l'echelle). Sert de pre-filtre :
;             hors de cette boite, on ne lit aucun pixel.
;   $iSrcX/Y  coin haut-gauche DANS le bitmap de la cellule a lire
;             (0,0 pour un asset simple ; frame*w, anim*h pour une feuille).
;   $iCellW/H dimensions LOGIQUES de la cellule dessinee (avant echelle),
;             pour convertir ecran->local et borner la lecture.
;   $iScale   facteur d'echelle monde->ecran ($iDstW ~= $iCellW*$iScale).
;   $iPx/$iPy point ecran teste.
;   $bFlip    si vrai, miroir horizontal : la colonne locale est lue en
;             $iCellW-1-localX (pour un sprite retourne sans bitmap pre-miroir).
;
; Perf : le pre-filtre par la boite evite tout LockBits quand le curseur
; n'est meme pas sur le dessin. On ne verrouille qu'un pixel 1x1.
; Comportement de secours : si LockBits echoue, on considere le pixel
; opaque (True) plutot que de rater un survol.
Func HitTest_PointOnBitmapOpaque($hBitmap, $iDstX, $iDstY, $iDstW, $iDstH, $iSrcX, $iSrcY, $iCellW, $iCellH, $iScale, $iPx, $iPy, $bFlip = False)
    If $hBitmap = 0 Then
        Return False
    EndIf
    If $iDstW < 1 Or $iDstH < 1 Or $iCellW < 1 Or $iCellH < 1 Or $iScale <= 0 Then
        Return False
    EndIf

    If $iPx < $iDstX Or $iPx >= $iDstX + $iDstW Or $iPy < $iDstY Or $iPy >= $iDstY + $iDstH Then
        Return False
    EndIf

    Local $iLocalX = Int(($iPx - $iDstX) / $iScale)
    Local $iLocalY = Int(($iPy - $iDstY) / $iScale)
    If $iLocalX < 0 Or $iLocalX >= $iCellW Or $iLocalY < 0 Or $iLocalY >= $iCellH Then
        Return False
    EndIf

    If $bFlip Then
        $iLocalX = $iCellW - 1 - $iLocalX
    EndIf

    Local $tPixelData = _GDIPlus_BitmapLockBits($hBitmap, $iSrcX + $iLocalX, $iSrcY + $iLocalY, 1, 1, $GDIP_ILMREAD, $GDIP_PXF32ARGB)
    If @error Or Not IsDllStruct($tPixelData) Then
        Return True
    EndIf

    Local $tPixel = DllStructCreate("byte[4]", DllStructGetData($tPixelData, "Scan0"))
    Local $iAlpha = DllStructGetData($tPixel, 1, 4)
    _GDIPlus_BitmapUnlockBits($hBitmap, $tPixelData)
    Return ($iAlpha > 0)
EndFunc

; ---------------------------------------------------------------------
;  3. Resolveur d'occlusion
; ---------------------------------------------------------------------
;
;  Contrat du descripteur de candidat (tableau 2D $aCandidates[n][cols]) :
;  les lignes sont ordonnees dans l'ORDRE DE DESSIN (arriere -> avant).
;  Les colonnes 0..$HT_COL_USER0-1 sont reservees au coeur ; a partir de
;  $HT_COL_USER0, l'adaptateur range ce que son testeur a besoin de lire.
;
;    [$HT_COL_TESTER] nom (string) de la fonction testeur, ou "" pour un
;                     candidat purement rectangulaire (la boite suffit).
;    [$HT_COL_L/T/R/B] boite englobante ECRAN (pre-filtre). Si R<=L ou
;                     B<=T, la boite est ignoree et le testeur est appele
;                     directement (candidat sans boite, ex. iso).
;    [$HT_COL_ID]     identifiant libre renvoye a l'appelant (asset, index...).
;
;  Signature du testeur :
;    Func MonTesteur($iMouseX, $iMouseY, $aCandidates, $iIndex) -> Bool
;  Il lit ses colonnes via $aCandidates[$iIndex][$HT_COL_USER0 + k].
;  (AutoIt n'a pas de closure : le contexte voyage dans la ligne.)
;
;  Note perf : $aCandidates est passe par valeur a Call() (copie). Les
;  listes de candidats etant petites et le survol recalcule seulement
;  quand la souris bouge, le cout est negligeable.

Global Enum $HT_COL_TESTER = 0, $HT_COL_L, $HT_COL_T, $HT_COL_R, $HT_COL_B, $HT_COL_ID, $HT_COL_USER0

; Parcourt les candidats de l'AVANT vers l'ARRIERE (donc a l'envers de
; l'ordre de dessin) et renvoie l'INDICE de ligne du premier touche, ou
; -1 si aucun. L'appelant lit ensuite [$HT_COL_ID] / les colonnes user.
Func HitTest_ResolveTopmost($aCandidates, $iMouseX, $iMouseY)
    If Not IsArray($aCandidates) Then
        Return -1
    EndIf
    Local $iCount = UBound($aCandidates, 1)
    For $i = $iCount - 1 To 0 Step -1
        Local $iLeft = $aCandidates[$i][$HT_COL_L]
        Local $iTop = $aCandidates[$i][$HT_COL_T]
        Local $iRight = $aCandidates[$i][$HT_COL_R]
        Local $iBottom = $aCandidates[$i][$HT_COL_B]
        Local $bHasBox = ($iRight > $iLeft And $iBottom > $iTop)
        ; Pre-filtre par la boite (si valide) : hors boite -> candidat suivant.
        If $bHasBox Then
            If $iMouseX < $iLeft Or $iMouseX > $iRight Or $iMouseY < $iTop Or $iMouseY > $iBottom Then
                ContinueLoop
            EndIf
        EndIf
        Local $sTester = $aCandidates[$i][$HT_COL_TESTER]
        Local $bHit
        If $sTester <> "" Then
            ; Candidat avec testeur : boite = pre-filtre optionnel, le testeur decide.
            $bHit = Call($sTester, $iMouseX, $iMouseY, $aCandidates, $i)
        Else
            ; Candidat purement rectangulaire : ne matche que dans une boite VALIDE
            ; (une boite degeneree = objet absent/hors-vue -> aucun hit).
            $bHit = $bHasBox
        EndIf
        If $bHit Then
            Return $i
        EndIf
    Next
    Return -1
EndFunc

; Petit confort : identifiant du candidat du dessus (ou $iNone si aucun).
Func HitTest_ResolveTopmostId($aCandidates, $iMouseX, $iMouseY, $iNone = -1)
    Local $iIndex = HitTest_ResolveTopmost($aCandidates, $iMouseX, $iMouseY)
    If $iIndex < 0 Then
        Return $iNone
    EndIf
    Return $aCandidates[$iIndex][$HT_COL_ID]
EndFunc

; =====================================================================
;  REGLE : COMMENT FAIRE UN HIT-TEST DANS CE PROJET (issue #721)
;  ------------------------------------------------------------------
;  NE PAS reimplementer de test rectangle ou de LockBits alpha a la main
;  dans une scene. Toujours passer par ce module.
;
;  1) HIT-TEST PONCTUEL d'UN objet (survol/clic d'un seul element) :
;     - Pixel-perfect (recommande des qu'il y a de la transparence) :
;         HitTest_PointOnWorldAsset($iAsset, $iWorldX, $iWorldY, $mx, $my)
;       -> le sprite est-il opaque sous le curseur ? (adaptateur : main.au3)
;     - Sprite retourne sans bitmap pre-miroir :
;         HitTest_PointOnWorldAssetFlip(..., $bFlip = True)
;       (si un vrai bitmap miroir existe, passer cet asset et $bFlip = False)
;     - Rectangle simple (element sans transparence utile) :
;         HitTest_PointInWorldAssetRect(...) / HitTest_PointInWorldRect(...)
;     Regle : $iWorldX/$iWorldY doivent etre EXACTEMENT ceux du
;     Render_DrawAssetWorldToGraphics correspondant, sinon le masque alpha
;     est decale du sprite visible (cf. bug popup "copies" a gauche du
;     bureau : hitbox 93,51 vs dessin 95,55).
;
;  2) PLUSIEURS objets qui peuvent se CHEVAUCHER (occlusion "objet devant
;     gagne") : construire UNE liste de candidats ordonnee ARRIERE->AVANT
;     (meme ordre que les Render_DrawAssetWorldToGraphics de la scene) puis
;     appeler HitTest_ResolveTopmost. Survol, popup, glow ET clic doivent
;     consommer LE MEME resultat (via un cache par scene rafraichi une fois
;     par frame, cf. $g_iStaffRoomHoverKind / $g_iHomeHoverKind). Modele de
;     reference : Scene_BuildStaffRoomHitCandidates + Scene_ResolveStaffRoomHit
;     (RenderStaffRoom.au3) et Scene_BuildHomeHitCandidates (RenderHome.au3).
;     - Une ligne de candidat = colonnes reservees ($HT_COL_TESTER, _L/_T/_R/_B,
;       _ID) + colonnes user ($HT_COL_USER0+) lues par le testeur.
;     - Candidat pixel-perfect : $HT_COL_TESTER = "HitTest_TesterWorldAssetOpaque"
;       + asset/worldX/worldY dans $HT_COL_USER0..+2.
;     - Candidat rectangle : $HT_COL_TESTER = "" (la boite englobante suffit).
;     - Toujours remplir la boite ($HT_COL_L/T/R/B) : elle sert de pre-filtre
;       (aucun LockBits hors boite). Utiliser Render_GetWorldAssetScreenBoundsAt.
;
;  3) NE JAMAIS ajouter une garde d'occlusion ad-hoc ("si X survole alors
;     masquer Y") : l'ordre de la liste de candidats EST la regle d'occlusion.
;
;  Perf : ne resoudre qu'une fois par frame (ou sur $bHoverDirty) et mettre en
;  cache ; le pre-filtre par boite garantit 0 lecture de pixel hors des sprites.
; =====================================================================
