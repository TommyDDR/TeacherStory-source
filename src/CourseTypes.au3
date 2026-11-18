#include-once

; Matieres d'une mission. Module a part (issue #1199) : les regles pures qui en
; dependent (ArrivalRules.au3) s'incluent seules depuis tests\, sans tirer
; MissionModel.au3 et l'etat de jeu qu'il lit.
Global Enum _
        $COURSE_TYPE_HISTORY_GEO = 0, _
        $COURSE_TYPE_MATHS, _
        $COURSE_TYPE_SCIENCES
