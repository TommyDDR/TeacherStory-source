#include-once
#include "..\src\CollectionItemsDb.au3"
#include "..\src\LightRules.au3"
#include "_assert.au3"

; Poids des objets de collection (issue #1272).
;
; Contrat teste :
;
;   1. LA TABLE : 50, 40, 30, 20, 10, 4 pour les raretes 0 a 5 (logic/Data.as).
;   2. L'EVENEMENT : un objet de l'evenement en cours pese trois fois plus, un
;      objet d'un autre evenement ne sort jamais ; l'evenement en cours est
;      « xmas » quand Noel est actif (decembre ou touche N), aucun sinon.
;   3. LES BORNES : chaque tirage garde ses raretes (Passe un truc 0..3, objectif
;      bonus 1..1) ; hors bornes, poids nul.
;   4. LE TIRAGE : tranches cumulees dans l'ordre du catalogue, objets deja
;      debloques exclus sur demande.
;   5. LE CABLAGE : la colonne `event` n'est lue que par le modele du catalogue,
;      et plus aucun tirage ne contourne la regle.

Func Test_CollectionItemWeights()
    _Test_Section("Poids des objets de collection (#1272)")

    ; --- 1. Table --------------------------------------------------------------
    Local $aExpected[6] = [50, 40, 30, 20, 10, 4]
    For $i = 0 To 5
        _eq(CollectionItemWeights_Get($i, "", "", 0, 5), $aExpected[$i], "rarete " & $i & " : poids " & $aExpected[$i])
    Next
    _eq(CollectionItemWeights_Get(6, "", "", 0, 9), 0, "rarete hors table : poids nul")
    _eq(CollectionItemWeights_Get(-1, "", "", -5, 5), 0, "rarete negative : poids nul")

    ; --- 2. Evenement ----------------------------------------------------------
    _eq(CollectionItemWeights_Get(1, "xmas", "", 0, 5), 0, "objet de Noel hors de Noel : exclu")
    _eq(CollectionItemWeights_Get(1, "xmas", "xmas", 0, 5), 120, "objet de Noel a Noel : poids x 3")
    _eq(CollectionItemWeights_Get(5, "xmas", "xmas", 0, 5), 12, "legendaire de Noel a Noel : 4 x 3")
    _eq(CollectionItemWeights_Get(1, "halloween", "xmas", 0, 5), 0, "objet d'un autre evenement : exclu")
    _eq(CollectionItemWeights_Get(2, "", "xmas", 0, 5), 30, "objet sans evenement : poids normal a Noel")
    _eq(CollectionItemWeights_CurrentEvent(True), "xmas", "Noel actif : evenement xmas")
    _eq(CollectionItemWeights_CurrentEvent(False), "", "Noel inactif : aucun evenement")
    _eq(CollectionItemWeights_CurrentEvent(LightRules_IsXmas(12)), "xmas", "decembre : xmas")
    _eq(CollectionItemWeights_CurrentEvent(LightRules_IsXmas(6)), "", "juin : aucun")
    _eq(CollectionItemWeights_CurrentEvent(LightRules_IsXmas(6, 1)), "xmas", "juin force par la touche N : xmas")
    _eq(CollectionItemWeights_CurrentEvent(LightRules_IsXmas(12, 0)), "", "decembre coupe par la touche N : aucun")

    ; --- 3. Bornes -------------------------------------------------------------
    _eq(CollectionItemWeights_Get(3, "", "", 0, 3), 20, "Passe un truc : rarete 3 permise")
    _eq(CollectionItemWeights_Get(4, "", "", 0, 3), 0, "Passe un truc : rarete 4 jamais passee")
    _eq(CollectionItemWeights_Get(1, "", "", 1, 1), 40, "objectif bonus : peu commun")
    _eq(CollectionItemWeights_Get(0, "", "", 1, 1), 0, "objectif bonus : pas de commun")
    _eq(CollectionItemWeights_Get(2, "", "", 1, 1), 0, "objectif bonus : pas de rare")

    ; --- 4. Tirage -------------------------------------------------------------
    Local $aWeights[4] = [50, 0, 30, 20]
    _eq(CollectionItemWeights_Total($aWeights), 100, "total des poids")
    _eq(CollectionItemWeights_PickIndex($aWeights, 0), 0, "jet 0 : premiere tranche")
    _eq(CollectionItemWeights_PickIndex($aWeights, 49), 0, "jet 49 : fin de la premiere tranche")
    _eq(CollectionItemWeights_PickIndex($aWeights, 50), 2, "jet 50 : le poids nul est saute")
    _eq(CollectionItemWeights_PickIndex($aWeights, 99), 3, "jet 99 : derniere tranche")
    _eq(CollectionItemWeights_PickIndex($aWeights, 100), -1, "jet hors total : rien")
    Local $aNone[2] = [0, 0]
    _eq(CollectionItemWeights_Draw($aNone), -1, "aucun poids : rien a tirer")

    _Test_CollectionItemWeights_Catalog()
    _Test_CollectionItemWeights_Wiring()
EndFunc

; Tirage sur un petit catalogue fabrique (le vrai est restaure ensuite).
Func _Test_CollectionItemWeights_Catalog()
    Local $aSavedDefs = $g_aCollectionItemDefs
    Local $mSavedUnlocked = $g_mCollectionItemUnlocked

    ; id, code, nom, desc, rarete, evenement, asset
    Local $aDefs[4][$COLLECTION_ITEM_DEF_MAX] = [ _
            [10, "a", "", "", 0, "", ""], _
            [11, "b", "", "", 1, "", ""], _
            [12, "c", "", "", 1, "xmas", ""], _
            [13, "d", "", "", 4, "", ""]]
    $g_aCollectionItemDefs = $aDefs
    Local $mUnlocked[]
    $g_mCollectionItemUnlocked = $mUnlocked

    Local $aW = CollectionItems_BuildWeights(0, 3, "", False)
    _eq($aW[0] & "," & $aW[1] & "," & $aW[2] & "," & $aW[3], "50,40,0,0", "Passe un truc hors Noel")
    $aW = CollectionItems_BuildWeights(0, 3, "xmas", False)
    _eq($aW[0] & "," & $aW[1] & "," & $aW[2] & "," & $aW[3], "50,40,120,0", "Passe un truc a Noel")
    $aW = CollectionItems_BuildWeights(1, 1, "xmas", False)
    _eq($aW[0] & "," & $aW[1] & "," & $aW[2] & "," & $aW[3], "0,40,120,0", "objectif bonus a Noel")

    $g_mCollectionItemUnlocked["11"] = True
    $aW = CollectionItems_BuildWeights(1, 1, "", True)
    _eq($aW[1], 0, "objet deja debloque : exclu sur demande")
    _eq(CollectionItems_DrawWeighted(1, 1, "", True), -1, "plus rien a debloquer : rien")
    _eq(CollectionItems_DrawWeighted(1, 1, "", False), 11, "a defaut : un objet deja debloque")
    _eq(CollectionItems_DrawWeighted(4, 4, "", False), 13, "seul objet de sa rarete")
    _eq(CollectionItems_DrawWeighted(5, 5, "xmas", False), -1, "aucun objet dans les bornes : rien")

    $g_aCollectionItemDefs = $aSavedDefs
    $g_mCollectionItemUnlocked = $mSavedUnlocked
EndFunc

; Balayage des sources : la colonne `event` n'est lue que par le catalogue, et
; plus aucune trace des anciens tirages.
Func _Test_CollectionItemWeights_Wiring()
    Local $sDir = @ScriptDir & "\..\src\"
    Local $hSearch = FileFindFirstFile($sDir & "*.au3")
    If $hSearch = -1 Then
        _ok(False, "sources introuvables")
        Return
    EndIf

    Local $sEventReaders = "", $sOldDraws = ""
    While 1
        Local $sFile = FileFindNextFile($hSearch)
        If @error Then ExitLoop

        Local $aLines = StringSplit(StringReplace(FileRead($sDir & $sFile), @CRLF, @LF), @LF, 2)
        For $i = 0 To UBound($aLines) - 1
            Local $sLine = StringStripWS($aLines[$i], 1)
            If StringLeft($sLine, 1) = ";" Then ContinueLoop
            If StringInStr($sLine, "$COLLECTION_ITEM_DEF_EVENT") And Not StringInStr($sFile, "CollectionItems") Then
                $sEventReaders &= $sFile & ":" & ($i + 1) & " "
            EndIf
            If StringRegExp($sLine, "PickRandomInRarity|StudentAttackRules_ObjectWeight|CLASS_OBJECT_CURRENT_EVENT") Then
                $sOldDraws &= $sFile & ":" & ($i + 1) & " "
            EndIf
        Next
    WEnd
    FileClose($hSearch)

    _eq($sEventReaders, "", "l'evenement d'un objet n'est lu que par le catalogue")
    _eq($sOldDraws, "", "plus de tirage d'objet hors de la regle commune")
EndFunc
