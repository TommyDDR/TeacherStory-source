#include-once
#include "SaveDb.au3"
#include "ValeursModel.au3"

; Chargement des "valeurs du passe" (table `valeurs`) dans un tableau 2D indexe
; par $VALEUR_DEF_*. Cf. ValeursModel.au3 (issue #429).
Func ValeursDb_LoadDefinitions(ByRef $aRows)
    ReDim $aRows[0][$VALEUR_DEF_MAX]

    If $g_hSaveDb = 0 Then
        Return False
    EndIf

    Local $hQuery = 0
    Local $aRow
    Local $iCount = 0

    If _SQLite_Query($g_hSaveDb, "SELECT id, metier, nom, titre, description, chapeau FROM valeurs ORDER BY id", $hQuery) <> $SQLITE_OK Then
        Return False
    EndIf

    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        ReDim $aRows[$iCount + 1][$VALEUR_DEF_MAX]
        $aRows[$iCount][$VALEUR_DEF_ID] = Int(Number($aRow[0]))
        $aRows[$iCount][$VALEUR_DEF_METIER] = String($aRow[1])
        $aRows[$iCount][$VALEUR_DEF_NOM] = String($aRow[2])
        $aRows[$iCount][$VALEUR_DEF_TITRE] = String($aRow[3])
        $aRows[$iCount][$VALEUR_DEF_DESC] = String($aRow[4])
        $aRows[$iCount][$VALEUR_DEF_CHAPEAU] = String($aRow[5])
        $iCount += 1
    WEnd

    _SQLite_QueryFinalize($hQuery)
    Return ($iCount > 0)
EndFunc
