#include "..\src\SaveDb.au3"

; Ecrit les fichiers de traduction des donnees de reference
; lang\<locale>\data.txt pour chaque langue autre que le francais (issue #1415).
;
;   "C:\Program Files (x86)\AutoIt3\AutoIt3.exe" tools\dump_l10n_data.au3
;
; A relancer apres chaque ajout ou retrait dans le seed d'une colonne
; traduisible ($SAVE_L10N_COLUMNS, SaveSchema.au3) : chaque cellule du seed
; reçoit une ligne « table.id.colonne= », precedee de son texte francais en
; commentaire. Les traductions deja saisies sont gardees ; une cellule disparue
; du seed est signalee puis retiree.
;
; Une valeur vide n'est pas encore traduite : le jeu affiche alors le francais.

_SQLite_Startup(Game_ResolveSqliteDllPath(@ScriptDir & "\..\src", @AutoItX64 = 1), False, 1)

Local $sTemp = @TempDir & "\teacherstory_dump_l10n.db"
FileDelete($sTemp)
If Save_OpenDatabases($sTemp) <> $SAVE_OPEN_OK Then
    ConsoleWrite("Echec d'ouverture d'une sauvegarde neuve." & @CRLF)
    Exit 1
EndIf

Local $aCells = Save_GetReferenceL10nCells()
Local $aFrench[UBound($aCells)]
For $i = 0 To UBound($aCells) - 1
    $aFrench[$i] = Save_GetReferenceFrenchText($aCells[$i])
Next

Save_Shutdown()
FileDelete($sTemp)
FileDelete($sTemp & "-wal")
FileDelete($sTemp & "-shm")

Local $aLocales[2] = ["en", "es"]
For $l = 0 To UBound($aLocales) - 1
    _DumpL10nData_Write($aLocales[$l], $aCells, $aFrench)
Next

; Ecrit lang\<locale>\data.txt en gardant les traductions deja presentes.
Func _DumpL10nData_Write($sLocale, ByRef $aCells, ByRef $aFrench)
    Local $sPath = @ScriptDir & "\..\lang\" & $sLocale & "\data.txt"
    Local $mExisting = _DumpL10nData_ReadExisting($sPath)

    Local $sOut = "# Traductions des donnees de reference (" & $sLocale & ") - genere par tools\dump_l10n_data.au3" & @CRLF & _
            "# Format : table.id.colonne=texte. Le commentaire au-dessus de chaque cle donne" & @CRLF & _
            "# le texte francais du seed (src\SaveSchema.au3)." & @CRLF & _
            "# Une valeur vide n'est pas encore traduite : le jeu affiche le francais." & @CRLF & _
            "# Relancer l'outil apres un changement du seed : les traductions sont gardees." & @CRLF
    Local $sTable = ""
    Local $iTranslated = 0
    For $i = 0 To UBound($aCells) - 1
        Local $sCellTable = StringLeft($aCells[$i], StringInStr($aCells[$i], ".") - 1)
        If $sCellTable <> $sTable Then
            $sTable = $sCellTable
            $sOut &= @CRLF & "# --- " & $sTable & " ---" & @CRLF
        EndIf
        Local $sValue = ""
        If MapExists($mExisting, $aCells[$i]) Then
            $sValue = $mExisting[$aCells[$i]]
            MapRemove($mExisting, $aCells[$i])
            If $sValue <> "" Then $iTranslated += 1
        EndIf
        ; Texte sur une seule ligne : un retour a la ligne du seed est neutralise.
        $sOut &= "# " & StringReplace(StringReplace($aFrench[$i], @CR, ""), @LF, " ") & @CRLF & _
                $aCells[$i] & "=" & $sValue & @CRLF
    Next

    Local $aGone = MapKeys($mExisting)
    For $i = 0 To UBound($aGone) - 1
        ConsoleWrite($sLocale & " : cellule absente du seed, retiree : " & $aGone[$i] & @CRLF)
    Next

    Local $hFile = FileOpen($sPath, 2 + 8 + 128) ; ecrasement + cree dir + UTF-8 avec BOM
    FileWrite($hFile, $sOut)
    FileClose($hFile)
    ConsoleWrite($sLocale & " : " & UBound($aCells) & " cellules, " & $iTranslated & " traduites -> " & $sPath & @CRLF)
EndFunc

; Lit un data.txt existant : Map cle -> valeur (vides comprises).
Func _DumpL10nData_ReadExisting($sPath)
    Local $mOut[]
    If Not FileExists($sPath) Then Return $mOut
    Local $sData = FileRead($sPath)
    If StringLeft($sData, 1) = ChrW(0xFEFF) Then $sData = StringTrimLeft($sData, 1)
    Local $aLines = StringSplit(StringReplace(StringReplace($sData, @CRLF, @LF), @CR, @LF), @LF, 2)
    For $i = 0 To UBound($aLines) - 1
        Local $sLine = $aLines[$i]
        If $sLine = "" Or StringLeft($sLine, 1) = "#" Then ContinueLoop
        Local $iEq = StringInStr($sLine, "=")
        If $iEq <= 1 Then ContinueLoop
        $mOut[StringStripWS(StringLeft($sLine, $iEq - 1), 3)] = StringMid($sLine, $iEq + 1)
    Next
    Return $mOut
EndFunc
