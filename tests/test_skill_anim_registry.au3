#include-once
#include "_assert.au3"

; Filet de securite du registre des modules d'animation de skill (US #978).
;
; POURQUOI CE TEST EXISTE : le registre branche ses hooks par NOM DE FONCTION,
; appeles par Call(). Or Call() sur un nom inexistant retourne "" avec
; @error = 0xDEAD, sans lever quoi que ce soit -- et Au3Check, qui ne voit qu'une
; chaine, ne dit rien non plus. Une coquille dans SkillAnim_RegisterAll() ferait
; donc mourir un hook EN SILENCE : un eleve resterait en l'air, une sonnerie
; continuerait de retentir, et rien ne le signalerait avant un test manuel.
;
; Le test est STATIQUE : il lit src\ au lieu de l'executer. main.au3 ouvre une
; fenetre et demarre le jeu, il n'est pas incluable depuis tests\ ; SkillAnimKit
; non plus, ses globals vivant dans l'en-tete de main.au3.
;
; Il verifie trois choses :
;   1. chaque nom de fonction enregistre existe bien dans src\*.au3 ;
;   2. chaque tableau $g_aXSkillIds declare dans main.au3 est enregistre, une
;      fois et une seule (un module oublie ne serait plus jamais mis en scene) ;
;   3. aucun id de skill n'appartient a deux modules (la table id -> proprietaire
;      rendrait alors la main au premier venu, au hasard de l'ordre) ;
;   4. chaque module qui bouge une table declare son hook de PREFILTRE
;      (issue #1032) et ce hook ne prend AUCUN parametre. Les deux fautes sont
;      muettes : un hook oublie fait retomber le dispatch dans son parcours
;      complet par table (la regression de perf que l'US a supprimee), et un hook
;      qui attend un parametre renvoie "" a un Call() sans argument, donc « pas
;      actif » -- le module ne bougerait plus aucune table.

Func _Test_RegistryReadFile($sName)
    Return FileRead(@ScriptDir & "\..\src\" & $sName)
EndFunc

; Concatene tous les src\*.au3 en gardant les lignes de code seules.
Func _Test_RegistryReadSources()
    Local $sDir = @ScriptDir & "\..\src\"
    Local $hSearch = FileFindFirstFile($sDir & "*.au3")
    If $hSearch = -1 Then Return ""

    Local $sAll = ""
    While 1
        Local $sFile = FileFindNextFile($hSearch)
        If @error Then ExitLoop
        $sAll &= FileRead($sDir & $sFile) & @LF
    WEnd
    FileClose($hSearch)
    Return $sAll
EndFunc

; Corps de SkillAnim_RegisterAll(), ou vivent tous les litteraux du registre.
Func _Test_RegistryGetRegisterAllBody()
    Local $sKit = _Test_RegistryReadFile("SkillAnimKit.au3")
    Local $iStart = StringInStr($sKit, "Func SkillAnim_RegisterAll()", 1)
    If $iStart = 0 Then Return ""
    Local $iEnd = StringInStr($sKit, @LF & "EndFunc", 1, 1, $iStart)
    If $iEnd = 0 Then Return ""
    Return StringMid($sKit, $iStart, $iEnd - $iStart)
EndFunc

Func Test_SkillAnimRegistry()
    _Test_Section("Registre des animations de skill (#978)")

    Local $sBody = _Test_RegistryGetRegisterAllBody()
    _ok($sBody <> "", "SkillAnim_RegisterAll() est lisible dans src\SkillAnimKit.au3")
    If $sBody = "" Then Return

    Local $sSources = _Test_RegistryReadSources()
    _ok(StringLen($sSources) > 0, "les sources src\*.au3 sont lisibles")

    ; --- 1. Tout nom de hook enregistre designe une fonction qui existe -------
    ; Les litteraux du registre sont soit un prefixe de module ("SkillScore"),
    ; soit un nom de hook ("SkillScore_Update"). Seuls les seconds contiennent
    ; un souligne : ce sont eux qui partent en Call().
    Local $aLiterals = StringRegExp($sBody, '"([A-Za-z0-9_]+)"', 3)
    If @error Then
        _ok(False, "des litteraux sont enregistres")
        Return
    EndIf

    Local $iHooks = 0
    Local $sMissing = ""
    Local $mSeenHook[]
    For $i = 0 To UBound($aLiterals) - 1
        Local $sName = $aLiterals[$i]
        If Not StringInStr($sName, "_") Then ContinueLoop
        If MapExists($mSeenHook, $sName) Then ContinueLoop
        $mSeenHook[$sName] = 1
        $iHooks += 1
        If Not StringRegExp($sSources, "(?m)^Func " & $sName & "\(") Then
            $sMissing &= " " & $sName
        EndIf
    Next
    _ok($iHooks > 0, "des hooks sont enregistres")
    _eq($sMissing, "", "tout hook enregistre existe dans src\ (introuvables :" & $sMissing & ")")

    ; --- 2. Chaque module a liste d'ids est enregistre une fois et une seule ---
    Local $sMain = _Test_RegistryReadFile("main.au3")
    Local $aDeclared = StringRegExp($sMain, '(?m)^Global (\$g_a\w+SkillIds)\[', 3)
    If @error Then
        _ok(False, "main.au3 declare des tableaux $g_aXSkillIds")
        Return
    EndIf
    _ok(UBound($aDeclared) >= 33, "main.au3 declare au moins 33 tableaux d'ids (" & UBound($aDeclared) & ")")

    Local $sUnregistered = ""
    Local $sDuplicated = ""
    For $i = 0 To UBound($aDeclared) - 1
        Local $sArray = $aDeclared[$i]
        Local $aUses = StringRegExp($sBody, "\Q" & $sArray & "\E[,\)]", 3)
        Local $iCount = (@error ? 0 : UBound($aUses))
        If $iCount = 0 Then
            $sUnregistered &= " " & $sArray
        ElseIf $iCount > 1 Then
            $sDuplicated &= " " & $sArray
        EndIf
    Next
    _eq($sUnregistered, "", "tout tableau d'ids est enregistre (manquants :" & $sUnregistered & ")")
    _eq($sDuplicated, "", "aucun tableau d'ids n'est enregistre deux fois (doublons :" & $sDuplicated & ")")

    ; --- 3. Aucun id de skill ne figure dans deux tableaux --------------------
    ; Seuls les tableaux a ids litteraux sont comparables ici : trois entrees
    ; passent par une constante ($TEACH_SKILL_ID...), on ne les resout pas.
    Local $mOwner[]
    Local $sShared = ""
    Local $aDecls = StringRegExp($sMain, '(?m)^Global (\$g_a\w+SkillIds)\[\d+\] = \[([^\]]*)\]', 3)
    If @error Then
        _ok(False, "des tableaux d'ids sont initialises par litteral")
        Return
    EndIf
    For $i = 0 To UBound($aDecls) - 1 Step 2
        Local $sArray = $aDecls[$i]
        Local $aIds = StringSplit(StringStripWS($aDecls[$i + 1], 8), ",", 2)
        For $j = 0 To UBound($aIds) - 1
            Local $sId = $aIds[$j]
            If Not StringRegExp($sId, "^\d+$") Then ContinueLoop
            If MapExists($mOwner, $sId) Then
                $sShared &= " " & $sId & "(" & $mOwner[$sId] & "/" & $sArray & ")"
            Else
                $mOwner[$sId] = $sArray
            EndIf
        Next
    Next
    _eq($sShared, "", "aucun id n'appartient a deux modules (partages :" & $sShared & ")")

    ; --- 4. Tout mover declare un prefiltre sans parametre --------------------
    ; Les movers se reconnaissent a leur hook de table : *_IsHoppingTable pour un
    ; saut par slot, *_GetTableMoveOffset / *_GetTableHopOffset pour un mouvement
    ; libre. Le prefixe du module en decoule.
    Local $aMoveHooks = StringRegExp($sBody, '"(\w+)_(?:IsHoppingTable|GetTableMoveOffset|GetTableHopOffset)"', 3)
    If @error Then
        _ok(False, "des modules de deplacement de table sont enregistres")
        Return
    EndIf

    Local $mSeenMover[]
    Local $iMovers = 0
    Local $sNoActive = ""
    Local $sTakesArg = ""
    For $i = 0 To UBound($aMoveHooks) - 1
        Local $sPrefix = $aMoveHooks[$i]
        If MapExists($mSeenMover, $sPrefix) Then ContinueLoop
        $mSeenMover[$sPrefix] = 1
        $iMovers += 1

        Local $sActive = $sPrefix & "_IsTableMoveActive"
        If Not StringInStr($sBody, '"' & $sActive & '"', 1) Then
            $sNoActive &= " " & $sPrefix
            ContinueLoop
        EndIf
        ; Sans parametre : le prefiltre est appele par Call($sActive) tout court.
        If Not StringRegExp($sSources, "(?m)^Func " & $sActive & "\(\)") Then
            $sTakesArg &= " " & $sActive
        EndIf
    Next
    ; Depuis l'issue #1136 les partitions (SkillScore), celles des skills de James
    ; comme celles des attaques d'eleves, tiennent tous les mouvements de table des
    ; mises en scene ; s'y ajoute le glissement d'assise de l'arrivee en classe
    ; (StudentSit, issue #1295).
    _ok($iMovers >= 1, "au moins 1 module deplace une table (" & $iMovers & ")")
    _eq($sNoActive, "", "tout mover declare son prefiltre (sans :" & $sNoActive & ")")
    _eq($sTakesArg, "", "tout prefiltre s'ecrit sans parametre (fautifs :" & $sTakesArg & ")")
EndFunc
