#include <GDIPlus.au3>
; Game_ProjectPath vient d'engine\GamePaths.au3, deja inclus par main.au3 via
; Localization.au3 et SaveDb.au3. Pas d'#include "GamePaths.au3" ici : Au3Stripper
; (build de release, #1091) resout les #include "..." depuis le dossier du script
; principal, pas depuis celui du fichier qui les ecrit.

Func Render_LoadImage($sPath)
    Local $sFullPath = Game_ProjectPath($sPath)
    If Not FileExists($sFullPath) Then
        Log_Warn("Image introuvable : " & $sPath)
        Return 0
    EndIf

    Local $hImage = _GDIPlus_ImageLoadFromFile($sFullPath)
    If $hImage = 0 Then
        Log_Warn("Image illisible : " & $sPath)
        Return 0
    EndIf

    ; Conversion en 32bppPARGB : GDI+ blende les sources pre-multipliees
    ; nettement plus vite (pas de premultiplication par pixel a chaque
    ; DrawImage). Les LockBits existants demandent explicitement le format
    ; ARGB, GDI+ convertit au lock — aucune autre adaptation requise.
    Local $iWidth = _GDIPlus_ImageGetWidth($hImage)
    Local $iHeight = _GDIPlus_ImageGetHeight($hImage)
    If $iWidth > 0 And $iHeight > 0 Then
        Local $hPremultiplied = _GDIPlus_BitmapCloneArea($hImage, 0, 0, $iWidth, $iHeight, $GDIP_PXF32PARGB)
        If $hPremultiplied <> 0 Then
            _GDIPlus_ImageDispose($hImage)
            $hImage = $hPremultiplied
        EndIf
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
