#include-once
#include "SaveDb.au3"
#include "CareerStatsRules.au3"

; ============================================================================
; Statistiques de carriere (issue #1317)
; ----------------------------------------------------------------------------
; Compteurs cumules en memoire, ecrits dans save.records (cles « stat_* ») par
; CareerStats_Flush depuis Save_SaveGame : jamais une ecriture SQLite par coup.
;
;   CareerStats_Load   a l'ouverture de la sauvegarde (Game_OpenSave) : relit
;                      les totaux et demarre l'horloge du temps de jeu ;
;   CareerStats_Add    a chaque evenement compte (eleve battu, coup, achat...) ;
;   CareerStats_Get    total courant, temps de jeu en cours compris ;
;   CareerStats_Flush  ajoute le temps ecoule au temps de jeu et ecrit les
;                      compteurs modifies.
;
; Regles (cles, format) : CareerStatsRules.au3.
; ============================================================================

; Totaux courants : cle -> valeur.
Global $g_mCareerStats[]
; Cles modifiees depuis la derniere ecriture : cle -> True.
Global $g_mCareerStatsDirty[]
; Horloge du temps de jeu non encore ajoute a $CAREER_STAT_PLAY_SECONDS
; (0 : pas demarree).
Global $g_hCareerStatsTimer = 0

; Relit les statistiques de la sauvegarde et demarre l'horloge du temps de jeu.
Func CareerStats_Load()
    Local $mEmpty[]
    $g_mCareerStats = $mEmpty
    $g_mCareerStatsDirty = $mEmpty
    $g_hCareerStatsTimer = TimerInit()
    If $g_hSaveDb = 0 Then Return

    Local $hQuery, $aRow
    If _SQLite_Query($g_hSaveDb, "SELECT record_key, value FROM records WHERE substr(record_key, 1, " & _
            StringLen($CAREER_STAT_PREFIX) & ") = " & __CareerStats_Quote($CAREER_STAT_PREFIX), $hQuery) <> $SQLITE_OK Then Return
    While _SQLite_FetchData($hQuery, $aRow) = $SQLITE_OK
        $g_mCareerStats[String($aRow[0])] = Number($aRow[1])
    WEnd
    _SQLite_QueryFinalize($hQuery)
EndFunc

; Ajoute $fAmount au compteur $sKey (un montant nul ou negatif est ignore).
Func CareerStats_Add($sKey, $fAmount = 1)
    If Number($fAmount) <= 0 Then Return
    $g_mCareerStats[$sKey] = CareerStatsRules_Accumulate(__CareerStats_GetStored($sKey), $fAmount)
    $g_mCareerStatsDirty[$sKey] = True
EndFunc

; Total courant de $sKey ; pour le temps de jeu, l'horloge en cours comprise.
Func CareerStats_Get($sKey)
    Local $fValue = __CareerStats_GetStored($sKey)
    If $sKey = $CAREER_STAT_PLAY_SECONDS Then $fValue += __CareerStats_GetPendingSeconds()
    Return $fValue
EndFunc

; Ajoute le temps ecoule au temps de jeu puis ecrit les compteurs modifies.
; Appele dans la transaction de Save_SaveGame. Rend False si une ecriture echoue
; (le compteur reste a ecrire).
Func CareerStats_Flush()
    If $g_hCareerStatsTimer <> 0 Then
        CareerStats_Add($CAREER_STAT_PLAY_SECONDS, __CareerStats_GetPendingSeconds())
        $g_hCareerStatsTimer = TimerInit()
    EndIf
    If $g_hSaveDb = 0 Then Return False

    Local $bOk = True
    Local $aKeys = MapKeys($g_mCareerStatsDirty)
    ; Un seul lot, une seule signature de la sauvegarde (issue #1411).
    Save_BeginTx()
    For $i = 0 To UBound($aKeys) - 1
        Local $sKey = String($aKeys[$i])
        If Save_Exec("REPLACE INTO records (record_key, value) VALUES (" & __CareerStats_Quote($sKey) & _
                ", " & __CareerStats_SqlNumber(__CareerStats_GetStored($sKey)) & ")") = $SQLITE_OK Then
            MapRemove($g_mCareerStatsDirty, $sKey)
        Else
            $bOk = False
        EndIf
    Next
    If Not Save_CommitTx() Then $bOk = False
    Return $bOk
EndFunc

Func __CareerStats_GetStored($sKey)
    If Not MapExists($g_mCareerStats, $sKey) Then Return 0
    Return Number($g_mCareerStats[$sKey])
EndFunc

; Secondes ecoulees depuis le dernier ajout au temps de jeu.
Func __CareerStats_GetPendingSeconds()
    If $g_hCareerStatsTimer = 0 Then Return 0
    Return TimerDiff($g_hCareerStatsTimer) / 1000
EndFunc

Func __CareerStats_Quote($sValue)
    Return "'" & StringReplace(String($sValue), "'", "''") & "'"
EndFunc

; Nombre en litteral SQL : point decimal, jamais de notation exponentielle.
Func __CareerStats_SqlNumber($fValue)
    Return StringFormat("%.3f", Number($fValue))
EndFunc
