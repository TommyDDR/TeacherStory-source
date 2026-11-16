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

; Cles ordonnees : index 0 = chapeau du grade 2, ... index 7 = chapeau du grade 9.
Global $g_aHatKeys[0]
; Chapeau actuellement porte ("" = tete nue).
Global $g_sSelectedHat = ""
; Chapeau de la feuille installee dans $g_aAssets[$ASSET_PROF_BODY] ("" = tete
; nue : james.png, chargee au demarrage).
Global $g_sHatsBodySheetKey = ""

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

; Feuille de James coiffe du chapeau $sKey ("" = tete nue), chemin relatif au
; projet.
Func Hats_GetBodySheetPath($sKey)
    If $sKey = "" Then Return "assets/images/james/james.png"
    Return "assets/images/james/james_" & $sKey & ".png"
EndFunc

; Nombre de chapeaux debloques selon le grade courant (grade - 1, borne).
Func Hats_GetUnlockedCount()
    Local $iCount = Int($g_tScene[$SCENE_PROF_GRADE]) - 1
    If $iCount < 0 Then $iCount = 0
    If $iCount > UBound($g_aHatKeys) Then $iCount = UBound($g_aHatKeys)
    Return $iCount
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

; Installe la feuille du chapeau porte (et son miroir) a la place de la feuille
; courante de James. Appelee avant chaque dessin de James : ne fait rien tant
; que le chapeau ne change pas, quel que soit le chemin qui l'a change (touche,
; chargement d'une sauvegarde). Une seule feuille en memoire.
Func Hats_SyncBodySheet()
    If $g_sSelectedHat == $g_sHatsBodySheetKey Then Return
    Local $sKey = $g_sSelectedHat
    ; Retenu meme en cas d'echec : pas de nouvel essai a chaque image.
    $g_sHatsBodySheetKey = $sKey
    Local $hSheet = Render_LoadImage(Hats_GetBodySheetPath($sKey))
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
