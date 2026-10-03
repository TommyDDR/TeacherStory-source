#include-once
#include "..\src\SaveSchema.au3"

; Tuyauterie SQLite partagee par les suites adossees a la base de sauvegarde.
;
; Le seed complet (~1400 INSERT) est joue UNE SEULE FOIS pour toute la suite :
; les tests ne font que lire les tables de donnees, donc une base unique suffit
; et evite de reseeder par suite.
; SQLite est demarre par run_all.au3 (cf. _Test_SqliteDllPath).

Global $g_sTestDbPath = ""

; Chemin de la DLL SQLite (x86/x64) cote src, meme resolveur que le jeu.
Func _Test_SqliteDllPath()
    Return Game_ResolveSqliteDllPath(@ScriptDir & "\..\src", @AutoItX64 = 1)
EndFunc

; Ouvre (au premier appel) la base partagee par le meme chemin que le jeu
; (Save_OpenDatabases, issue #1088) : reference semee en memoire, sauvegarde
; temporaire fraiche attachee. Retourne le chemin de la sauvegarde. Les appels
; suivants renvoient la base deja ouverte.
Func _Test_OpenSharedSeededDb()
    If $g_sTestDbPath <> "" And $g_hSaveDb <> 0 Then
        Return $g_sTestDbPath
    EndIf

    Local $sDb = @ScriptDir & "\_test_seed.db"
    _Test_DeleteDbFiles($sDb)
    Save_OpenDatabases($sDb)
    $g_sTestDbPath = $sDb
    Return $sDb
EndFunc

; Ferme la base partagee et supprime le fichier.
Func _Test_CloseSharedSeededDb()
    If $g_hSaveDb <> 0 Then
        _SQLite_Close($g_hSaveDb)
        $g_hSaveDb = 0
    EndIf
    If $g_sTestDbPath <> "" Then
        _Test_DeleteDbFiles($g_sTestDbPath)
        $g_sTestDbPath = ""
    EndIf
EndFunc

; Supprime une base et ses fichiers WAL (la sauvegarde est en journal WAL).
Func _Test_DeleteDbFiles($sPath)
    FileDelete($sPath)
    FileDelete($sPath & "-wal")
    FileDelete($sPath & "-shm")
EndFunc

Func _Test_Count($sTable)
    Return _Test_Scalar("SELECT COUNT(*) FROM " & $sTable)
EndFunc

; Premiere colonne de la premiere ligne d'une requete scalaire (-1 si erreur).
Func _Test_Scalar($sSql)
    Local $aRes, $iRows, $iCols
    If _SQLite_GetTable2d($g_hSaveDb, $sSql, $aRes, $iRows, $iCols) <> $SQLITE_OK Then
        Return -1
    EndIf
    Return Int($aRes[1][0])
EndFunc

; Idem mais sans conversion : pour les colonnes TEXT ("" si erreur ou vide).
Func _Test_ScalarText($sSql)
    Local $aRes, $iRows, $iCols
    If _SQLite_GetTable2d($g_hSaveDb, $sSql, $aRes, $iRows, $iCols) <> $SQLITE_OK Or $iRows < 1 Then
        Return ""
    EndIf
    Return String($aRes[1][0])
EndFunc

; Remplit $aOut avec la premiere colonne de toutes les lignes. Retourne le
; nombre de lignes, -1 en cas d'erreur SQL.
Func _Test_ColumnValues($sSql, ByRef $aOut)
    Local $aRes, $iRows, $iCols
    ReDim $aOut[0]
    If _SQLite_GetTable2d($g_hSaveDb, $sSql, $aRes, $iRows, $iCols) <> $SQLITE_OK Then
        Return -1
    EndIf
    ReDim $aOut[$iRows]
    For $i = 1 To $iRows
        $aOut[$i - 1] = $aRes[$i][0]
    Next
    Return $iRows
EndFunc

; Nombre de lignes orphelines : $sChild.$sFk ne correspond a aucun $sParent.id.
Func _Test_Orphans($sChild, $sFk, $sParent)
    Return _Test_Scalar("SELECT COUNT(*) FROM " & $sChild & " WHERE " & $sFk & " NOT IN (SELECT id FROM " & $sParent & ")")
EndFunc

; Chemin disque d'un fichier du depot ("assets/images/skills/active/0.png").
; Les chemins stockes en base sont relatifs a assets\ : passer le prefixe.
Func _Test_RepoPath($sRelative)
    Return @ScriptDir & "\..\" & StringReplace(String($sRelative), "/", "\")
EndFunc

; Nombre de chemins de $aRelative ($sPrefix en tete) absents du disque. Les
; entrees vides ou NULL sont ignorees (colonne facultative).
Func _Test_CountMissingFiles($aRelative, $sPrefix = "")
    Local $iMissing = 0
    For $i = 0 To UBound($aRelative) - 1
        Local $sValue = String($aRelative[$i])
        If $sValue = "" Or StringLower($sValue) = "null" Then ContinueLoop
        If Not FileExists(_Test_RepoPath($sPrefix & $sValue)) Then
            $iMissing += 1
        EndIf
    Next
    Return $iMissing
EndFunc
