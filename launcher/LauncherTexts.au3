#include-once
#include "LauncherTextsData.au3"

; Textes du launcher dans la langue du joueur (issue #1467).
;
; Le launcher doit fonctionner meme si game\ est absent ou abime : il ne lit pas
; game\lang. Les textes viennent de LauncherTextsData.au3, genere depuis
; lang\<locale>\ui.txt par tools\dump_launcher_texts.au3 et compile dans l'exe.

Global $g_mLauncherTexts[]          ; langue active : cle -> texte
Global $g_mLauncherTextsReference[] ; francais, repli et langue des journaux

; Charge la langue $sLocale ; une langue inconnue laisse le francais seul.
Func LauncherTexts_Init($sLocale)
    Local $mActive[], $mReference[]
    LauncherTextsData_Fill($mReference, "fr")
    If $sLocale <> "fr" Then LauncherTextsData_Fill($mActive, $sLocale)
    $g_mLauncherTexts = $mActive
    $g_mLauncherTextsReference = $mReference
EndFunc

; Texte de la cle $sKey, ::$sParam:: remplace par $vValue. Repli : francais, puis
; "[cle]".
Func LauncherTexts_Get($sKey, $sParam = "", $vValue = "")
    Local $sText = "[" & $sKey & "]"
    If MapExists($g_mLauncherTexts, $sKey) Then
        $sText = $g_mLauncherTexts[$sKey]
    ElseIf MapExists($g_mLauncherTextsReference, $sKey) Then
        $sText = $g_mLauncherTextsReference[$sKey]
    EndIf
    If $sParam <> "" Then $sText = StringReplace($sText, "::" & $sParam & "::", $vValue)
    Return $sText
EndFunc

; Texte francais, pour les journaux (toujours dans la meme langue).
Func LauncherTexts_GetReference($sKey)
    If MapExists($g_mLauncherTextsReference, $sKey) Then Return $g_mLauncherTextsReference[$sKey]
    Return "[" & $sKey & "]"
EndFunc
