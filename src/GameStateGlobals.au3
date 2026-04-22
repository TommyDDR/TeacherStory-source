#include-once
#include "SceneTypes.au3"
#include "StateScene.au3"
#include "StateClassroom.au3"

Global $g_tScene[$SCENE_MAX]
Global $g_iSchoolTurnElapsedBeforeStaffRoom = -1
Global $g_iSchoolTurnMaxBeforeStaffRoom = -1
Global $g_sStaffRoomDeadline = ""

Global $g_aStudents[0][$STUDENT_MAX]
Global $g_aTables[0][$TABLE_MAX]

Global $g_aProfItemUsedThisTurn[3] = [0, 0, 0]
Global $g_aProfTurnSkills[5] = [0, 1, 2, -1, -1]
Global $g_iProfSkillHandTurnMarker = -1
Global $g_aProfCollectibles[8] = [0, 0, 0, 0, 0, 0, 0, 0]

#include "MissionModel.au3"
