#include <GDIPlus.au3>

Func Render_LoadImage($sPath)
    Local $sFullPath = Game_ProjectPath($sPath)
    If Not FileExists($sFullPath) Then
        Return 0
    EndIf

    Local $hImage = _GDIPlus_ImageLoadFromFile($sFullPath)
    If $hImage = 0 Then
        Return 0
    EndIf

    Return $hImage
EndFunc

Func Render_GetAssetWidth($iAsset)
    If $g_aAssets[$iAsset] = 0 Then
        Return 0
    EndIf

    If $g_aAssetWidths[$iAsset] <= 0 Then
        $g_aAssetWidths[$iAsset] = _GDIPlus_ImageGetWidth($g_aAssets[$iAsset])
    EndIf

    Return $g_aAssetWidths[$iAsset]
EndFunc

Func Render_GetAssetHeight($iAsset)
    If $g_aAssets[$iAsset] = 0 Then
        Return 0
    EndIf

    If $g_aAssetHeights[$iAsset] <= 0 Then
        $g_aAssetHeights[$iAsset] = _GDIPlus_ImageGetHeight($g_aAssets[$iAsset])
    EndIf

    Return $g_aAssetHeights[$iAsset]
EndFunc

Func Game_ProjectPath($sRelativePath)
    Return @ScriptDir & "\..\\" & StringReplace($sRelativePath, "/", "\")
EndFunc
