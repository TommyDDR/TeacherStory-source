#include-once

; Parole deformee de James sous le chapeau templier (issue #1154).
;
; Teacher.distortSpeech de l'original (iso/Teacher.hx l. 424) : avec le casque
; du templier (hat == 3), chaque replique que James prononce (Iso.say et
; Iso.ambiant) devient un marmonnement. Les bulles d'evenement (Iso.event) ne
; sont pas des paroles et restent lisibles.
;
; La replique est lue caractere par caractere. Les separateurs (espace, point,
; virgule, "!" et "?") sont recopies tels quels ; chaque mot qu'ils
; delimitent est remplace par un tirage du groupe long (4 lettres ou plus) ou
; court (2 ou 3 lettres) de random.txt, un tirage par mot. Un mot d'une lettre
; est garde.
;
; Deux ecarts assumes avec l'original, dont le code perdait du texte :
; - un mot d'une lettre y disparaissait (seul son separateur etait recopie) ;
; - le dernier mot y disparaissait quand la replique ne finissait pas par un
;   separateur. Ici la fin de la replique compte comme un separateur.
;
; Logique pure : le tirage est delegue a une fonction nommee
; ($sPickFunc($bLong) -> marmonnement), celle du jeu lit random.txt
; (TeacherCutscene_PickMumble), celle des tests est deterministe
; (tests/test_teacher_speech.au3).

; Chapeau qui etouffe la parole de James (cle de la colonne `chapeau` de la
; table `valeurs`).
Global Const $TEACHER_SPEECH_MUFFLED_HAT = "templier"
; Caracteres qui separent les mots. Tout le reste (lettres, apostrophe, tiret,
; chiffres) fait partie du mot.
Global Const $TEACHER_SPEECH_SEPARATORS = " .,!?"
; Longueur a partir de laquelle un mot est remplace par un marmonnement long.
Global Const $TEACHER_SPEECH_LONG_MIN = 4

; Replique $sLine telle que James la prononce coiffe du chapeau $sHatKey ("" =
; tete nue) : deformee sous le casque du templier, intacte sinon.
Func TeacherSpeech_ForHat($sLine, $sHatKey, $sPickFunc)
    If $sHatKey <> $TEACHER_SPEECH_MUFFLED_HAT Then Return $sLine
    Return TeacherSpeech_Distort($sLine, $sPickFunc)
EndFunc

; Remplace chaque mot de $sText par un marmonnement, separateurs gardes.
Func TeacherSpeech_Distort($sText, $sPickFunc)
    Local $sOut = ""
    Local $sWord = ""
    Local $iLen = StringLen($sText)
    For $i = 1 To $iLen
        Local $sChar = StringMid($sText, $i, 1)
        If StringInStr($TEACHER_SPEECH_SEPARATORS, $sChar, 1) > 0 Then
            $sOut &= TeacherSpeech_ReplaceWord($sWord, $sPickFunc) & $sChar
            $sWord = ""
        Else
            $sWord &= $sChar
        EndIf
    Next
    ; Fin de replique : le mot en cours est remplace comme s'il etait suivi
    ; d'un separateur.
    Return $sOut & TeacherSpeech_ReplaceWord($sWord, $sPickFunc)
EndFunc

; Marmonnement qui remplace $sWord ; un mot d'une lettre (ou vide, entre deux
; separateurs) reste tel quel.
Func TeacherSpeech_ReplaceWord($sWord, $sPickFunc)
    Local $iLen = StringLen($sWord)
    If $iLen <= 1 Then Return $sWord
    Return Call($sPickFunc, ($iLen >= $TEACHER_SPEECH_LONG_MIN))
EndFunc

; Groupe de random.txt dans lequel tirer le marmonnement d'un mot long ou court
; (man.tg.m_mpfLong / m_mpfShort de l'original).
Func TeacherSpeech_MumbleGroup($bLong)
    If $bLong Then Return "m_mpfLong"
    Return "m_mpfShort"
EndFunc
