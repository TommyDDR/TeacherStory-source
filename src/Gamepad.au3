#include-once
#include "GamepadRules.au3"

; ============================================================================
; Manette : lecture du peripherique (issue #1421)
; ----------------------------------------------------------------------------
; Une seule manette a la fois, lue une fois par image par Gamepad_Poll :
;   1. XInput (xinput1_4.dll, sinon xinput9_1_0.dll) : manettes Xbox et toute
;      manette presentee en XInput (Steam, DS4Windows...) ;
;   2. sinon winmm (joyGetPosEx) : DualShock 4, DualSense et manettes HID
;      generiques branchees telles quelles.
; XInput passe en premier : une manette Xbox se voit aussi dans winmm, et une
; manette Sony traduite en XInput par Steam y reste visible en HID. Les
; peripheriques Microsoft sont ignores cote winmm.
;
; Interroger un port vide coute cher (plusieurs ms pour XInput) : sans manette,
; les ports ne sont sondes que toutes les $GAMEPAD_SCAN_PERIOD_MS. Une manette
; debranchee est perdue a la premiere lecture en echec et la recherche reprend.
;
; Regles (boutons, POV, sticks, zone morte) : GamepadRules.au3.
; ============================================================================

Global Const $GAMEPAD_SCAN_PERIOD_MS = 3000
Global Const $GAMEPAD_XINPUT_PORTS = 4
; Peripheriques winmm sondes au plus (JOYSTICKID1..16).
Global Const $GAMEPAD_WINMM_MAX = 16
; joyGetPosEx : JOY_RETURNALL (0xFF) + JOY_RETURNPOVCTS (0x200), chapeau en
; continu pour avoir les diagonales.
Global Const $GAMEPAD_JOY_FLAGS = 0x2FF
Global Const $GAMEPAD_XINPUT_OK = 0

Global Enum $GAMEPAD_SOURCE_NONE = 0, $GAMEPAD_SOURCE_XINPUT, $GAMEPAD_SOURCE_WINMM

; DLL ouvertes a la premiere lecture : -1 = pas encore essaye, 0 = absente.
Global $g_hGamepadXInputDll = -1
Global $g_hGamepadWinmmDll = -1

; Manette lue : source, port / identifiant, famille, bornes des axes winmm.
Global $g_iGamepadSource = $GAMEPAD_SOURCE_NONE
Global $g_iGamepadIndex = -1
Global $g_iGamepadFamily = $PAD_FAMILY_NONE
; Identifiant produit (PID) de la manette HID retenue, 0 en XInput ou sans
; manette : distingue la DualSense de la DualShock 4 (icones de l'aide, #1439).
Global $g_iGamepadProductId = 0
; [X, Y, Z, R] x [min, max] (joyGetDevCaps).
Global $g_aGamepadAxisRange[4][2] = [[0, 65535], [0, 65535], [0, 65535], [0, 65535]]
Global $g_hGamepadScanTimer = 0

; Etat de l'image : boutons abstraits ($PAD_BTN_*) courants et precedents, sticks
; apres zone morte (Y vers le bas positif).
Global $g_iGamepadButtons = 0
Global $g_iGamepadPrevButtons = 0
Global $g_fGamepadLeftX = 0
Global $g_fGamepadLeftY = 0
Global $g_fGamepadRightX = 0
Global $g_fGamepadRightY = 0

; Structures reutilisees d'une image a l'autre.
Global $g_tGamepadXState = 0
Global $g_tGamepadJoyInfo = 0
Global $g_tGamepadJoyCaps = 0

; Une lecture par image (Input_Handle). Renvoie True si une manette est lue.
Func Gamepad_Poll()
    $g_iGamepadPrevButtons = $g_iGamepadButtons
    If $g_iGamepadSource = $GAMEPAD_SOURCE_NONE Then
        If $g_hGamepadScanTimer <> 0 And TimerDiff($g_hGamepadScanTimer) < $GAMEPAD_SCAN_PERIOD_MS Then
            Gamepad_ClearState()
            Return False
        EndIf
        $g_hGamepadScanTimer = TimerInit()
        If Not Gamepad_Scan() Then
            Gamepad_ClearState()
            Return False
        EndIf
    EndIf
    Local $bRead = False
    If $g_iGamepadSource = $GAMEPAD_SOURCE_XINPUT Then
        $bRead = Gamepad_ReadXInput($g_iGamepadIndex)
    ElseIf $g_iGamepadSource = $GAMEPAD_SOURCE_WINMM Then
        $bRead = Gamepad_ReadWinmm($g_iGamepadIndex)
    EndIf
    If Not $bRead Then
        ; Debranchee : la recherche reprend a la prochaine periode.
        Log_Info("Manette deconnectee")
        $g_iGamepadSource = $GAMEPAD_SOURCE_NONE
        $g_iGamepadIndex = -1
        $g_iGamepadFamily = $PAD_FAMILY_NONE
        $g_iGamepadProductId = 0
        $g_hGamepadScanTimer = TimerInit()
        Gamepad_ClearState()
        Return False
    EndIf
    Return True
EndFunc

Func Gamepad_IsConnected()
    Return $g_iGamepadSource <> $GAMEPAD_SOURCE_NONE
EndFunc

Func Gamepad_GetFamily()
    Return $g_iGamepadFamily
EndFunc

Func Gamepad_GetProductId()
    Return $g_iGamepadProductId
EndFunc

; Bouton abstrait maintenu.
Func Gamepad_IsDown($iButton)
    Return BitAND($g_iGamepadButtons, $iButton) <> 0
EndFunc

; Front montant d'un bouton abstrait (appuye a cette image).
Func Gamepad_IsPressed($iButton)
    Return BitAND($g_iGamepadButtons, $iButton) <> 0 And BitAND($g_iGamepadPrevButtons, $iButton) = 0
EndFunc

; Front montant d'au moins un des boutons du masque $iMask.
Func Gamepad_IsAnyPressed($iMask)
    Return BitAND($g_iGamepadButtons, BitNOT($g_iGamepadPrevButtons), $iMask) <> 0
EndFunc

; Un bouton vient d'etre appuye, ou un stick est sorti de sa zone morte : la
; manette est en main.
Func Gamepad_HasActivity()
    If BitAND($g_iGamepadButtons, BitNOT($g_iGamepadPrevButtons)) <> 0 Then Return True
    Return ($g_fGamepadLeftX <> 0 Or $g_fGamepadLeftY <> 0 Or $g_fGamepadRightX <> 0 Or $g_fGamepadRightY <> 0)
EndFunc

Func Gamepad_ClearState()
    $g_iGamepadButtons = 0
    $g_fGamepadLeftX = 0
    $g_fGamepadLeftY = 0
    $g_fGamepadRightX = 0
    $g_fGamepadRightY = 0
EndFunc

; --- Recherche ----------------------------------------------------------------

; Premiere manette trouvee, XInput d'abord. True si une manette est retenue.
Func Gamepad_Scan()
    If Gamepad_EnsureXInput() Then
        For $i = 0 To $GAMEPAD_XINPUT_PORTS - 1
            If Gamepad_ReadXInput($i) Then
                $g_iGamepadSource = $GAMEPAD_SOURCE_XINPUT
                $g_iGamepadIndex = $i
                $g_iGamepadFamily = $PAD_FAMILY_XINPUT
                $g_iGamepadProductId = 0
                Log_Info("Manette XInput connectee (port " & $i & ")")
                Return True
            EndIf
        Next
    EndIf
    If Gamepad_EnsureWinmm() Then
        Local $aNum = DllCall($g_hGamepadWinmmDll, "uint", "joyGetNumDevs")
        Local $iNum = (@error Or Not IsArray($aNum)) ? 0 : Int($aNum[0])
        If $iNum > $GAMEPAD_WINMM_MAX Then $iNum = $GAMEPAD_WINMM_MAX
        For $i = 0 To $iNum - 1
            ; Presence d'abord (lecture bon marche), capacites seulement apres.
            If Not Gamepad_ReadWinmm($i) Then ContinueLoop
            Local $iFamily = Gamepad_ReadWinmmCaps($i)
            If $iFamily = $PAD_FAMILY_NONE Or $iFamily = $PAD_FAMILY_XINPUT Then ContinueLoop
            $g_iGamepadFamily = $iFamily
            $g_iGamepadProductId = DllStructGetData($g_tGamepadJoyCaps, "pid")
            If Gamepad_ReadWinmm($i) Then
                $g_iGamepadSource = $GAMEPAD_SOURCE_WINMM
                $g_iGamepadIndex = $i
                Log_Info("Manette HID connectee (" & ($iFamily = $PAD_FAMILY_SONY ? "Sony" : "generique") & ", id " & $i & ")")
                Return True
            EndIf
        Next
        $g_iGamepadFamily = $PAD_FAMILY_NONE
        $g_iGamepadProductId = 0
    EndIf
    Return False
EndFunc

Func Gamepad_EnsureXInput()
    If $g_hGamepadXInputDll = -1 Then
        $g_hGamepadXInputDll = 0
        Local $aNames[3] = ["xinput1_4.dll", "xinput9_1_0.dll", "xinput1_3.dll"]
        For $sName In $aNames
            Local $hDll = DllOpen($sName)
            If $hDll <> -1 Then
                $g_hGamepadXInputDll = $hDll
                ExitLoop
            EndIf
        Next
        $g_tGamepadXState = DllStructCreate("dword packet;word buttons;byte lt;byte rt;short lx;short ly;short rx;short ry")
    EndIf
    Return $g_hGamepadXInputDll <> 0
EndFunc

Func Gamepad_EnsureWinmm()
    If $g_hGamepadWinmmDll = -1 Then
        $g_hGamepadWinmmDll = DllOpen("winmm.dll")
        If $g_hGamepadWinmmDll = -1 Then $g_hGamepadWinmmDll = 0
        ; JOYINFOEX : 13 DWORD.
        $g_tGamepadJoyInfo = DllStructCreate("dword size;dword flags;dword x;dword y;dword z;dword r;dword u;dword v;" & _
                "dword buttons;dword buttonNumber;dword pov;dword reserved1;dword reserved2")
        ; JOYCAPSW.
        $g_tGamepadJoyCaps = DllStructCreate("word mid;word pid;wchar name[32];uint xmin;uint xmax;uint ymin;uint ymax;" & _
                "uint zmin;uint zmax;uint numButtons;uint periodMin;uint periodMax;uint rmin;uint rmax;uint umin;uint umax;" & _
                "uint vmin;uint vmax;uint caps;uint maxAxes;uint numAxes;uint maxButtons;wchar regKey[32];wchar oemVxd[260]")
    EndIf
    Return $g_hGamepadWinmmDll <> 0
EndFunc

; Famille du peripherique winmm $iId (et bornes de ses axes), $PAD_FAMILY_NONE
; s'il ne repond pas.
Func Gamepad_ReadWinmmCaps($iId)
    Local $aRet = DllCall($g_hGamepadWinmmDll, "uint", "joyGetDevCapsW", "uint_ptr", $iId, _
            "struct*", $g_tGamepadJoyCaps, "uint", DllStructGetSize($g_tGamepadJoyCaps))
    If @error Or Not IsArray($aRet) Or $aRet[0] <> 0 Then Return $PAD_FAMILY_NONE
    Local $aAxes[4] = ["x", "y", "z", "r"]
    For $i = 0 To 3
        $g_aGamepadAxisRange[$i][0] = DllStructGetData($g_tGamepadJoyCaps, $aAxes[$i] & "min")
        $g_aGamepadAxisRange[$i][1] = DllStructGetData($g_tGamepadJoyCaps, $aAxes[$i] & "max")
        If $g_aGamepadAxisRange[$i][1] <= $g_aGamepadAxisRange[$i][0] Then
            $g_aGamepadAxisRange[$i][0] = 0
            $g_aGamepadAxisRange[$i][1] = 65535
        EndIf
    Next
    Return GamepadRules_FamilyFromIds(DllStructGetData($g_tGamepadJoyCaps, "mid"), DllStructGetData($g_tGamepadJoyCaps, "pid"))
EndFunc

; --- Lecture ------------------------------------------------------------------

; Port XInput $iPort : True et etat de l'image rempli si une manette y repond.
Func Gamepad_ReadXInput($iPort)
    Local $aRet = DllCall($g_hGamepadXInputDll, "dword", "XInputGetState", "dword", $iPort, "struct*", $g_tGamepadXState)
    If @error Or Not IsArray($aRet) Or $aRet[0] <> $GAMEPAD_XINPUT_OK Then Return False
    $g_iGamepadButtons = GamepadRules_MapXInputButtons(DllStructGetData($g_tGamepadXState, "buttons"), _
            DllStructGetData($g_tGamepadXState, "lt"), DllStructGetData($g_tGamepadXState, "rt"))
    ; Haut positif en XInput : Y inverse pour l'ecran.
    $g_fGamepadLeftX = GamepadRules_ApplyDeadzone(GamepadRules_NormalizeXInputThumb(DllStructGetData($g_tGamepadXState, "lx")))
    $g_fGamepadLeftY = GamepadRules_ApplyDeadzone(-GamepadRules_NormalizeXInputThumb(DllStructGetData($g_tGamepadXState, "ly")))
    $g_fGamepadRightX = GamepadRules_ApplyDeadzone(GamepadRules_NormalizeXInputThumb(DllStructGetData($g_tGamepadXState, "rx")))
    $g_fGamepadRightY = GamepadRules_ApplyDeadzone(-GamepadRules_NormalizeXInputThumb(DllStructGetData($g_tGamepadXState, "ry")))
    Return True
EndFunc

; Peripherique winmm $iId : True et etat de l'image rempli s'il repond. Sticks :
; gauche = X / Y, droit = Z / R (disposition des manettes Sony et des manettes
; HID courantes).
Func Gamepad_ReadWinmm($iId)
    DllStructSetData($g_tGamepadJoyInfo, "size", DllStructGetSize($g_tGamepadJoyInfo))
    DllStructSetData($g_tGamepadJoyInfo, "flags", $GAMEPAD_JOY_FLAGS)
    Local $aRet = DllCall($g_hGamepadWinmmDll, "uint", "joyGetPosEx", "uint", $iId, "struct*", $g_tGamepadJoyInfo)
    If @error Or Not IsArray($aRet) Or $aRet[0] <> 0 Then Return False
    $g_iGamepadButtons = GamepadRules_MapHidButtons(DllStructGetData($g_tGamepadJoyInfo, "buttons"), _
            DllStructGetData($g_tGamepadJoyInfo, "pov"))
    $g_fGamepadLeftX = Gamepad_WinmmAxis("x", 0)
    $g_fGamepadLeftY = Gamepad_WinmmAxis("y", 1)
    $g_fGamepadRightX = Gamepad_WinmmAxis("z", 2)
    $g_fGamepadRightY = Gamepad_WinmmAxis("r", 3)
    Return True
EndFunc

Func Gamepad_WinmmAxis($sField, $iAxis)
    Return GamepadRules_ApplyDeadzone(GamepadRules_NormalizeAxis(DllStructGetData($g_tGamepadJoyInfo, $sField), _
            $g_aGamepadAxisRange[$iAxis][0], $g_aGamepadAxisRange[$iAxis][1]))
EndFunc
