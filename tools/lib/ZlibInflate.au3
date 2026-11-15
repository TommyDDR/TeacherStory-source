#include-once

; Decompression zlib / deflate (RFC 1950 / RFC 1951) en AutoIt pur (issue #1141).
;
; Sert a l'outil de generation de la spritesheet de James : les bitmaps d'un .fla
; (archive XFL) sont stockes dans bin/*.dat, en ARGB compresse par zlib, et
; Windows n'expose aucune API zlib appelable sans dependance externe.
;
; Algorithme de "puff" (zlib/contrib/puff, Mark Adler) : decodage Huffman
; canonique bit a bit, sans table d'acceleration. Lent (quelques centaines de Ko
; par seconde) mais suffisant pour des sprites de quelques Ko, et court a relire.
;
; API :
;   Zlib_Inflate($bData)     -> Binary decompresse d'un flux zlib (entete 2 octets)
;   Zlib_InflateRaw($bData)  -> Binary decompresse d'un flux deflate brut
; En cas d'erreur : Binary vide et @error <> 0 (1 = flux tronque, 2 = bloc
; invalide, 3 = code Huffman invalide, 4 = distance hors fenetre, 5 = entete zlib).

Global Const $__ZLIB_LEN_BASE[29] = [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, _
        35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258]
Global Const $__ZLIB_LEN_EXTRA[29] = [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, _
        3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0]
Global Const $__ZLIB_DIST_BASE[30] = [1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, _
        257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577]
Global Const $__ZLIB_DIST_EXTRA[30] = [0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, _
        7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13]
; Ordre de lecture des longueurs du code des longueurs (bloc dynamique).
Global Const $__ZLIB_CLEN_ORDER[19] = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15]

; Etat du decodeur (un seul flux a la fois : l'outil est mono-tache).
Global $__g_tZlibIn = 0
Global $__g_iZlibInLen = 0
Global $__g_iZlibInPos = 0      ; octets deja consommes
Global $__g_iZlibBitBuf = 0
Global $__g_iZlibBitCnt = 0
Global $__g_tZlibOut = 0
Global $__g_iZlibOutCap = 0
Global $__g_iZlibOutLen = 0
Global $__g_iZlibError = 0

Func Zlib_Inflate($bData)
    $bData = Binary($bData)
    If BinaryLen($bData) < 2 Then Return SetError(5, 0, Binary(""))
    Local $iCmf = Int(BinaryMid($bData, 1, 1))
    Local $iFlg = Int(BinaryMid($bData, 2, 1))
    ; Methode 8 (deflate), controle (CMF*256 + FLG) multiple de 31, pas de dictionnaire.
    If BitAND($iCmf, 0x0F) <> 8 Or Mod($iCmf * 256 + $iFlg, 31) <> 0 Or BitAND($iFlg, 0x20) <> 0 Then
        Return SetError(5, 0, Binary(""))
    EndIf
    Local $bOut = Zlib_InflateRaw(BinaryMid($bData, 3))
    Return SetError(@error, 0, $bOut)
EndFunc

Func Zlib_InflateRaw($bData)
    $bData = Binary($bData)
    $__g_iZlibInLen = BinaryLen($bData)
    $__g_tZlibIn = DllStructCreate("byte[" & ($__g_iZlibInLen > 0 ? $__g_iZlibInLen : 1) & "]")
    If $__g_iZlibInLen > 0 Then DllStructSetData($__g_tZlibIn, 1, $bData)
    $__g_iZlibInPos = 0
    $__g_iZlibBitBuf = 0
    $__g_iZlibBitCnt = 0
    $__g_iZlibOutCap = 4096
    If $__g_iZlibInLen * 4 > $__g_iZlibOutCap Then $__g_iZlibOutCap = $__g_iZlibInLen * 4
    $__g_tZlibOut = DllStructCreate("byte[" & $__g_iZlibOutCap & "]")
    $__g_iZlibOutLen = 0
    $__g_iZlibError = 0

    Local $iLast, $iType
    Do
        $iLast = __Zlib_Bits(1)
        $iType = __Zlib_Bits(2)
        If $__g_iZlibError Then ExitLoop
        Switch $iType
            Case 0
                __Zlib_Stored()
            Case 1
                __Zlib_Fixed()
            Case 2
                __Zlib_Dynamic()
            Case Else
                $__g_iZlibError = 2
        EndSwitch
    Until $iLast = 1 Or $__g_iZlibError <> 0

    Local $iErr = $__g_iZlibError
    Local $bOut = Binary("")
    If $iErr = 0 And $__g_iZlibOutLen > 0 Then
        Local $tView = DllStructCreate("byte[" & $__g_iZlibOutLen & "]", DllStructGetPtr($__g_tZlibOut))
        $bOut = DllStructGetData($tView, 1)
    EndIf
    $__g_tZlibIn = 0
    $__g_tZlibOut = 0
    Return SetError($iErr, 0, $bOut)
EndFunc

; Lit $iNeed bits (LSB d'abord, ordre deflate).
Func __Zlib_Bits($iNeed)
    Local $iVal = $__g_iZlibBitBuf
    While $__g_iZlibBitCnt < $iNeed
        If $__g_iZlibInPos >= $__g_iZlibInLen Then
            $__g_iZlibError = 1
            Return 0
        EndIf
        $__g_iZlibInPos += 1
        $iVal = BitOR($iVal, BitShift(DllStructGetData($__g_tZlibIn, 1, $__g_iZlibInPos), -$__g_iZlibBitCnt))
        $__g_iZlibBitCnt += 8
    WEnd
    $__g_iZlibBitBuf = BitShift($iVal, $iNeed)
    $__g_iZlibBitCnt -= $iNeed
    Return BitAND($iVal, BitShift(1, -$iNeed) - 1)
EndFunc

Func __Zlib_PutByte($iByte)
    If $__g_iZlibOutLen >= $__g_iZlibOutCap Then
        Local $iNewCap = $__g_iZlibOutCap * 2
        Local $tNew = DllStructCreate("byte[" & $iNewCap & "]")
        Local $tOld = DllStructCreate("byte[" & $__g_iZlibOutLen & "]", DllStructGetPtr($__g_tZlibOut))
        DllStructSetData($tNew, 1, DllStructGetData($tOld, 1))
        $__g_tZlibOut = $tNew
        $__g_iZlibOutCap = $iNewCap
    EndIf
    $__g_iZlibOutLen += 1
    DllStructSetData($__g_tZlibOut, 1, $iByte, $__g_iZlibOutLen)
EndFunc

; Bloc non compresse : realignement sur l'octet, LEN puis NLEN puis LEN octets.
Func __Zlib_Stored()
    $__g_iZlibBitBuf = 0
    $__g_iZlibBitCnt = 0
    If $__g_iZlibInPos + 4 > $__g_iZlibInLen Then
        $__g_iZlibError = 1
        Return
    EndIf
    Local $iLen = DllStructGetData($__g_tZlibIn, 1, $__g_iZlibInPos + 1) + 256 * DllStructGetData($__g_tZlibIn, 1, $__g_iZlibInPos + 2)
    Local $iNLen = DllStructGetData($__g_tZlibIn, 1, $__g_iZlibInPos + 3) + 256 * DllStructGetData($__g_tZlibIn, 1, $__g_iZlibInPos + 4)
    $__g_iZlibInPos += 4
    If $iLen <> BitXOR($iNLen, 0xFFFF) Then
        $__g_iZlibError = 2
        Return
    EndIf
    If $__g_iZlibInPos + $iLen > $__g_iZlibInLen Then
        $__g_iZlibError = 1
        Return
    EndIf
    For $i = 1 To $iLen
        __Zlib_PutByte(DllStructGetData($__g_tZlibIn, 1, $__g_iZlibInPos + $i))
    Next
    $__g_iZlibInPos += $iLen
EndFunc

; Construit un code Huffman canonique : $aCount[l] = nombre de codes de longueur
; l, $aSymbol = symboles tries par longueur puis par valeur.
Func __Zlib_Construct(ByRef $aCount, ByRef $aSymbol, ByRef $aLengths, $iFrom, $iN)
    Local $aC[16]
    For $l = 0 To 15
        $aC[$l] = 0
    Next
    For $s = 0 To $iN - 1
        $aC[$aLengths[$iFrom + $s]] += 1
    Next
    Local $aOffs[16]
    $aOffs[1] = 0
    For $l = 1 To 14
        $aOffs[$l + 1] = $aOffs[$l] + $aC[$l]
    Next
    Local $aS[$iN]
    For $s = 0 To $iN - 1
        Local $iL = $aLengths[$iFrom + $s]
        If $iL <> 0 Then
            $aS[$aOffs[$iL]] = $s
            $aOffs[$iL] += 1
        EndIf
    Next
    $aCount = $aC
    $aSymbol = $aS
EndFunc

; Decode un symbole avec le code ($aCount, $aSymbol).
Func __Zlib_Decode(ByRef $aCount, ByRef $aSymbol)
    Local $iCode = 0, $iFirst = 0, $iIndex = 0, $iCount
    For $iLen = 1 To 15
        $iCode = BitOR($iCode, __Zlib_Bits(1))
        If $__g_iZlibError Then Return -1
        $iCount = $aCount[$iLen]
        If $iCode - $iCount < $iFirst Then Return $aSymbol[$iIndex + ($iCode - $iFirst)]
        $iIndex += $iCount
        $iFirst = BitShift($iFirst + $iCount, -1)
        $iCode = BitShift($iCode, -1)
    Next
    $__g_iZlibError = 3
    Return -1
EndFunc

; Decode les symboles d'un bloc compresse jusqu'au symbole de fin (256).
Func __Zlib_Codes(ByRef $aLenCount, ByRef $aLenSym, ByRef $aDistCount, ByRef $aDistSym)
    Local $iSym, $iLen, $iDist, $iFrom
    While 1
        $iSym = __Zlib_Decode($aLenCount, $aLenSym)
        If $__g_iZlibError Then Return
        If $iSym < 256 Then
            __Zlib_PutByte($iSym)
        ElseIf $iSym = 256 Then
            Return
        Else
            $iSym -= 257
            If $iSym >= 29 Then
                $__g_iZlibError = 3
                Return
            EndIf
            $iLen = $__ZLIB_LEN_BASE[$iSym] + __Zlib_Bits($__ZLIB_LEN_EXTRA[$iSym])
            $iSym = __Zlib_Decode($aDistCount, $aDistSym)
            If $__g_iZlibError Then Return
            If $iSym >= 30 Then
                $__g_iZlibError = 3
                Return
            EndIf
            $iDist = $__ZLIB_DIST_BASE[$iSym] + __Zlib_Bits($__ZLIB_DIST_EXTRA[$iSym])
            If $__g_iZlibError Then Return
            If $iDist > $__g_iZlibOutLen Then
                $__g_iZlibError = 4
                Return
            EndIf
            ; Copie octet par octet : la source peut chevaucher la destination.
            For $i = 1 To $iLen
                $iFrom = $__g_iZlibOutLen - $iDist + 1
                __Zlib_PutByte(DllStructGetData($__g_tZlibOut, 1, $iFrom))
            Next
        EndIf
    WEnd
EndFunc

; Bloc a codes fixes (RFC 1951 3.2.6).
Func __Zlib_Fixed()
    Static Local $bBuilt = False, $aLenCount, $aLenSym, $aDistCount, $aDistSym
    If Not $bBuilt Then
        Local $aLengths[320]
        For $s = 0 To 143
            $aLengths[$s] = 8
        Next
        For $s = 144 To 255
            $aLengths[$s] = 9
        Next
        For $s = 256 To 279
            $aLengths[$s] = 7
        Next
        For $s = 280 To 287
            $aLengths[$s] = 8
        Next
        For $s = 288 To 319
            $aLengths[$s] = 5
        Next
        __Zlib_Construct($aLenCount, $aLenSym, $aLengths, 0, 288)
        __Zlib_Construct($aDistCount, $aDistSym, $aLengths, 288, 30)
        $bBuilt = True
    EndIf
    __Zlib_Codes($aLenCount, $aLenSym, $aDistCount, $aDistSym)
EndFunc

; Bloc a codes dynamiques (RFC 1951 3.2.7).
Func __Zlib_Dynamic()
    Local $iNLen = __Zlib_Bits(5) + 257
    Local $iNDist = __Zlib_Bits(5) + 1
    Local $iNCode = __Zlib_Bits(4) + 4
    If $__g_iZlibError Then Return
    If $iNLen > 286 Or $iNDist > 30 Then
        $__g_iZlibError = 2
        Return
    EndIf

    Local $aLengths[320]
    For $i = 0 To 319
        $aLengths[$i] = 0
    Next
    For $i = 0 To $iNCode - 1
        $aLengths[$__ZLIB_CLEN_ORDER[$i]] = __Zlib_Bits(3)
    Next
    If $__g_iZlibError Then Return
    Local $aCodeCount, $aCodeSym
    __Zlib_Construct($aCodeCount, $aCodeSym, $aLengths, 0, 19)

    ; Longueurs des codes litteraux/longueurs puis distances, en un seul tableau.
    For $i = 0 To 319
        $aLengths[$i] = 0
    Next
    Local $iIndex = 0, $iSym, $iLen, $iRep
    While $iIndex < $iNLen + $iNDist
        $iSym = __Zlib_Decode($aCodeCount, $aCodeSym)
        If $__g_iZlibError Then Return
        If $iSym < 16 Then
            $aLengths[$iIndex] = $iSym
            $iIndex += 1
        Else
            $iLen = 0
            If $iSym = 16 Then
                If $iIndex = 0 Then
                    $__g_iZlibError = 2
                    Return
                EndIf
                $iLen = $aLengths[$iIndex - 1]
                $iRep = 3 + __Zlib_Bits(2)
            ElseIf $iSym = 17 Then
                $iRep = 3 + __Zlib_Bits(3)
            Else
                $iRep = 11 + __Zlib_Bits(7)
            EndIf
            If $__g_iZlibError Then Return
            If $iIndex + $iRep > $iNLen + $iNDist Then
                $__g_iZlibError = 2
                Return
            EndIf
            For $r = 1 To $iRep
                $aLengths[$iIndex] = $iLen
                $iIndex += 1
            Next
        EndIf
    WEnd
    If $aLengths[256] = 0 Then
        $__g_iZlibError = 2
        Return
    EndIf

    Local $aDistLengths[30]
    For $i = 0 To 29
        $aDistLengths[$i] = ($i < $iNDist) ? $aLengths[$iNLen + $i] : 0
    Next
    Local $aLenCount, $aLenSym, $aDistCount, $aDistSym
    __Zlib_Construct($aLenCount, $aLenSym, $aLengths, 0, $iNLen)
    __Zlib_Construct($aDistCount, $aDistSym, $aDistLengths, 0, 30)
    __Zlib_Codes($aLenCount, $aLenSym, $aDistCount, $aDistSym)
EndFunc
