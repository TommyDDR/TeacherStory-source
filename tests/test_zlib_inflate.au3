#include-once
#include "..\tools\lib\ZlibInflate.au3"
#include "_assert.au3"

; Tests de la decompression zlib en AutoIt pur (issue #1141), utilisee par
; l'outil de generation de la spritesheet de James pour lire les bitmaps du .fla.
;
; Vecteurs produits par System.IO.Compression.DeflateStream (.NET) : un bloc a
; codes fixes, un bloc a codes dynamiques, plus un bloc non compresse ecrit a la
; main. Les trois types de blocs deflate sont ainsi couverts.

Func Test_ZlibInflate()
    _Test_Section("ZlibInflate")

    ; --- Bloc non compresse (type 0) -----------------------------------------
    Local $bOut = Zlib_InflateRaw(Binary("0x010500FAFF68656C6C6F"))
    _eq(@error, 0, "bloc stocke : pas d'erreur")
    _eq(BinaryToString($bOut), "hello", "bloc stocke : contenu")

    ; --- Bloc a codes fixes (type 1), avec references arriere ------------------
    Local $sFixed = "hello hello hello hello hello hello world"
    $bOut = Zlib_InflateRaw(Binary("0xCB48CDC9C957C8C04B96E717E5A40000"))
    _eq(@error, 0, "codes fixes : pas d'erreur")
    _eq(BinaryToString($bOut), $sFixed, "codes fixes : contenu")

    ; --- Meme flux enveloppe zlib (entete 78 9C + adler32) ---------------------
    $bOut = Zlib_Inflate(Binary("0x789CCB48CDC9C957C8C04B96E717E5A40000415B0F61"))
    _eq(@error, 0, "zlib : pas d'erreur")
    _eq(BinaryToString($bOut), $sFixed, "zlib : contenu")

    ; --- Bloc a codes dynamiques (type 2) --------------------------------------
    Local $sDynamic = "The quick brown fox jumps over the lazy dog. Pack my box with five dozen liquor jugs! " & _
            "The quick brown fox jumps over the lazy dog again, 0123456789 0123456789 " & _
            "ABCDEFGHIJKLMNOPQRSTUVWXYZ abcdefghijklmnopqrstuvwxyz zyxwvutsrqponmlkjihgfedcba"
    $bOut = Zlib_InflateRaw(Binary("0x8D8C3712C2301405AFF2E919861C4A7206032676922DC972906CD9723A3D2A29E9DECCEE3EDB" & _
            "239068EE0480952C04505982AFA3380599130599C121AA2B70256B81858C1755808D54F0CC03CA7362504D04843CD15299" & _
            "96A50DB0FF7F05C410174D6877BABDFE60381A4F7EE774365F2C57EBCD76B73F1C4F67EB72BDD9F7C7F3F5FE00C28E4B28" & _
            "F3B81F84919071A2D24CE74559D550576591EB2C55492C4514063EF71825AE83D117"))
    _eq(@error, 0, "codes dynamiques : pas d'erreur")
    _eq(BinaryToString($bOut), $sDynamic, "codes dynamiques : contenu")

    ; --- Erreurs ----------------------------------------------------------------
    Zlib_InflateRaw(Binary("0xCB48CDC9"))
    _eq(@error, 1, "flux tronque : erreur 1")
    Zlib_Inflate(Binary("0x1234"))
    _eq(@error, 5, "entete zlib invalide : erreur 5")
EndFunc
