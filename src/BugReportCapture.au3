#include-once
#include <GDIPlus.au3>

; Image du jeu jointe aux signalements de bug (issue #1096).
;
; La source est le backbuffer du jeu (DIB section 32 bits creee par
; Render_CreateTargets), jamais l'ecran : aucune autre fenetre du joueur ne peut
; apparaitre sur l'image. GDI+ ignore le canal alpha d'un HBITMAP, le PNG est
; donc opaque, comme l'image affichee.
;
; Module a part pour rester testable seul : BugReportUi.au3 lit l'etat du jeu et
; ne peut pas etre inclus sans main.au3. GDI+ doit etre demarre.

; Enregistre le bitmap GDI $hHBitmap en PNG dans $sPath (remplace s'il existe).
; False si la copie ou l'ecriture echoue.
Func BugReportCapture_SavePng($hHBitmap, $sPath)
    If $hHBitmap = 0 Then Return False
    Local $hBitmap = _GDIPlus_BitmapCreateFromHBITMAP($hHBitmap)
    If @error Or $hBitmap = 0 Then Return False
    FileDelete($sPath)
    Local $bSaved = _GDIPlus_ImageSaveToFile($hBitmap, $sPath)
    _GDIPlus_BitmapDispose($hBitmap)
    Return ($bSaved And FileExists($sPath) = 1)
EndFunc
