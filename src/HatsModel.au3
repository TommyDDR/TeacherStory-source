#include-once

; Chapeaux de James debloques selon le grade (issue #444).
;
; - La cle du chapeau ("cowboy", "tricorne", ...) est stockee dans la colonne
;   `chapeau` de la table `valeurs` : la valeur d'id i correspond au chapeau
;   debloque au grade i+1 (grade 1 = tete nue, grade 2 = 1er chapeau, ...).
; - Le chapeau porte (touche « c ») est memorise dans $g_sSelectedHat et
;   persiste dans la table teacher (colonne selected_hat). "" = tete nue.
; - James coiffe est dessine depuis sa propre feuille,
;   assets/images/james/james_<cle>.png, generee avec james.png par
;   tools\build_james_sheet.au3 (issue #1099). Le chapeau y est a sa place dans
;   chaque pose de l'original : rotation, ordre des calques (la pilule de
;   twinoid passe devant), et masque qui decoupe les cheveux qui depasseraient.
;   Hats_SyncBodySheet installe la feuille du chapeau porte a la place de
;   james.png : tout ce qui lit la feuille de James (dessin, contours, survol)
;   voit James coiffe.
; - James fatigue (issue #1153) a sa propre feuille par chapeau,
;   james[_<cle>]_fatigue.png : les cheveux en bataille, decoupes par le chapeau.
;   Hats_SyncBodySheet suit aussi cet etat.

; Cles ordonnees : index 0 = chapeau du grade 2, ... index 7 = chapeau du grade 9.
Global $g_aHatKeys[0]
; Cases de l'encart « Chapeaux » de Chez soi (issue #1267), une par icone
; hats/hatN.png : 1..8 = chapeaux de grade (meme ordre que $g_aHatKeys),
; 9..11 = chapeaux de Noel (noel, renne, bonhomme_neige).
Global Const $HATS_ICON_COUNT = 11
; Chapeau actuellement porte ("" = tete nue).
Global $g_sSelectedHat = ""
; Chapeau et etat fatigue de la feuille installee dans
; $g_aAssets[$ASSET_PROF_BODY] ("" et False : james.png, chargee au demarrage).
Global $g_sHatsBodySheetKey = ""
Global $g_bHatsBodySheetTired = False

; Construit la liste ordonnee des cles depuis les definitions `valeurs` deja
; chargees (Valeurs_LoadDefinitions). A appeler au chargement des assets.
Func Hats_LoadDefinitions()
    ReDim $g_aHatKeys[0]
    For $i = 0 To UBound($g_aValeurDefs) - 1
        Local $sKey = String($g_aValeurDefs[$i][$VALEUR_DEF_CHAPEAU])
        If $sKey = "" Then ContinueLoop
        ReDim $g_aHatKeys[UBound($g_aHatKeys) + 1]
        $g_aHatKeys[UBound($g_aHatKeys) - 1] = $sKey
    Next
EndFunc

; Feuille de James coiffe du chapeau $sKey ("" = tete nue), fatigue ou non,
; chemin relatif au projet.
Func Hats_GetBodySheetPath($sKey, $bTired = False)
    Local $sPath = "assets/images/james/james"
    If $sKey <> "" Then $sPath &= "_" & $sKey
    Return $sPath & TeacherTiredRules_SheetSuffix($bTired) & ".png"
EndFunc

; Nombre de chapeaux debloques selon le grade courant (grade - 1, borne).
Func Hats_GetUnlockedCount()
    Local $iCount = Int($g_tScene[$SCENE_PROF_GRADE]) - 1
    If $iCount < 0 Then $iCount = 0
    If $iCount > UBound($g_aHatKeys) Then $iCount = UBound($g_aHatKeys)
    Return $iCount
EndFunc

; Case $iSlot (1..$HATS_ICON_COUNT) de l'encart « Chapeaux » debloquee ?
; Cases de grade : selon Hats_GetUnlockedCount. Cases de Noel : toujours
; verrouillees tant que rien ne les debloque (US #1268).
Func Hats_IsIconUnlocked($iSlot)
    If $iSlot < 1 Or $iSlot > $HATS_ICON_COUNT Then Return False
    If $iSlot > UBound($g_aHatKeys) Then Return False
    Return $iSlot <= Hats_GetUnlockedCount()
EndFunc

; Index (dans $g_aHatKeys) du chapeau porte, ou -1 si tete nue / introuvable.
Func Hats_GetSelectedIndex()
    If $g_sSelectedHat = "" Then Return -1
    For $i = 0 To UBound($g_aHatKeys) - 1
        If $g_aHatKeys[$i] = $g_sSelectedHat Then Return $i
    Next
    Return -1
EndFunc

; Touche « c » : fait defiler le chapeau porte parmi [tete nue] + [debloques],
; puis reboucle. Persiste immediatement.
Func Hats_CycleSelected()
    Local $iUnlocked = Hats_GetUnlockedCount()
    If $iUnlocked <= 0 Then
        ; Grade 1 : aucun chapeau disponible.
        If $g_sSelectedHat <> "" Then
            $g_sSelectedHat = ""
            Save_SaveTeacherState()
        EndIf
        Return
    EndIf

    ; Position courante dans le cycle : 0 = tete nue, 1..iUnlocked = chapeaux.
    Local $iPos = 0
    Local $iSel = Hats_GetSelectedIndex()
    If $iSel >= 0 And $iSel < $iUnlocked Then
        $iPos = $iSel + 1
    EndIf

    Local $iNext = Mod($iPos + 1, $iUnlocked + 1)
    If $iNext = 0 Then
        $g_sSelectedHat = ""
    Else
        $g_sSelectedHat = $g_aHatKeys[$iNext - 1]
    EndIf
    Save_SaveTeacherState()
EndFunc

; Installe la feuille du chapeau porte, fatiguee si James l'est (et son miroir),
; a la place de la feuille courante de James. Appelee avant chaque dessin de
; James : ne fait rien tant que ni le chapeau ni la fatigue ne changent, quel que
; soit le chemin qui les a changes (touche, chargement d'une sauvegarde, coup).
; Une seule feuille en memoire : un echange coute ~50 ms (chargement + miroir).
Func Hats_SyncBodySheet()
    Local $bTired = TeacherTired_IsTired()
    If $g_sSelectedHat == $g_sHatsBodySheetKey And $bTired = $g_bHatsBodySheetTired Then Return
    Local $sKey = $g_sSelectedHat
    ; Retenus meme en cas d'echec : pas de nouvel essai a chaque image.
    $g_sHatsBodySheetKey = $sKey
    $g_bHatsBodySheetTired = $bTired
    Local $hSheet = Render_LoadImage(Hats_GetBodySheetPath($sKey, $bTired))
    If $hSheet = 0 Then Return
    Local $hFlip = Render_CreateMirroredSpriteSheet($hSheet, $JAMES_CELL_WIDTH, $JAMES_CELL_HEIGHT)

    If $g_aAssets[$ASSET_PROF_BODY] <> 0 Then _GDIPlus_ImageDispose($g_aAssets[$ASSET_PROF_BODY])
    If $g_hJamesFlip <> 0 Then _GDIPlus_ImageDispose($g_hJamesFlip)
    $g_aAssets[$ASSET_PROF_BODY] = $hSheet
    $g_hJamesFlip = $hFlip

    ; Les contours de James sont cuits depuis la feuille : ceux de l'ancienne
    ; n'ont plus la bonne silhouette.
    Render_DisposeTeacherGlowOverrideCache()
    Render_PrewarmTeacherGlowCache()
EndFunc
