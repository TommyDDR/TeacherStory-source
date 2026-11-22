#include-once
#include <SQLite.au3>
#include <Crypt.au3>

; Signature de la sauvegarde contre la modification manuelle (issue #1411).
;
; sig = HMAC-SHA256(cle, export canonique de toutes les tables de la sauvegarde),
; stockee dans save.integrity. Elle est recalculee dans la transaction de chaque
; ecriture (Save_CommitTx), donc jamais desynchronisee, meme apres un arret
; brutal. Au chargement d'une version release, une signature absente ou fausse
; refuse la sauvegarde ($SAVE_OPEN_TAMPERED). En dev, elle est ecrite mais pas
; verifiee : on peut editer sa sauvegarde librement (tools\resign_save.au3 la
; re-signe pour essayer l'exe de release).
;
; La cle de dev ci-dessous est remplacee dans le script fusionne par
; tools\build_release.ps1 (cle de release, jamais versionnee). Ne pas modifier
; cette ligne sans reporter le changement dans le script de build.
;
; Limite assumee : la cle est dans l'exe. La protection vise l'edition simple
; (editeur SQLite ou hexadecimal), pas la decompilation du binaire.
Global Const $SAVE_INTEGRITY_KEY = "5465616368657253746f72792d6465762d636c652d6e6f6e2d7365637265746521"

; Requete d'export canonique, construite d'apres le schema reel de la sauvegarde
; attachee et gardee tant que ce schema ne change pas (SaveIntegrity_Reset a
; l'ouverture, apres creation et apres migration).
Global $g_sSaveIntegrityDumpSql = ""
; Crypt.au3 garde son contexte ouvert tant que ce compteur de reference tient.
Global $g_bSaveIntegrityCryptStarted = False

; Oublie la requete d'export : a appeler des que le schema de la sauvegarde change.
Func SaveIntegrity_Reset()
    $g_sSaveIntegrityDumpSql = ""
EndFunc

; Construit la requete qui rend, en une seule chaine, tout le contenu de la
; sauvegarde : tables triees par nom (hors sqlite_* et integrity), chaque ligne
; rendue par quote() colonne par colonne, lignes triees par leur texte
; (group_concat ... ORDER BY, SQLite 3.44 ou plus recent). Le
; resultat ne depend que du contenu, ni de l'ordre d'insertion ni des pages du
; fichier. "" si le schema est illisible.
Func SaveIntegrity_BuildDumpSql($hDb)
    Local $aTables, $iRows, $iCols
    If _SQLite_GetTable2d($hDb, "SELECT name FROM save.sqlite_master WHERE type = 'table'" & _
            " AND name NOT LIKE 'sqlite_%' AND name <> 'integrity' ORDER BY name", _
            $aTables, $iRows, $iCols) <> $SQLITE_OK Then Return ""
    If $iRows < 1 Then Return ""

    Local $sSql = ""
    For $t = 1 To $iRows
        Local $sTable = String($aTables[$t][0])
        Local $aCols, $iColRows, $iColCols
        If _SQLite_GetTable2d($hDb, "SELECT name FROM pragma_table_info(" & __SaveIntegrity_Literal($sTable) & _
                ", 'save') ORDER BY cid", $aCols, $iColRows, $iColCols) <> $SQLITE_OK Or $iColRows < 1 Then Return ""
        Local $sRow = ""
        For $c = 1 To $iColRows
            $sRow &= ($c > 1 ? " || ',' || " : "") & "quote(" & __SaveIntegrity_Ident($aCols[$c][0]) & ")"
        Next
        $sSql &= ($t > 1 ? " || char(30) || " : "") & "(SELECT " & __SaveIntegrity_Literal($sTable) & _
                " || char(31) || COALESCE(group_concat(r, char(10) ORDER BY r), '') FROM (SELECT " & $sRow & _
                " AS r FROM save." & __SaveIntegrity_Ident($sTable) & "))"
    Next
    Return "SELECT " & $sSql & ";"
EndFunc

; Export canonique du contenu de la sauvegarde attachee. @error si illisible.
Func SaveIntegrity_Dump($hDb)
    If $g_sSaveIntegrityDumpSql = "" Then $g_sSaveIntegrityDumpSql = SaveIntegrity_BuildDumpSql($hDb)
    If $g_sSaveIntegrityDumpSql = "" Then Return SetError(1, 0, "")
    Local $aRow
    If _SQLite_QuerySingleRow($hDb, $g_sSaveIntegrityDumpSql, $aRow) <> $SQLITE_OK Then Return SetError(2, 0, "")
    Return String($aRow[0])
EndFunc

; Signature attendue du contenu actuel, en hexadecimal minuscule. "" et @error
; si l'export ou le calcul echoue. $sKeyHex : cle en hexadecimal, celle du jeu
; par defaut (tools\resign_save.au3 passe la cle de release).
Func SaveIntegrity_Compute($hDb, $sKeyHex = Default)
    If IsKeyword($sKeyHex) Then $sKeyHex = $SAVE_INTEGRITY_KEY
    Local $sDump = SaveIntegrity_Dump($hDb)
    If @error Then Return SetError(1, 0, "")
    Local $dMac = SaveIntegrity_Hmac(Binary("0x" & $sKeyHex), StringToBinary($sDump, 4))
    If @error Then Return SetError(2, 0, "")
    Return StringLower(StringTrimLeft(String($dMac), 2))
EndFunc

; Ecrit la signature du contenu actuel. Appelee juste avant chaque COMMIT d'une
; ecriture de sauvegarde : la signature fait partie de la meme transaction.
Func SaveIntegrity_Sign($hDb, $sKeyHex = Default)
    Local $sSig = SaveIntegrity_Compute($hDb, $sKeyHex)
    If @error Then Return False
    Return (_SQLite_Exec($hDb, "REPLACE INTO save.integrity (slot, sig) VALUES (1, '" & $sSig & "');") = $SQLITE_OK)
EndFunc

; Signature stockee dans la sauvegarde ("" si absente).
Func SaveIntegrity_GetStored($hDb)
    Local $aRow
    If _SQLite_QuerySingleRow($hDb, "SELECT sig FROM save.integrity WHERE slot = 1;", $aRow) <> $SQLITE_OK Then Return ""
    Return String($aRow[0])
EndFunc

; True si la signature stockee correspond au contenu. Une signature absente
; (table videe ou supprimee) est un echec.
Func SaveIntegrity_Verify($hDb)
    Local $sStored = SaveIntegrity_GetStored($hDb)
    If $sStored = "" Then Return False
    Local $sExpected = SaveIntegrity_Compute($hDb)
    If @error Then Return False
    Return ($sStored == $sExpected)
EndFunc

; HMAC-SHA256 (RFC 2104) de $dMessage avec $dKey, deux binaires. Rend le MAC
; (32 octets) ou @error.
Func SaveIntegrity_Hmac($dKey, $dMessage)
    Local Const $iBlock = 64
    If Not $g_bSaveIntegrityCryptStarted Then
        ; Contexte Crypt garde ouvert : sans cela, chaque _Crypt_HashData le
        ; rouvre et le referme.
        _Crypt_Startup()
        If @error Then Return SetError(1, 0, Binary(""))
        $g_bSaveIntegrityCryptStarted = True
    EndIf
    If BinaryLen($dKey) > $iBlock Then $dKey = _Crypt_HashData($dKey, $CALG_SHA_256)

    Local $tKey = DllStructCreate("byte[" & $iBlock & "]")
    DllStructSetData($tKey, 1, $dKey)
    Local $tInner = DllStructCreate("byte[" & $iBlock & "]")
    Local $tOuter = DllStructCreate("byte[" & $iBlock & "]")
    For $i = 1 To $iBlock
        Local $iByte = DllStructGetData($tKey, 1, $i)
        DllStructSetData($tInner, 1, BitXOR($iByte, 0x36), $i)
        DllStructSetData($tOuter, 1, BitXOR($iByte, 0x5C), $i)
    Next

    Local $dInner = _Crypt_HashData(DllStructGetData($tInner, 1) & $dMessage, $CALG_SHA_256)
    If @error Then Return SetError(2, 0, Binary(""))
    Local $dMac = _Crypt_HashData(DllStructGetData($tOuter, 1) & $dInner, $CALG_SHA_256)
    If @error Then Return SetError(3, 0, Binary(""))
    Return $dMac
EndFunc

; Litteral SQL d'une chaine (apostrophes doublees).
Func __SaveIntegrity_Literal($s)
    Return "'" & StringReplace(String($s), "'", "''") & "'"
EndFunc

; Identifiant SQL entre guillemets (noms de colonne comme key ou value).
Func __SaveIntegrity_Ident($s)
    Return '"' & StringReplace(String($s), '"', '""') & '"'
EndFunc
