#include-once
#include "SceneTypes.au3"
#include "StateScene.au3"
#include "StateClassroom.au3"

Global $g_tScene[$SCENE_MAX]
Global $g_iSchoolTurnElapsedBeforeStaffRoom = -1
Global $g_sStaffRoomDeadline = ""

Global $g_aStudents[0][$STUDENT_MAX]
Global $g_aTables[0][$TABLE_MAX]

; Skill de chouchou tire au sort pour chaque caractere sur le grade courant
; (US #822). Tableau creux indexe par id de caractere ; -1 = aucun tirage, donc
; caractere encore inconnu (icone "new" au choix de mission, action masquee dans
; toute l'UI). Alimente a la designation d'un chouchou (Skills_HandleSelectFavorite),
; persiste dans la table character_pet_draws, vide au passage de grade.
Global $g_aCharacterPetDrawnSkillIds[0]

; Bonus de note apporte par le skill qui declenche une defaite. Renseigne juste
; avant d'infliger les degats letaux pour etre compte dans le total affiche par le
; texte flottant "Note : +X" (consomme et remis a 0 dans Student_HandleDefeat).
Global $g_fPendingDefeatGradeBonus = 0

Global $g_aProfItemUsedThisTurn[3] = [0, 0, 0]
; 4 slots permanents max + 2 du passif extra_action_draw + 1 temporaire (more_choices).
Global $g_aProfTurnSkills[7] = [0, 1, 2, -1, -1, -1, -1]
Global $g_iProfSkillHandTurnMarker = -1
Global $g_aProfCollectibles[8] = [0, 0, 0, 0, 0, 0, 0, 0]

#include "MissionModel.au3"
