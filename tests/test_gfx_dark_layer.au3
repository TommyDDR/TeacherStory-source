#include-once
#include "_assert.au3"

; Tests de la couche SOMBRE du moteur de particules (US #1051).
;
; Le moteur additionne sa couche a la scene : une particule noire n'y ecrit rien.
; Le noir de « Demotivation » passe donc par une seconde couche, que Gfx_Composite
; SOUSTRAIT de la scene avec un petit proc machine. Ce test couvre les deux
; morceaux qui se cassent sans bruit :
;
;   1. LE PROC MACHINE. Une erreur d'encodage ne donne pas un pixel faux mais un
;      plantage, ou une soustraction qui ronge l'alpha du buffer. Gfx.au3 n'est pas
;      incluable seul (il lit l'etat du jeu) : les octets sont donc relus dans le
;      source et executes ici, sur l'architecture du runner, contre des valeurs
;      choisies a la main.
;   2. LE CABLAGE. Une couleur detournee que l'emission ne detourne pas, ou une
;      couche tracee que l'hote ne soustrait jamais, ne se voit qu'a l'ecran.

Func Test_GfxDarkLayer()
    _Test_Section("Couche sombre du moteur de particules (#1051)")

    Local $sGfx = FileRead(@ScriptDir & "\..\src\Gfx.au3")
    Local $sUtils = FileRead(@ScriptDir & "\..\src\gfx\Utils.au3")
    Local $sParticle = FileRead(@ScriptDir & "\..\src\gfx\Particle.au3")
    Local $sEngine = FileRead(@ScriptDir & "\..\src\gfx\ParticleEngine.au3")

    ; --- 1. Le proc de soustraction ----------------------------------------------
    Local $sSub = _Test_DarkFuncBody($sGfx, "Gfx_EnsureSubProc")
    _ok($sSub <> "", "Gfx_EnsureSubProc() est lisible")
    ; Le premier Binary est celui du 64 bits, le second celui du 32 bits.
    Local $aHex = StringRegExp($sSub, 'Binary\("(0x[0-9a-fA-F]+)"\)', 3)
    _ok(IsArray($aHex) And UBound($aHex) = 2, "le proc existe en 32 et en 64 bits")
    If IsArray($aHex) And UBound($aHex) = 2 Then
        _Test_DarkRunProc(Binary($aHex[(@AutoItX64 ? 0 : 1)]))
    EndIf

    ; --- 2. Le cablage -------------------------------------------------------------
    ; La composition SOUSTRAIT la couche sombre, et APRES l'addition : l'ombre doit
    ; recouvrir aussi les effets clairs qui passent dessous.
    Local $sComposite = _Test_DarkFuncBody($sGfx, "Gfx_Composite")
    Local $iAdd = StringInStr($sComposite, "$g_pGfxAddProc")
    Local $iSubCall = StringInStr($sComposite, "$g_pGfxSubProc")
    _ok($iAdd > 0 And $iSubCall > $iAdd, "Gfx_Composite soustrait la couche sombre apres l'addition")
    _ok(StringInStr($sComposite, "Renderer_GetDarkScaledBits()") > 0, _
            "Gfx_Composite lit la couche sombre agrandie")

    ; La couleur detournee est NOMMEE, tient dans la palette, et vaut du noir.
    Local $aBases = StringRegExp($sUtils, '(?m)^Global Const \$CFG_PALETTE_BASES\s*=\s*([0-9]+)', 3)
    Local $aBlack = StringRegExp($sUtils, '(?m)^Global Const \$FX_COL_ATTACK_BLACK\s*=\s*([0-9]+)', 3)
    _ok(IsArray($aBlack), "le noir des attaques est nomme dans la palette")
    If IsArray($aBases) And IsArray($aBlack) Then
        _ok(Int($aBlack[0]) < Int($aBases[0]), "le noir tient dans la palette ($CFG_PALETTE_BASES)")
        Local $aBase = _Test_DarkPaletteBase($sUtils)
        _ok(UBound($aBase) = Int($aBases[0]), "$g_aPaletteBase porte $CFG_PALETTE_BASES couleurs")
        If UBound($aBase) > Int($aBlack[0]) Then _
                _eq($aBase[Int($aBlack[0])], "0x000000", "la couleur de base du noir vaut 0x000000")
    EndIf

    ; C'est l'INDEX qui fait le detournement, construit une fois au demarrage.
    Local $sBuild = _Test_DarkFuncBody($sUtils, "Utils_BuildPalette")
    _ok(StringRegExp($sBuild, '\$g_abPaletteDark\[\$iSlot\]\s*=\s*\(Mod\(\$iSlot,\s*\$CFG_PALETTE_BASES\)\s*=\s*\$FX_COL_ATTACK_BLACK\)') = 1, _
            "Utils_BuildPalette marque toutes les variantes du noir comme sombres")

    ; L'emission des cercles detourne les slots sombres vers la troisieme liste.
    Local $sEmit = _Test_DarkFuncBody($sParticle, "Particle_UpdateAndEmit")
    _ok(StringInStr($sEmit, "If $g_abPaletteDark[$iColor] Then") > 0, _
            "l'emission des cercles teste la table des slots sombres")
    _ok(StringInStr($sEmit, "$g_bCircleDarkAny = True") > 0, _
            "l'emission signale qu'un cercle sombre est trace")
    ; Chaque entree de la liste ecrit son ARGB sombre (0 = aucun) : sans quoi un slot
    ; recycle garderait l'ombre de son occupant precedent.
    StringReplace($sEmit, "$g_aiCircleDark[$iCircleSlot] =", "")
    _ok(@extended >= 4, "toute entree de cercle ecrit son ARGB sombre, satellites compris")

    ; La couche est tracee a chaque pas de simulation.
    Local $sFrame = _Test_DarkFuncBody($sEngine, "Engine_Frame")
    _ok(StringInStr($sFrame, "Renderer_DrawDarkParticles()") > 0, _
            "Engine_Frame trace la couche sombre")
EndFunc

; Execute le proc sur des cas choisis a la main. Pixel = 0xAARRGGBB, en memoire BGRA.
Func _Test_DarkRunProc($bProc)
    Local $iLen = BinaryLen($bProc)
    Local $aMem = DllCall("kernel32.dll", "ptr", "VirtualAlloc", "ptr", 0, "ulong_ptr", $iLen, _
            "dword", 0x1000, "dword", 0x0040)
    If @error Or Not IsArray($aMem) Or $aMem[0] = 0 Then
        _ok(False, "allocation du proc de soustraction")
        Return
    EndIf
    Local $pProc = $aMem[0]
    DllStructSetData(DllStructCreate("byte[" & $iLen & "]", $pProc), 1, $bProc)

    ; Cas 1 : une ligne de 4 pixels.
    ;   - soustraction composante par composante, saturee a 0 ;
    ;   - l'ALPHA de la destination ne bouge jamais, quel que soit celui de la source.
    Local $tDst = DllStructCreate("dword[4]")
    Local $tSrc = DllStructCreate("dword[4]")
    Local $aD[4] = [0xAB804020, 0xFFFFFFFF, 0x00000000, 0x12C8C8C8]
    Local $aS[4] = [0xFF306030, 0xFF999999, 0xFFFFFFFF, 0x00646464]
    Local $aE[4] = [0xAB500000, 0xFF666666, 0x00000000, 0x12646464]
    For $i = 0 To 3
        DllStructSetData($tDst, 1, $aD[$i], $i + 1)
        DllStructSetData($tSrc, 1, $aS[$i], $i + 1)
    Next
    DllCallAddress("none", $pProc, "ptr", DllStructGetPtr($tDst), "ptr", DllStructGetPtr($tSrc), _
            "int", 1, "int", 16, "int", 16, "int", 16)
    For $i = 0 To 3
        _eq(Hex(DllStructGetData($tDst, 1, $i + 1), 8), Hex($aE[$i], 8), _
                "soustraction saturee, alpha conserve (pixel " & $i & ")")
    Next

    ; Cas 2 : des grilles, a pas de destination positif puis NEGATIF (la DIB du jeu
    ; est bottom-up). 680 pixels = une ligne de la game view.
    _ok(_Test_DarkGrid($pProc, 3, 680, False) = 0, "grille 3x680, pas positif")
    _ok(_Test_DarkGrid($pProc, 3, 680, True) = 0, "grille 3x680, pas negatif")
    _ok(_Test_DarkGrid($pProc, 5, 4, True) = 0, "grille 5x4, pas negatif")

    ; Cas 3 : zero ligne, rien n'est touche.
    DllStructSetData($tDst, 1, 0x11223344, 1)
    DllCallAddress("none", $pProc, "ptr", DllStructGetPtr($tDst), "ptr", DllStructGetPtr($tSrc), _
            "int", 0, "int", 16, "int", 16, "int", 16)
    _eq(Hex(DllStructGetData($tDst, 1, 1), 8), "11223344", "zero ligne : destination intacte")

    DllCall("kernel32.dll", "int", "VirtualFree", "ptr", $pProc, "ulong_ptr", 0, "dword", 0x4000)
EndFunc

; Destination 0x7F404040 partout, source = rang de la ligne + 1 sur chaque couleur et
; 0xFF d'alpha. Retourne le nombre de pixels faux.
Func _Test_DarkGrid($pProc, $iRows, $iW, $bNegDst)
    Local $iRowBytes = $iW * 4
    Local $tD = DllStructCreate("dword[" & ($iRows * $iW) & "]")
    Local $tS = DllStructCreate("dword[" & ($iRows * $iW) & "]")
    For $r = 0 To $iRows - 1
        For $c = 0 To $iW - 1
            DllStructSetData($tD, 1, 0x7F404040, $r * $iW + $c + 1)
            DllStructSetData($tS, 1, 0xFF000000 + ($r + 1) * 0x10101, $r * $iW + $c + 1)
        Next
    Next
    Local $pD = DllStructGetPtr($tD)
    Local $iDstStride = $iRowBytes
    If $bNegDst Then
        $pD += ($iRows - 1) * $iRowBytes
        $iDstStride = -$iRowBytes
    EndIf
    DllCallAddress("none", $pProc, "ptr", $pD, "ptr", DllStructGetPtr($tS), _
            "int", $iRows, "int", $iRowBytes, "int", $iDstStride, "int", $iRowBytes)

    Local $iBad = 0
    For $r = 0 To $iRows - 1
        ; La ligne r de la source tombe sur la ligne r de la destination, ou sur la
        ; ligne iRows-1-r quand la destination est parcourue a pas negatif.
        Local $iDr = $bNegDst ? ($iRows - 1 - $r) : $r
        Local $iExp = 0x7F000000 + (0x40 - ($r + 1)) * 0x10101
        For $c = 0 To $iW - 1
            If DllStructGetData($tD, 1, $iDr * $iW + $c + 1) <> $iExp Then $iBad += 1
        Next
    Next
    Return $iBad
EndFunc

; Corps d'une Func dans un source deja lu, de "Func Nom(" au EndFunc qui suit.
Func _Test_DarkFuncBody(ByRef $sSrc, $sFuncName)
    Local $iStart = StringInStr($sSrc, "Func " & $sFuncName & "(", 1)
    If $iStart = 0 Then Return ""
    Local $iEnd = StringInStr($sSrc, @LF & "EndFunc", 1, 1, $iStart)
    If $iEnd = 0 Then Return ""
    Return StringMid($sSrc, $iStart, $iEnd - $iStart)
EndFunc

; Les litteraux de $g_aPaletteBase, dans l'ordre : un element par couleur de base.
Func _Test_DarkPaletteBase(ByRef $sUtils)
    Local $aEmpty[0]
    Local $aBlock = StringRegExp($sUtils, '(?s)Global \$g_aPaletteBase\[\$CFG_PALETTE_BASES\]\s*=\s*\[(.*?)\]', 1)
    If Not IsArray($aBlock) Then Return $aEmpty
    Local $sList = StringRegExpReplace($aBlock[0], '\s_\s', ' ')
    $sList = StringStripWS($sList, 8)
    Return StringSplit($sList, ",", 2)
EndFunc
