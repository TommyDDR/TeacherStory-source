#include-once
#include <GDIPlus.au3>
#include "TextFitRules.au3"

Global Const $OUT_UI_CONTENT_Y = 14
Global Const $OUT_UI_PAPER_MARGIN_TOP = 50 + $OUT_UI_TOPBAR_RESERVED_H
Global Const $OUT_UI_PAPER_PAD_X = 15
; Largeur de la « region gauche » : de l'origine du contenu jusqu'au cadre de jeu.
; C'est l'unique levier pour agrandir la colonne de gauche (blocs XP/profil,
; objectifs/mission, bonus, liste des eleves) : $OUT_UI_LEFT_W, $OUT_UI_FRAME_X et
; $OUT_UI_CONTENT_W en derivent, et le fond « paper » s'etend donc automatiquement
; pour englober le contenu (issue #411). Valeur historique : 260.
Global Const $OUT_UI_LEFT_REGION_W = 280
; Largeur des blocs gauche : region moins la marge gauche ($OUT_UI_PAPER_PAD_X) et
; l'ecart de 15 px conserve avec le cadre de jeu.
Global Const $OUT_UI_LEFT_W = $OUT_UI_LEFT_REGION_W - $OUT_UI_PAPER_PAD_X - 15
Global Const $OUT_UI_MID_RIGHT_W = 250
Global Const $OUT_UI_FRAME_GAME_OFFSET_X = 17
Global Const $OUT_UI_FRAME_GAME_OFFSET_Y = 17
Global Const $OUT_UI_FRAME_W = $GAME_VIEW_WIDTH + ($OUT_UI_FRAME_GAME_OFFSET_X * 2)
Global Const $OUT_UI_FRAME_H = $GAME_VIEW_HEIGHT + ($OUT_UI_FRAME_GAME_OFFSET_Y * 2)
Global Const $OUT_UI_PAPER_BOTTOM_PAD = 15
Global Const $OUT_UI_CONTENT_W = $OUT_UI_LEFT_REGION_W + $OUT_UI_FRAME_W + $OUT_UI_PAPER_PAD_X
Global Const $OUT_UI_PAPER_Y = $OUT_UI_PAPER_MARGIN_TOP
Global Const $OUT_UI_TIMELINE_Y = $OUT_UI_PAPER_MARGIN_TOP + $OUT_UI_CONTENT_Y
Global Const $OUT_UI_TIMELINE_NAV_W = 32
Global Const $OUT_UI_TIMELINE_H = 60
; Ecart du haut de la timeline au haut du cadre, en x1.
Global Const $OUT_UI_TIMELINE_FRAME_GAP = 68
; Zone de jeu agrandie par le zoom (issue #1338) : timeline et cadre, depuis le
; haut de la timeline. Taille en x1.
Global Const $OUT_UI_ZOOM_ZONE_W = $OUT_UI_FRAME_W
Global Const $OUT_UI_ZOOM_ZONE_H = $OUT_UI_TIMELINE_FRAME_GAP + $OUT_UI_FRAME_H
; Ecrans plein ecran (issue #1340) : la zone agrandie la plus grande est toute la
; largeur interieure de la feuille (choix de skill, grandes vacances), sur la
; hauteur de la feuille hors marge du haut. Taille en x1.
Global Const $OUT_UI_PAGE_ZOOM_ZONE_W = $OUT_UI_CONTENT_W - (2 * $OUT_UI_PAPER_PAD_X)
Global Const $OUT_UI_PAGE_ZOOM_ZONE_H = $OUT_UI_ZOOM_ZONE_H + $OUT_UI_PAPER_BOTTOM_PAD
; Bas de la feuille d'un ecran plein ecran, en coordonnees de base.
Global Const $OUT_UI_PAGE_SHEET_BOTTOM = $OUT_UI_TIMELINE_Y + $OUT_UI_PAGE_ZOOM_ZONE_H
; Colonne de contenu d'un ecran SIDE ou HOME : son ecart au bord de la zone agrandie.
Global Const $OUT_UI_SIDE_MAIN_OFFSET = 3
; Planchers (x1) des zones resserrees a la largeur de la fenetre (issue #1452) :
; feuille entiere et colonne de contenu tiennent en x2 dans la fenetre minimale
; (1428 px) ; Chez soi garde l'image de l'appartement entiere.
Global Const $OUT_UI_PAGE_WIDE_MIN_W = 699
Global Const $OUT_UI_PAGE_SIDE_MIN_W = 566
Global Const $OUT_UI_PAGE_HOME_MIN_W = $OUT_UI_SIDE_MAIN_OFFSET + $GAME_VIEW_WIDTH
; Ecart entre les colonnes du bilan.
Global Const $MISSION_END_COL_GAP = 16
; Largeur de la colonne de gauche du bilan (bilan du cours + personnage). La
; colonne de droite reprend $OUT_UI_MID_RIGHT_W ; celle du milieu s'adapte pour
; garder $MISSION_END_COL_GAP de marge de chaque cote (issue #589).
Global Const $MISSION_END_LEFT_COL_W = 400
; Son plancher quand la page se resserre (issue #1452) : l'image du personnage.
Global Const $MISSION_END_LEFT_COL_MIN_W = 340
; Mise en page de l'ecran affiche : le hub (zone de jeu agrandie), ou un ecran
; plein ecran dont une partie de la feuille est agrandie (issue #1340) :
;   - SIDE : tout sauf la colonne de gauche (classement, forums) ;
;   - HOME : comme SIDE, avec l'image de l'appartement (Chez soi) ;
;   - WIDE : toute la largeur interieure de la feuille (choix de skill, grandes
;     vacances, recapitulatif de fin de mission) ;
;   - BILAN : les deux colonnes de droite du bilan de cours ;
;   - MISSION : toute la largeur interieure d'une feuille plus etroite, a la
;     mesure des cartes du choix de mission (issue #1454).
Global Enum $OUT_UI_PAGE_HUB = 0, $OUT_UI_PAGE_SIDE, $OUT_UI_PAGE_WIDE, $OUT_UI_PAGE_BILAN, $OUT_UI_PAGE_MISSION, $OUT_UI_PAGE_HOME
; Geometrie dependant de la largeur de la fenetre et du zoom de la zone de jeu :
; variables, recalculees par RenderOutGameUi_ApplyLayout (issue #1338). Le zoom
; grossit la timeline et le cadre depuis le coin haut-gauche de la timeline ; la
; feuille s'etend pour les loger, le tout reste centre. Valeurs initiales = x1
; a la largeur de base.
Global $g_iOutUiZoom = 1
Global $g_iOutUiLayoutWidth = $GAME_BASE_WIDTH
; Zoom demande et mise en page ($OUT_UI_PAGE_*) de la derniere ApplyLayout.
Global $g_iOutUiLayoutZoom = 1
Global $g_iOutUiPageKind = $OUT_UI_PAGE_HUB
Global $OUT_UI_PAPER_W = $OUT_UI_CONTENT_W
; Feuille dessinee, a sa taille finale (issue #1340). Sur le hub, c'est la
; feuille de la mise en page ; sur un ecran plein ecran agrandi, le contenu est
; mis en page en x1 ($OUT_UI_PAPER_* = largeur de base) et seule la feuille
; tuilee s'etend pour loger la partie agrandie.
Global $g_iOutUiSheetX = Int(($GAME_BASE_WIDTH - $OUT_UI_CONTENT_W) / 2)
Global $g_iOutUiSheetW = $OUT_UI_CONTENT_W
; Largeur de la colonne de gauche du bilan (x1), resserree avec la fenetre.
Global $g_iOutUiBilanLeftW = 0
; Grands carreaux des fonds tuiles (RenderOutGameUi_GetBigTile), par asset.
Global Const $OUT_UI_BIG_TILE_MIN = 512
Global $g_mOutUiBigTiles[]
Global $OUT_UI_ORIGIN_X = Int(($GAME_BASE_WIDTH - $OUT_UI_CONTENT_W) / 2)
Global $OUT_UI_LEFT_X = $OUT_UI_ORIGIN_X + $OUT_UI_PAPER_PAD_X
Global $OUT_UI_FRAME_X = $OUT_UI_ORIGIN_X + $OUT_UI_LEFT_REGION_W
Global $OUT_UI_FRAME_Y = $OUT_UI_TIMELINE_Y + $OUT_UI_TIMELINE_FRAME_GAP
Global $OUT_UI_PAPER_X = $OUT_UI_ORIGIN_X
Global $OUT_UI_PAPER_H = ($OUT_UI_FRAME_Y + $OUT_UI_FRAME_H + $OUT_UI_PAPER_BOTTOM_PAD) - $OUT_UI_PAPER_Y
Global $OUT_UI_GAME_X = $OUT_UI_FRAME_X + $OUT_UI_FRAME_GAME_OFFSET_X
Global $OUT_UI_GAME_Y = $OUT_UI_FRAME_Y + $OUT_UI_FRAME_GAME_OFFSET_Y
Global $OUT_UI_TIMELINE_X = $OUT_UI_FRAME_X
; Decalage vertical applique a la zone de jeu (cadre + game view) quand aucune
; mission n'est active (HOME post-mission) : la timeline etant cachee, on remonte
; le cadre la ou elle se trouvait pour combler le trou laisse en haut de la feuille.
Global $OUT_UI_GAME_ZONE_NO_TIMELINE_OFFSET = $OUT_UI_TIMELINE_FRAME_GAP
; Bitmap et DC de passage du grossissement de la vue de jeu (issue #1338).
Global $g_hOutUiZoomDC = 0
Global $g_hOutUiZoomBitmap = 0
Global $g_hOutUiZoomOldBitmap = 0
Global Const $OUT_UI_LEFT_SECTION_RIGHT_PAD = 14
; Place de l'icone de difficulte, depuis le bord gauche du nom de la classe.
Global Const $OUT_UI_CLASS_DIFFICULTY_X = 105
Global Const $OUT_UI_BONUS_ICON_W = 20
Global Const $OUT_UI_BONUS_BOX_H = 28
Global Const $OUT_UI_BONUS_RIGHT_PAD = $OUT_UI_LEFT_SECTION_RIGHT_PAD
; Style GDI+ italique pour RenderOutGameUi_DrawText (le $bBold accepte aussi un style).
Global Const $OUT_UI_FONT_ITALIC = 2
; Largeurs deja mesurees, par police, style et texte : la mesure GDI+ coute autant
; que le dessin. Le texte est dans la cle, une entree reste donc juste apres un
; changement de langue ; elle n'est videe que pour rendre la memoire.
Global $g_mOutUiTextWidths[]
Global Const $OUT_UI_TEXT_WIDTHS_MAX = 512
; Marge de la zone d'un texte mesure : GDI+ coupe une zone trop juste.
Global Const $OUT_UI_TEXT_LAYOUT_SLACK = 8
; Descente du haut du texte par point de police retire (ascendante d'Arial, 96 dpi).
Global Const $OUT_UI_TEXT_FIT_DROP = 1.2

; Couleurs partagees par les ecrans hors-jeu (bilan, recapitulatif, ...).
Global Const $OUT_UI_TEXT_BLUE_COLOR = $COLOR_BRAND_TEAL
Global Const $OUT_UI_RESULTS_BG_COLOR = 0xFFFFFBB7
; Blocs d'informations « carte » (RenderOutGameUi_DrawInfoBlockBg, issue #597) :
; le contenu se place a MARGIN px des quatre bords du bloc ; l'ombre portee est
; un halo de SHADOW_SIZE px autour du bloc, en couches noires translucides
; superposees (LAYER_ALPHA chacune : opaque pres du bord, fondu vers l'exterieur).
Global Const $OUT_UI_INFO_BLOCK_MARGIN = 20
; Ombre tres estompee : couches quasi transparentes (~2% chacune), cumul ~11%
; de noir au ras du bloc, fondu progressif sur SHADOW_SIZE px.
Global Const $OUT_UI_INFO_BLOCK_SHADOW_SIZE = 6
Global Const $OUT_UI_INFO_BLOCK_SHADOW_LAYER_ALPHA = 0x05
; Cadre « objectif de mission » (RenderOutGameUi_DrawMissionBox et le cadre
; equivalent de l'ecran de choix de mission) : coins legerement arrondis,
; sur tous les ecrans qui l'affichent (issue #597).
Global Const $OUT_UI_MISSION_BOX_RADIUS = 3
; Contenu de ce cadre (RenderOutGameUi_DrawObjectiveBox, issue #1083) : MARGIN px
; vides entre la bordure et l'encre, sur les quatre cotes. Ecarts cellule/encre
; mesures sur Arial (10 pt pour l'objectif et l'XP, 9 pt pour les cours restants) :
; l'encre commence INK_TOP px sous le haut de la cellule de texte et INK_LEFT px a
; sa droite ; celle de la ligne XP (icone et parentheses comprises) finit
; REWARD_INK_BOTTOM px sous le haut de sa cellule.
Global Const $OUT_UI_MISSION_BOX_MARGIN = 15
Global Const $OUT_UI_MISSION_BOX_INK_TOP = 3
Global Const $OUT_UI_MISSION_BOX_INK_LEFT = 2
Global Const $OUT_UI_MISSION_BOX_REWARD_INK_BOTTOM = 13
; Ecart entre les cellules de la ligne objectif et de la ligne XP.
Global Const $OUT_UI_MISSION_BOX_LINE_GAP = 20
; Hauteur du cadre : bordure + marge, encre des deux lignes, marge + bordure.
Global Const $OUT_UI_MISSION_BOX_H = (2 * (1 + $OUT_UI_MISSION_BOX_MARGIN)) + $OUT_UI_MISSION_BOX_LINE_GAP + _
        $OUT_UI_MISSION_BOX_REWARD_INK_BOTTOM - $OUT_UI_MISSION_BOX_INK_TOP + 1
; Espace sous le cadre avant le bloc suivant (bonus du hub, notes du bilan).
Global Const $OUT_UI_MISSION_BOX_BOTTOM_GAP = 8
; Boutons plats (issue #599) : coins arrondis, fond $COLOR_BRAND_BUTTON
; ($COLOR_BRAND_BUTTON_HOVER au survol), libelle blanc. Deux declinaisons :
; « fin » (marge interieure 5px, texte normal) et « gras » (marge interieure
; 10px, texte en gras — boutons de fin de cours / de mission).
Global Const $OUT_UI_BUTTON_RADIUS = 6
Global Const $OUT_UI_BUTTON_THIN_PAD = 5
Global Const $OUT_UI_BUTTON_BOLD_PAD = 10
; Barre d'XP du bloc de statut (issue #613) : hauteur et coins arrondis.
Global Const $OUT_UI_XP_BAR_H = 19
Global Const $OUT_UI_XP_BAR_RADIUS = 3
; Couleurs de la jauge : bord, piste et remplissage.
Global Const $COLOR_XP_BAR_BORDER = 0xFF9D7F65
Global Const $COLOR_XP_BAR_TRACK = 0xFFE2BF8B
Global Const $COLOR_XP_BAR_FILL = 0xFFFFC400
; Jauge pleine (issue #1365) : remplissage et bord passent en fondu d'un etat
; jaune a un etat vert et retour (XpBarFxRules.au3). Couleurs relevees sur les
; captures de l'original.
Global Const $COLOR_XP_BAR_FULL_BORDER = 0xFFD2A825
Global Const $COLOR_XP_BAR_FULL_ALT_FILL = 0xFFACE400
Global Const $COLOR_XP_BAR_FULL_ALT_BORDER = 0xFF6F9600
; Position de la jauge dans le bloc de statut : decalage depuis le bord gauche
; du bloc, et largeur retiree a celle du bloc.
Global Const $OUT_UI_XP_BAR_OFFSET_X = 120
Global Const $OUT_UI_XP_BAR_WIDTH_TRIM = 130
; Calque de la jauge pleine animee (RenderOutGameUi_DrawXpBarFx).
Global $g_hOutUiXpBarFxBmp = 0
Global $g_hOutUiXpBarFxGfx = 0
Global $g_iOutUiXpBarFxW = 0
; Boutons de volume Musique / Sons (issue #323) : metriques partagees entre leur
; dessin (RenderOutGameUi_DrawVolumeButtons) et la feuille qui doit les englober
; pour poser le bouton « Aide » en dessous (RenderOutGameUi_GetPaperHeight, #611).
Global Const $OUT_UI_VOLUME_BTN_H = 24
; Ecart entre le cadre de la zone de jeu et la rangee des boutons.
Global Const $OUT_UI_VOLUME_BTN_FRAME_GAP = 13
; Marge sous les boutons de volume pour que la feuille les contienne (serree :
; l'espace vertical restant sous la zone de jeu doit aussi loger le bouton Aide).
Global Const $OUT_UI_PAPER_VOLUME_PAD = 4
; Notes : rouge si < 10, verte si >= 10 (affichage generique « XX /20 »).
Global Const $OUT_UI_GRADE_PASS_COLOR = 0xFF2E9E3F
Global Const $OUT_UI_GRADE_FAIL_COLOR = 0xFFC0392B

Global Enum _
        $OUT_UI_MISSION_OFFER_HIT_X = 0, _
        $OUT_UI_MISSION_OFFER_HIT_Y, _
        $OUT_UI_MISSION_OFFER_HIT_W, _
        $OUT_UI_MISSION_OFFER_HIT_H
Global Enum _
        $OUT_UI_MISSION_PSY_HIT_X = 0, _
        $OUT_UI_MISSION_PSY_HIT_Y, _
        $OUT_UI_MISSION_PSY_HIT_W, _
        $OUT_UI_MISSION_PSY_HIT_H, _
        $OUT_UI_MISSION_PSY_HIT_COST, _
        $OUT_UI_MISSION_PSY_HIT_ENABLED, _
        $OUT_UI_MISSION_PSY_HIT_FIELDS
; Hover-rect d'une ligne du bloc objectif (ligne de recompense XP + nombre de
; cours, issue #1079 ; texte de l'objectif, issue #1081), colonnes
; partagees par les cartes du choix de mission et l'encadre de mission : rect
; survole + ancre de la popup de la ligne.
Global Enum _
        $OUT_UI_MISSION_LINE_HOVER_X = 0, _
        $OUT_UI_MISSION_LINE_HOVER_Y, _
        $OUT_UI_MISSION_LINE_HOVER_W, _
        $OUT_UI_MISSION_LINE_HOVER_H, _
        $OUT_UI_MISSION_LINE_HOVER_ANCHOR_X, _
        $OUT_UI_MISSION_LINE_HOVER_ANCHOR_Y, _
        $OUT_UI_MISSION_LINE_HOVER_FIELDS
; Emplacements des rects de survol de l'encadre de mission : un par ecran qui
; l'affiche, pour qu'un ecran n'ecrase pas le rect d'un autre dont le calque reste
; en cache (le hub ne redessine ses objectifs que si leur cle change).
Global Enum _
        $OUT_UI_MISSION_BOX_SLOT_HUB = 0, _
        $OUT_UI_MISSION_BOX_SLOT_MISSION_END, _
        $OUT_UI_MISSION_BOX_SLOT_COUNT
Global Const $OUT_UI_MISSION_OFFER_BASE_H = 54
Global Const $OUT_UI_MISSION_OFFER_ROW_H = 20
Global Const $OUT_UI_MISSION_OFFER_HEADER_TEXT_H = 13
Global Const $OUT_UI_MISSION_OFFER_STUDENT_TEXT_H = 13
Global Const $OUT_UI_MISSION_OFFER_COUNT_BAR_H = 25
Global Const $OUT_UI_MISSION_OFFER_COUNT_BAR_GAP = 8
Global Const $OUT_UI_MISSION_OFFER_PAD = 12
Global Const $OUT_UI_MISSION_OFFER_COLUMN_GAP = 24
Global Const $OUT_UI_MISSION_OFFER_STUDENTS_W = 320
Global Const $OUT_UI_MISSION_OFFER_OBJECTIVES_W = 205
; Colonne « Caractere » du tableau des eleves : son ecart au bord du tableau.
Global Const $OUT_UI_MISSION_OFFER_CHARACTER_X = 128
; Colonne du caractere : titre, puis valeur.
Global Const $OUT_UI_MISSION_OFFER_CHARACTER_HEADER_W = 104
Global Const $OUT_UI_MISSION_OFFER_CHARACTER_W = 110
; Colonne de la difficulte et du bouton « Choisir cette mission », et largeur
; d'une carte : en x2, la feuille tient dans un ecran de 1680 px (issue #1454).
Global Const $OUT_UI_MISSION_OFFER_ACTION_W = 200
Global Const $OUT_UI_MISSION_OFFER_W = (2 * $OUT_UI_MISSION_OFFER_PAD) + $OUT_UI_MISSION_OFFER_STUDENTS_W + _
        $OUT_UI_MISSION_OFFER_OBJECTIVES_W + $OUT_UI_MISSION_OFFER_ACTION_W + (2 * $OUT_UI_MISSION_OFFER_COLUMN_GAP)
; Les memes au plancher d'une carte resserree (issue #1452).
Global Const $OUT_UI_MISSION_OFFER_COLUMN_GAP_MIN = 12
Global Const $OUT_UI_MISSION_OFFER_STUDENTS_MIN_W = 296
Global Const $OUT_UI_MISSION_OFFER_CHARACTER_MIN_X = 116
Global Const $OUT_UI_MISSION_OFFER_ACTION_MIN_W = 150
Global Const $OUT_UI_MISSION_OFFER_MIN_W = (2 * $OUT_UI_MISSION_OFFER_PAD) + $OUT_UI_MISSION_OFFER_STUDENTS_MIN_W + _
        $OUT_UI_MISSION_OFFER_OBJECTIVES_W + $OUT_UI_MISSION_OFFER_ACTION_MIN_W + (2 * $OUT_UI_MISSION_OFFER_COLUMN_GAP_MIN)
Global Const $OUT_UI_MISSION_CHOICE_TOP_PAD = 20
Global Const $OUT_UI_MISSION_CHOICE_TITLE_H = 24
Global Const $OUT_UI_MISSION_CHOICE_SUBTITLE_H = 20
Global Const $OUT_UI_MISSION_CHOICE_INTRO_H = 30
Global Const $OUT_UI_MISSION_CHOICE_CARD_GAP = 10
Global Const $OUT_UI_MISSION_CHOICE_SCROLL_STEP = 24
Global Const $OUT_UI_MISSION_CHOICE_EXTRA_BOTTOM_SCROLL = 50
; Bandeau de menu superieur (issue #247) : logo + 4 icones rondes + budget,
; rendu sur tous les ecrans en overlay transparent. Tous les elements sont
; dessines a leur taille native, espaces de $OUT_UI_TOPBAR_GAP et le groupe
; entier est centre horizontalement par rapport a l'ecran.
Global Const $OUT_UI_TOPBAR_GAP = 20
Global Const $OUT_UI_TOPBAR_LABEL_H = 14
Global Const $OUT_UI_TOPBAR_ICON_COUNT = 4
; Index d'affichage gauche->droite : 0=Jouer, 1=Chez soi, 2=Classement, 3=Forums
Global Enum _
    $OUT_UI_TOPBAR_JOUER = 0, _
    $OUT_UI_TOPBAR_CHEZ_SOI, _
    $OUT_UI_TOPBAR_CLASSEMENT, _
    $OUT_UI_TOPBAR_FORUMS
Global Enum _
    $OUT_UI_CACHE_FIXED = 0, _
    $OUT_UI_CACHE_TOP_STATUS, _
    $OUT_UI_CACHE_TIMELINE, _
    $OUT_UI_CACHE_OBJECTIVES, _
    $OUT_UI_CACHE_CLASS_LIST, _
    $OUT_UI_CACHE_SEND_STUDENT, _
    $OUT_UI_CACHE_MISSION_CHOICE, _
    $OUT_UI_CACHE_MISSION_END, _
    $OUT_UI_CACHE_SKILL_CHOICE, _
    $OUT_UI_CACHE_MAX

Global Enum _
    $OUT_UI_CACHE_BITMAP = 0, _
    $OUT_UI_CACHE_GRAPHICS, _
    $OUT_UI_CACHE_KEY, _
    $OUT_UI_CACHE_WIDTH, _
    $OUT_UI_CACHE_HEIGHT, _
    $OUT_UI_CACHE_FIELD_MAX

Global Const $OUT_UI_SEND_STUDENT_H = 22
Global $g_iOutUiSendStudentX = 0
Global $g_iOutUiSendStudentY = 0
Global $g_iOutUiSendStudentW = 0
Global $g_iOutUiSendStudentH = 0
; Bouton « Envoyer un eleve » survole : le bouton vit dans sa couche en cache,
; l'etat entre donc dans sa cle (et dans la cle scalaire) pour etre redessine.
Global $g_iOutUiHoveredSendStudent = 0
Global $g_iOutUiHoveredStudent = -1
Global $g_iOutUiHoveredXp = 0
Global $g_iOutUiXpRectX = 0
Global $g_iOutUiXpRectY = 0
Global $g_iOutUiXpRectW = 0
Global $g_iOutUiXpRectH = 0
; Zone survolable de l'icone de grade dans le bloc de statut (issue #419).
Global $g_iOutUiHoveredGrade = 0
Global $g_iOutUiGradeRectX = 0
Global $g_iOutUiGradeRectY = 0
Global $g_iOutUiGradeRectW = 0
Global $g_iOutUiGradeRectH = 0
; Bouton « Grandes vacances » affiche sous le bloc XP quand le prof a atteint le
; niveau max de son grade (issue #389). Meme style que « Envoyer un eleve » ;
; largeur ajustee au libelle au dessin (issue #599). Taille de l'original (issue
; #1365) : environ 1,75 fois la hauteur de la jauge d'XP, police plus grande.
Global Const $OUT_UI_SEASON_BREAK_H = 33
Global Const $OUT_UI_SEASON_BREAK_TEXT_SIZE = 11
; Bouton plat desactive (grise) : fond et texte, partages avec les grandes
; vacances.
Global Const $COLOR_BTN_DISABLED_BG = 0xFFB9C7C9
Global Const $COLOR_BTN_DISABLED_TEXT = 0xFF7E9395
Global Const $OUT_UI_SEASON_BREAK_MARGIN_TOP = 6
Global Const $OUT_UI_SEASON_BREAK_MARGIN_BOTTOM = 8
Global $g_iOutUiSeasonBreakX = 0
Global $g_iOutUiSeasonBreakY = 0
Global $g_iOutUiSeasonBreakW = 0
Global $g_iOutUiSeasonBreakH = 0
Global $g_iOutUiHoveredSeasonBreak = 0
; Zones survolables des deux blocs « Objectif bonus » du panneau Objectifs (issue #433).
; [index][x, y, w, h] ; $g_iOutUiHoveredBonus = index du bloc survole (-1 = aucun).
Global $g_aOutUiBonusHitRects[2][4]
Global $g_iOutUiHoveredBonus = -1
; Caches bitmap plein ecran des popups ancrees « Objectif bonus » et « pause de
; saison » : rejouer le rendu texte+outline chaque frame au survol faisait chuter
; les FPS (issue #698). On rejoue le rendu seulement quand la cle (ancrage) change,
; sinon on re-blitte le bitmap via PopupAnim (pattern de ChezSoi_DrawSkillPopup).
Global $g_hOutUiBonusPopupBmp = 0
Global $g_hOutUiBonusPopupGfx = 0
Global $g_sOutUiBonusPopupKey = ""
Global $g_hOutUiSeasonBreakPopupBmp = 0
Global $g_hOutUiSeasonBreakPopupGfx = 0
Global $g_sOutUiSeasonBreakPopupKey = ""
; Dimensions communes aux deux caches (plein ecran logique) : un changement de
; resolution force la recreation des deux bitmaps.
Global $g_iOutUiPopupCacheW = 0
Global $g_iOutUiPopupCacheH = 0
Global $g_aOutUiCaches[$OUT_UI_CACHE_MAX][$OUT_UI_CACHE_FIELD_MAX]
Global $g_aOutUiMissionOfferHitRects[0][4]
Global $g_aOutUiMissionPsyHitRects[0][$OUT_UI_MISSION_PSY_HIT_FIELDS]
Global $g_aOutUiMissionCharacterHoverRects[0][9]
Global $g_iOutUiHoveredMissionCharacter = -1
; Hover-rects de l'icone de difficulte (une par offre) : x, y, w, h, centerX, anchorY.
Global $g_aOutUiMissionDifficultyHoverRects[0][6]
Global $g_iOutUiHoveredMissionDifficulty = -1
; Hover-rects de la ligne de recompense, un par offre (issue #1079).
Global $g_aOutUiMissionRewardHoverRects[0][$OUT_UI_MISSION_LINE_HOVER_FIELDS]
Global $g_iOutUiHoveredMissionReward = -1
; Hover-rects de la ligne de recompense de l'encadre de mission, un par ecran
; ($OUT_UI_MISSION_BOX_SLOT_*), et survol de celui du hub (issue #1079).
Global $g_aOutUiMissionBoxRewardRects[$OUT_UI_MISSION_BOX_SLOT_COUNT][$OUT_UI_MISSION_LINE_HOVER_FIELDS]
Global $g_iOutUiHoveredMissionBoxReward = 0
; Hover-rects du texte de l'objectif quand il a une popup d'explication (mention
; ou aucun redoublant, issue #1081) : un par offre du choix de mission, un par
; ecran pour l'encadre de mission (largeur nulle sinon), et survols correspondants.
Global $g_aOutUiMissionObjectiveHoverRects[0][$OUT_UI_MISSION_LINE_HOVER_FIELDS]
Global $g_iOutUiHoveredMissionObjective = -1
Global $g_aOutUiMissionBoxObjectiveRects[$OUT_UI_MISSION_BOX_SLOT_COUNT][$OUT_UI_MISSION_LINE_HOVER_FIELDS]
Global $g_iOutUiHoveredMissionBoxObjective = 0
; Offre dont la barre « Dossiers du psy » est survolee (les hit-rects sont
; reutilises depuis $g_aOutUiMissionPsyHitRects, deja en coordonnees ecran).
Global $g_iOutUiHoveredMissionPsy = -1
; Offre de mission survolee (carte entiere) : allume le bouton « Choisir cette
; mission » de la carte, dessine dans le calque en cache (issue #599).
Global $g_iOutUiHoveredMissionOffer = -1
Global $g_iOutUiMissionChoiceScrollY = 0
Global $g_iOutUiMissionChoiceMaxScrollY = 0
Global $g_iOutUiTimelineScrollPx = 0
Global $g_iOutUiTimelineLastCenteredCell = -1
; Case de la timeline survolee, -1 si aucune ou si c'est la case active (issue
; #1431) : sa popup est dessinee hors du calque de la timeline.
Global $g_iOutUiHoveredTimelineCell = -1
; Marqueur « limite d'objectif » de la timeline survole (issue #1431).
Global $g_iOutUiHoveredTimelineLimit = 0
Global $g_iOutUiTopBarHoverIcon = -1
; Cochon du budget du bandeau survole (issue #1431) et son hit-rect (x, y, w, h)
; en coordonnees ecran, pose a chaque dessin du bandeau comme ceux des icones.
Global $g_iOutUiTopBarHoverBudget = 0
Global $g_aOutUiTopBarBudgetRect[4] = [0, 0, 0, 0]
; Cochon desature affiche au survol (issue #1447), cache paresseux.
Global $g_hOutUiTopBarPigGray = 0
; Hit-rects des 4 icones du bandeau (x, y, w, h), recalcules a chaque dessin
; car la position du groupe centre depend de la largeur du montant de budget.
Global $g_aOutUiTopBarIconRects[$OUT_UI_TOPBAR_ICON_COUNT][4]
Global $g_sOutUiDrawKey = ""
; Optimisation FPS : construire la cle de cache complete (BuildCacheKey) coute
; ~1 ms/frame (boucle eleves + nombreux Mission_Get* + grosse concatenation) et
; etait fait CHAQUE frame juste pour detecter un changement qui, au repos,
; n'arrive jamais. On garde donc une signature scalaire "bon marche" : tant
; qu'elle est stable, qu'aucun flash de note n'anime la liste de classe et que
; le rebuild periodique de securite n'est pas du, on saute la cle complete.
Global $g_sOutUiCheapKey = ""
; Vrai tant qu'au moins un flash de note (surbrillance de ligne) s'estompe :
; maintenu par Student_UpdateGradeFlashes. Seule entree ANIMEE par frame de la
; cle ; quand actif on reconstruit la cle complete chaque frame (anim fluide).
Global $g_bOutUiAnyGradeFlashActive = False
; Rebuild complet force toutes les N frames meme si la signature parait stable :
; filet de securite qui rattrape tout etat non capture par la signature, avec au
; plus N frames de retard (imperceptible). Cout amorti : ~1 ms / N par frame.
Global Const $OUT_UI_KEY_FULL_INTERVAL = 12
; Hit-rects (x, y, w, h) des boutons de volume Musique / Sons (issue #323),
; recalcules a chaque dessin de l'overlay (coordonnees logiques = celles du clic).
Global $g_aOutUiVolumeMusicHit[4] = [0, 0, 0, 0]
Global $g_aOutUiVolumeSfxHit[4] = [0, 0, 0, 0]
; Dernier etat dessine des boutons du bas (RenderOutGameUi_BuildVolumeButtonsKey).
Global $g_sOutUiVolumeButtonsKey = ""
; Bouton « Signaler un bug » (issue #1096), meme rangee, meme principe.
Global $g_aOutUiReportBugHit[4] = [0, 0, 0, 0]
; Bouton « Aide » sous la feuille (issue #1435) : ouvre ControlsHelp (#1439).
Global $g_aOutUiHelpHit[4] = [0, 0, 0, 0]

; Geometrie de l'UI hors-jeu pour la largeur logique $iLogicalW et le zoom
; $iZoom de la zone de jeu (issue #1338). La timeline et le cadre grossissent
; depuis le haut-gauche de la timeline ; la feuille s'etend d'autant et le tout
; reste centre.
;
; Ecrans plein ecran ($iPageKind <> $OUT_UI_PAGE_HUB, issue #1340) : la zone de
; jeu reste en x1 ; le contenu est mis en page en x1, origine comprise, et une
; partie de la feuille (ZoomedPage) est agrandie depuis son coin haut-gauche.
; Seule la feuille tuilee ($g_iOutUiSheet*) s'etend pour la loger. Si elle ne tient
; pas dans $iLogicalW, la zone et la feuille de la mise en page se resserrent
; jusqu'a leur plancher (issue #1452).
Func RenderOutGameUi_ApplyLayout($iLogicalW, $iZoom, $iPageKind = $OUT_UI_PAGE_HUB)
    If $iZoom < 1 Then $iZoom = 1
    $g_iOutUiLayoutZoom = $iZoom
    $g_iOutUiPageKind = $iPageKind
    $g_iOutUiLayoutWidth = $iLogicalW

    Local $iZoneOffset = 0, $iZoneW = 0, $iZoneRightPad = 0
    Local $iHubZoom = $iZoom
    If $iPageKind <> $OUT_UI_PAGE_HUB Then
        $iHubZoom = 1
        RenderOutGameUi_GetPageZone($iPageKind, $iZoom, $iLogicalW, $iZoneOffset, $iZoneW, $iZoneRightPad)
    EndIf

    $g_iOutUiZoom = $iHubZoom
    $g_iOutUiSheetW = RenderOutGameUi_GetSheetWidth($iPageKind, $iZoom, $iLogicalW)
    $OUT_UI_PAPER_W = ($iPageKind = $OUT_UI_PAGE_HUB ? $g_iOutUiSheetW : $iZoneOffset + $iZoneW + $iZoneRightPad)
    $g_iOutUiBilanLeftW = $iZoneOffset - $OUT_UI_PAPER_PAD_X - $MISSION_END_COL_GAP
    $OUT_UI_ORIGIN_X = WindowLayoutRules_OriginX($iLogicalW, $g_iOutUiSheetW)
    $g_iOutUiSheetX = $OUT_UI_ORIGIN_X
    $OUT_UI_LEFT_X = $OUT_UI_ORIGIN_X + $OUT_UI_PAPER_PAD_X
    $OUT_UI_FRAME_X = $OUT_UI_ORIGIN_X + $OUT_UI_LEFT_REGION_W
    $OUT_UI_PAPER_X = $OUT_UI_ORIGIN_X
    $OUT_UI_TIMELINE_X = $OUT_UI_FRAME_X
    $OUT_UI_FRAME_Y = $OUT_UI_TIMELINE_Y + $OUT_UI_TIMELINE_FRAME_GAP * $iHubZoom
    $OUT_UI_GAME_X = $OUT_UI_FRAME_X + $OUT_UI_FRAME_GAME_OFFSET_X * $iHubZoom
    $OUT_UI_GAME_Y = $OUT_UI_FRAME_Y + $OUT_UI_FRAME_GAME_OFFSET_Y * $iHubZoom
    $OUT_UI_PAPER_H = ($OUT_UI_FRAME_Y + $OUT_UI_FRAME_H * $iHubZoom + $OUT_UI_PAPER_BOTTOM_PAD) - $OUT_UI_PAPER_Y
    $OUT_UI_GAME_ZONE_NO_TIMELINE_OFFSET = $OUT_UI_TIMELINE_FRAME_GAP * $iHubZoom

    If $iPageKind = $OUT_UI_PAGE_HUB Then
        ZoomedPage_SetZone(1, 0, 0, 0)
    Else
        ZoomedPage_SetZone($iZoom, $OUT_UI_ORIGIN_X + $iZoneOffset, $OUT_UI_TIMELINE_Y, $iZoneW)
    EndIf
EndFunc

; Partie agrandie d'un ecran plein ecran (issue #1340) : decalage depuis le bord
; gauche de la feuille, largeur, et marge entre elle et le bord droit, en x1. La
; largeur est resserree pour tenir au zoom $iZoom dans $iAvailW pixels, jusqu'a son
; plancher (issue #1452 ; $iAvailW = 0 : largeur normale).
Func RenderOutGameUi_GetPageZone($iPageKind, $iZoom, $iAvailW, ByRef $iOffset, ByRef $iWidth, ByRef $iRightPad)
    $iRightPad = $OUT_UI_PAPER_PAD_X
    Local $iMinW = $OUT_UI_PAGE_WIDE_MIN_W
    Switch $iPageKind
        Case $OUT_UI_PAGE_SIDE, $OUT_UI_PAGE_HOME
            ; Contenu a droite de la colonne de gauche : la place du cadre du hub.
            $iOffset = $OUT_UI_LEFT_REGION_W
            $iWidth = $OUT_UI_FRAME_W
            $iMinW = ($iPageKind = $OUT_UI_PAGE_HOME ? $OUT_UI_PAGE_HOME_MIN_W : $OUT_UI_PAGE_SIDE_MIN_W)
        Case $OUT_UI_PAGE_BILAN
            ; Colonnes du milieu et de droite du bilan, apres la colonne de gauche
            ; (titre du cours, personnage) et son ecart. La colonne de gauche, en
            ; x1, se resserre la premiere.
            Local $iMargins = (2 * $OUT_UI_PAPER_PAD_X) + $MISSION_END_COL_GAP
            $iWidth = $OUT_UI_CONTENT_W - $iMargins - $MISSION_END_LEFT_COL_W
            $iMinW = $OUT_UI_LEFT_W + $MISSION_END_COL_GAP + $OUT_UI_MID_RIGHT_W
            Local $iLeftW = $MISSION_END_LEFT_COL_W
            If $iAvailW > 0 Then $iLeftW = WindowLayoutRules_TightSize($MISSION_END_LEFT_COL_W, $MISSION_END_LEFT_COL_MIN_W, _
                    $iAvailW - $iMargins - $iWidth * $iZoom)
            $iOffset = $OUT_UI_PAPER_PAD_X + $iLeftW + $MISSION_END_COL_GAP
        Case $OUT_UI_PAGE_MISSION
            $iOffset = $OUT_UI_PAPER_PAD_X
            $iWidth = $OUT_UI_MISSION_OFFER_W
            $iMinW = $OUT_UI_MISSION_OFFER_MIN_W
        Case Else
            $iOffset = $OUT_UI_PAPER_PAD_X
            $iWidth = $OUT_UI_PAGE_ZOOM_ZONE_W
    EndSwitch
    $iWidth = WindowLayoutRules_TightZone($iWidth, $iMinW, $iOffset + $iRightPad, $iZoom, $iAvailW)
EndFunc

; Largeur de la feuille dessinee au zoom $iZoom, resserree a $iAvailW pixels (0 :
; largeur normale). C'est la largeur du contenu de l'ecran : au-dela, il n'y a que
; le fond.
Func RenderOutGameUi_GetSheetWidth($iPageKind, $iZoom, $iAvailW = 0)
    If $iPageKind = $OUT_UI_PAGE_HUB Then Return WindowLayoutRules_FullSize($OUT_UI_CONTENT_W, $OUT_UI_FRAME_W, $iZoom)
    Local $iZoneOffset = 0, $iZoneW = 0, $iZoneRightPad = 0
    RenderOutGameUi_GetPageZone($iPageKind, $iZoom, $iAvailW, $iZoneOffset, $iZoneW, $iZoneRightPad)
    Return $iZoneOffset + $iZoneW * $iZoom + $iZoneRightPad
EndFunc

; Taille logique de l'ecran affiche dans une zone cliente donnee (issue #1451) :
; la zone cliente si elle loge le contenu, sinon le contenu entier, qui defile
; (ViewScroll). $bSelfScroll : l'ecran defile lui-meme en hauteur, il se cale sur
; la hauteur de la fenetre.
;
; Hub : quand il defile, l'etendue va jusqu'a permettre de centrer la vue de jeu
; encadree. Son centre est a droite de celui de la feuille de la moitie de
; (region gauche - marge droite), et sous celui du contenu en hauteur.
;
; Hors hub : la feuille se resserre d'abord a la zone cliente (issue #1452), sauf
; sous la fete, qui y dessine le cadre du hub.
Func RenderOutGameUi_GetLogicalWidth($iPageKind, $iZoom, $iClientW)
    Local $iReach = 0
    If $iPageKind = $OUT_UI_PAGE_HUB Then $iReach = $iClientW + $OUT_UI_LEFT_REGION_W - $OUT_UI_PAPER_PAD_X
    Local $iAvailW = (Celebration_IsActive() ? 0 : $iClientW)
    Return WindowLayoutRules_LogicalSize($iClientW, RenderOutGameUi_GetSheetWidth($iPageKind, $iZoom, $iAvailW), $iReach)
EndFunc

; $iLogicalW : largeur logique de l'ecran, dont depend la hauteur du contenu replie.
Func RenderOutGameUi_GetLogicalHeight($iPageKind, $bSelfScroll, $iZoom, $iClientH, $iLogicalW)
    If $bSelfScroll Then Return $iClientH
    If $iPageKind <> $OUT_UI_PAGE_HUB Then
        Local $iContentH = WindowLayoutRules_FullSize($GAME_BASE_LOGICAL_HEIGHT, $OUT_UI_PAGE_ZOOM_ZONE_H, $iZoom)
        Local $iSheetBottom = WindowLayoutRules_BaseToZone(RenderOutGameUi_GetPageSheetBottom($iPageKind, $iZoom, $iLogicalW), _
                $OUT_UI_TIMELINE_Y, $iZoom) + $OUT_UI_PAPER_BOTTOM_PAD
        If $iSheetBottom > $iContentH Then $iContentH = $iSheetBottom
        Return WindowLayoutRules_LogicalSize($iClientH, $iContentH)
    EndIf
    Local $fViewCenterY = $OUT_UI_TIMELINE_Y + ($OUT_UI_TIMELINE_FRAME_GAP + $OUT_UI_FRAME_H / 2) * $iZoom
    Return WindowLayoutRules_LogicalSize($iClientH, RenderOutGameUi_GetHubHeight($iZoom), Ceiling($fViewCenterY + $iClientH / 2))
EndFunc

; Bas de la feuille (coordonnees de base) d'un ecran plein ecran sans defilement
; propre : elle s'allonge avec son contenu, replie quand elle se resserre.
Func RenderOutGameUi_GetPageSheetBottom($iPageKind, $iZoom, $iLogicalW)
    If Celebration_IsActive() Then Return $OUT_UI_PAGE_SHEET_BOTTOM
    If $iPageKind <> $OUT_UI_PAGE_BILAN And Not GrandesVacances_IsActive() Then Return $OUT_UI_PAGE_SHEET_BOTTOM
    Local $iZoneOffset = 0, $iZoneW = 0, $iZoneRightPad = 0
    RenderOutGameUi_GetPageZone($iPageKind, $iZoom, $iLogicalW, $iZoneOffset, $iZoneW, $iZoneRightPad)
    If $iPageKind = $OUT_UI_PAGE_BILAN Then Return MissionEnd_GetBilanSheetBottom($iZoneW)
    Return GrandesVacances_GetSheetBottom($iZoneW)
EndFunc

; Hauteur du contenu du hub : celle de base, plus ce que gagnent la zone de jeu et
; la rangee du bas (drapeaux agrandis).
Func RenderOutGameUi_GetHubHeight($iZoom)
    Return WindowLayoutRules_FullSize($GAME_BASE_LOGICAL_HEIGHT, $OUT_UI_ZOOM_ZONE_H, $iZoom) + _
            RenderOutGameUi_GetBottomRowHeight($iZoom) - $OUT_UI_VOLUME_BTN_H
EndFunc

; Mise en page de l'ecran affiche, dans l'ordre de priorite de Render_Frame : un
; ecran plein ecran peut s'ouvrir par-dessus le choix de mission.
Func RenderOutGameUi_GetPageKind()
    If GrandesVacances_IsActive() Then Return $OUT_UI_PAGE_WIDE
    If ChezSoi_IsActive() Then Return $OUT_UI_PAGE_HOME
    If RankingScreen_IsActive() Or ForumScreen_IsActive() Then Return $OUT_UI_PAGE_SIDE
    If SkillChoice_IsActive() Then Return $OUT_UI_PAGE_WIDE
    If MissionEnd_IsActive() Then
        If MissionEnd_IsRecapPhase() Then Return $OUT_UI_PAGE_WIDE
        Return $OUT_UI_PAGE_BILAN
    EndIf
    ; La fete jouee par-dessus dessine le cadre du hub : feuille entiere.
    If Mission_ShouldChooseOffer() Then Return (Celebration_IsActive() ? $OUT_UI_PAGE_WIDE : $OUT_UI_PAGE_MISSION)
    Return $OUT_UI_PAGE_HUB
EndFunc

; La largeur vient de Render_ResizeLogicalTarget ($g_iOutUiLayoutWidth), pas de
; $ENGINE_LOGICAL_WIDTH : celle-ci prend la taille de la vue de jeu le temps de
; son rendu.
Func RenderOutGameUi_UpdateLayout()
    Local $iZoom = WindowZoom_GetZoom()
    Local $iPageKind = RenderOutGameUi_GetPageKind()
    If $iZoom <> $g_iOutUiLayoutZoom Or $iPageKind <> $g_iOutUiPageKind Then
        RenderOutGameUi_ApplyLayout($g_iOutUiLayoutWidth, $iZoom, $iPageKind)
    EndIf
    $g_tEngine[$ENGINE_GAME_VIEW_X] = $OUT_UI_GAME_X
    $g_tEngine[$ENGINE_GAME_VIEW_Y] = $OUT_UI_GAME_Y + RenderOutGameUi_GetGameZoneOffsetY()
    $g_tEngine[$ENGINE_GAME_VIEW_WIDTH] = $GAME_VIEW_WIDTH
    $g_tEngine[$ENGINE_GAME_VIEW_HEIGHT] = $GAME_VIEW_HEIGHT
EndFunc

; Decalage vertical de la zone de jeu : nul tant qu'une mission est active (la
; timeline occupe le haut de la feuille), negatif en HOME post-mission pour
; remonter le cadre et combler le trou laisse par la timeline cachee (issue #354).
Func RenderOutGameUi_GetGameZoneOffsetY()
    Return Mission_HasActive() ? 0 : -$OUT_UI_GAME_ZONE_NO_TIMELINE_OFFSET
EndFunc

; Signature scalaire "bon marche" de toutes les entrees DISCRETES de la cle de
; cache hors-jeu (survols, scores, etat/config de mission, defilements, nombre
; d'eleves...). Que des lectures d'entiers et une courte concatenation : aucune
; boucle eleve ni Mission_Get* construisant du texte. La seule entree ANIMEE par
; frame de la cle complete (alpha de flash de note) n'est volontairement PAS ici
; mais geree par $g_bOutUiAnyGradeFlashActive dans ShouldRedraw.
Func RenderOutGameUi_BuildCheapKey()
    Return $g_tEngine[$ENGINE_LOGICAL_WIDTH] & "x" & $g_tEngine[$ENGINE_LOGICAL_HEIGHT] & "z" & $g_iOutUiZoom & "p" & ZoomedPage_GetZoom() & _
            "|m:" & Int($g_tMission[$MISSION_STATUS]) & "," & Int($g_tMission[$MISSION_COURSES_ELAPSED]) & _
            "," & Int($g_tMission[$MISSION_CURRENT_ROUND]) & "," & Int($g_tMission[$MISSION_MAX_ROUNDS]) & _
            "," & Mission_GetBoostedXpReward($g_tMission[$MISSION_XP_REWARD]) & "," & Int($g_tMission[$MISSION_OBJECTIVE_MIN_GRADE]) & _
            "," & Int($g_tMission[$MISSION_OBJECTIVE_REQUIRED_STUDENT_COUNT]) & _
            "," & String($g_tMission[$MISSION_CLASS_LEVEL]) & String($g_tMission[$MISSION_CLASS_LETTER]) & _
            "," & Int($g_tMission[$MISSION_COURSE_TYPE]) & "," & Int($g_tMission[$MISSION_DIFFICULTY]) & _
            "|p:" & Int($g_tScene[$SCENE_PROF_GRADE]) & "," & Int($g_tScene[$SCENE_PROF_LEVEL]) & "," & Int(Progression_IsEndless()) & _
            "," & Int($g_tScene[$SCENE_PROF_XP]) & "," & Int($g_tScene[$SCENE_PROF_BUDGET]) & _
            "," & Int($g_tScene[$SCENE_TURN_ELAPSED]) & _
            "|n:" & UBound($g_aStudents) & "," & UBound($g_aMissionDefeatedCourseCells) & _
            "|h:" & Int($g_iOutUiHoveredXp) & "," & Int($g_iOutUiHoveredGrade) & "," & Int($g_iOutUiHoveredSeasonBreak) & _
            "," & Int($g_iOutUiTopBarHoverIcon) & "," & Int($g_iOutUiTopBarHoverBudget) & "," & Int($g_iOutUiHoveredTimelineCell) & "," & Int($g_iOutUiHoveredTimelineLimit) & "," & Int($g_iOutUiHoveredStudent) & "," & Int($g_iOutUiHoveredBonus) & _
            "," & Int($g_iOutUiHoveredSendStudent) & "," & Int($g_iOutUiHoveredMissionOffer) & "," & Int($g_iOutUiHoveredMissionPsy) & _
            "," & Int($g_iOutUiHoveredMissionBoxReward) & "," & Int($g_iOutUiHoveredMissionBoxObjective) & _
            "," & Int($g_iOutUiMissionChoiceScrollY) & "|lc:" & RenderOutGameUi_GetLeftColumnOffsetY()
EndFunc

Func RenderOutGameUi_ShouldRedraw()
    Local Static $iFramesSinceFull = $OUT_UI_KEY_FULL_INTERVAL
    $iFramesSinceFull += 1

    ; Une popup d'UI EN COURS D'ANIMATION (fade-in/out : alpha ou offset variable)
    ; impose le redraw complet chaque frame pour repeindre le fond dessous et la
    ; recompositer (sinon le buffer persistant fige la 1re frame) (#581). Une fois
    ; la popup stabilisee (VISIBLE, alpha plein), le buffer contient deja l'image
    ; finale : on ne force plus rien, le caller la maintient via KeepAliveTarget et
    ; l'UII reste figee, ce qui restaure le plein framerate au survol (#698).
    If PopupAnim_TargetAnimState($g_tEngine[$ENGINE_LOGICAL_GFX]) = $PA_TARGET_ANIMATING Then
        Return True
    EndIf

    ; Chemin rapide : pas de flash de note en cours, signature scalaire inchangee
    ; et rebuild periodique de securite pas encore du => l'UI hors-jeu est
    ; identique a la frame precedente, on evite la cle complete (~1 ms). Le filet
    ; periodique et $g_bOutUiAnyGradeFlashActive garantissent qu'aucun changement
    ; (anime ou non capture par la signature) ne reste affiche en retard.
    Local $sCheap = RenderOutGameUi_BuildCheapKey()
    If Not $g_bOutUiAnyGradeFlashActive And $iFramesSinceFull < $OUT_UI_KEY_FULL_INTERVAL And $sCheap == $g_sOutUiCheapKey Then
        Return False
    EndIf

    $g_sOutUiCheapKey = $sCheap
    $iFramesSinceFull = 0
    Return (RenderOutGameUi_BuildCacheKey() <> $g_sOutUiDrawKey)
EndFunc

; Force un redessin complet de l'UI hors-jeu au prochain frame normal.
; A appeler quand un overlay plein ecran (choix de skill, bilan, chez soi)
; a recouvert l'ecran : sa cle de cache n'inclut pas l'etat overlay, donc sans
; cette invalidation le retour dans la meme scene ne redessine que la zone de
; jeu et laisse l'overlay visible par-dessous.
Func RenderOutGameUi_RequestRedraw()
    $g_sOutUiDrawKey = ""
    ; Invalide aussi la signature bon marche : BuildCheapKey ne renvoie jamais ""
    ; donc le gate de ShouldRedraw ne prendra pas le chemin rapide et forcera la
    ; reconstruction complete au prochain frame (sinon le redraw force serait saute).
    $g_sOutUiCheapKey = ""
EndFunc

Func RenderOutGameUi_ClearGameViewRect()
    Local $hGraphics = $g_tEngine[$ENGINE_LOGICAL_GFX]
    If $hGraphics = 0 Then
        Return
    EndIf

    RenderOutGameUi_UpdateLayout()
    RenderOutGameUi_FillRect($hGraphics, $g_tEngine[$ENGINE_GAME_VIEW_X], $g_tEngine[$ENGINE_GAME_VIEW_Y], _
            $g_tEngine[$ENGINE_GAME_VIEW_WIDTH], $g_tEngine[$ENGINE_GAME_VIEW_HEIGHT], $BG_COLOR)
EndFunc

Func RenderOutGameUi_Draw($bForceRedraw = False)
    Local $hGraphics = $g_tEngine[$ENGINE_LOGICAL_GFX]
    If $hGraphics = 0 Then
        Return False
    EndIf

    Local $sDrawKey = RenderOutGameUi_BuildCacheKey()
    If Not $bForceRedraw And $sDrawKey = $g_sOutUiDrawKey Then
        Return False
    EndIf

    If Mission_ShouldChooseOffer() Then
        ; Le bandeau est dessine dans la page defilante (issue #263) : pas d'overlay
        ; fixe ici. Il reste cale en haut de page tant qu'on n'a pas scrolle.
        RenderOutGameUi_DrawCachedLayer($OUT_UI_CACHE_MISSION_CHOICE, RenderOutGameUi_BuildMissionChoiceCacheKey(), True)
        ; Bandeau dessine en overlay hors cache, decale du scroll pour defiler avec
        ; la page (issue #263) sans la reconstruire au survol (issue #421).
        RenderOutGameUi_DrawTopBar($hGraphics, -$g_iOutUiMissionChoiceScrollY)
        ; Infobulles des cartes, agrandies avec elles (issue #1340).
        ZoomedPage_BeginPopup()
        RenderOutGameUi_DrawMissionChoicePopup($hGraphics)
        ZoomedPage_EndPopup()
        $g_sOutUiDrawKey = $sDrawKey
        Return True
    EndIf

    RenderOutGameUi_DrawCachedLayer($OUT_UI_CACHE_FIXED, RenderOutGameUi_BuildFixedCacheKey(), True)
    ; Colonne de gauche, decalee par le defilement de la fenetre (issue #1457).
    Local $iColumnOffsetY = RenderOutGameUi_GetLeftColumnOffsetY()
    RenderOutGameUi_DrawCachedLayer($OUT_UI_CACHE_TOP_STATUS, RenderOutGameUi_BuildTopStatusCacheKey(), False, $iColumnOffsetY)
    ; Jauge pleine animee, avant les infobulles qui peuvent la recouvrir ; les
    ; frames sans redessin la reprennent dans Render_Frame (issue #1365).
    RenderOutGameUi_DrawHubXpBarFx($hGraphics)
    ; Hub post-mission (maison, mission validee) : la timeline, les objectifs et
    ; la liste des eleves n'ont plus de sens tant qu'aucune mission n'est active.
    If Mission_HasActive() Then
        RenderOutGameUi_DrawCachedLayer($OUT_UI_CACHE_TIMELINE, RenderOutGameUi_BuildTimelineCacheKey())
        RenderOutGameUi_DrawCachedLayer($OUT_UI_CACHE_OBJECTIVES, RenderOutGameUi_BuildObjectivesCacheKey(), False, $iColumnOffsetY)
        RenderOutGameUi_DrawCachedLayer($OUT_UI_CACHE_CLASS_LIST, RenderOutGameUi_BuildClassListCacheKey(), False, $iColumnOffsetY)
        RenderOutGameUi_DrawCachedLayer($OUT_UI_CACHE_SEND_STUDENT, RenderOutGameUi_BuildSendStudentCacheKey(), False, $iColumnOffsetY)
    Else
        ; Aucune mission active : on comble le vide laisse par les objectifs
        ; masques par un bloc d'invite a relancer un cours (issue #361).
        RenderOutGameUi_DrawNextMissionPanel($hGraphics)
    EndIf
    RenderOutGameUi_DrawSeasonBreakButton($hGraphics)
    RenderOutGameUi_DrawBottomButtons($hGraphics)
    ; Le bandeau du haut est dessine avant les popups pour que celles-ci
    ; s'affichent par dessus lui (issue #419). Pas de defilement sur le hub :
    ; offset 0. Le survol du bandeau et le budget font partie de la cle de
    ; redraw (BuildCacheKey / BuildCheapKey), il reste donc a jour.
    RenderOutGameUi_DrawTopBar($hGraphics)
    RenderOutGameUi_DrawXpPopup($hGraphics)
    RenderOutGameUi_DrawGradePopup($hGraphics)
    RenderOutGameUi_DrawSeasonBreakPopup($hGraphics)
    RenderOutGameUi_DrawBonusPopup($hGraphics)
    If $g_iOutUiHoveredMissionBoxReward Then
        RenderOutGameUi_DrawMissionBoxRewardPopup($hGraphics, $OUT_UI_MISSION_BOX_SLOT_HUB)
    EndIf
    If $g_iOutUiHoveredMissionBoxObjective Then
        RenderOutGameUi_DrawMissionBoxObjectivePopup($hGraphics, $OUT_UI_MISSION_BOX_SLOT_HUB)
    EndIf
    $g_sOutUiDrawKey = $sDrawKey
    Return True
EndFunc

; $iOffsetY : decalage vertical du calque a la pose (son contenu ne change pas).
Func RenderOutGameUi_DrawCachedLayer($iCacheIndex, $sKey, $bOpaque = False, $iOffsetY = 0)
    If Not RenderOutGameUi_EnsureCache($iCacheIndex) Then
        Return
    EndIf

    If $sKey <> String($g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_KEY]) Then
        RenderOutGameUi_RebuildCache($iCacheIndex, $sKey)
    EndIf

    If $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_BITMAP] <> 0 Then
        ; Les couches opaques (fond plein ecran) sont copiees en SourceCopy
        ; au lieu d'un alpha-blend per-pixel sur 1300x630.
        If $bOpaque Then _GDIPlus_GraphicsSetCompositingMode($g_tEngine[$ENGINE_LOGICAL_GFX], 1)
        _GDIPlus_GraphicsDrawImageRect($g_tEngine[$ENGINE_LOGICAL_GFX], $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_BITMAP], 0, $iOffsetY, _
                $g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT])
        If $bOpaque Then _GDIPlus_GraphicsSetCompositingMode($g_tEngine[$ENGINE_LOGICAL_GFX], 0)
    EndIf
EndFunc

Func RenderOutGameUi_EnsureCache($iCacheIndex)
    If $iCacheIndex < 0 Or $iCacheIndex >= $OUT_UI_CACHE_MAX Then
        Return False
    EndIf

    Local $iWidth = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iHeight = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]
    If $iWidth < 1 Or $iHeight < 1 Then
        Return False
    EndIf

    If $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_BITMAP] <> 0 And _
            $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_GRAPHICS] <> 0 And _
            Int($g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_WIDTH]) = $iWidth And _
            Int($g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_HEIGHT]) = $iHeight Then
        Return True
    EndIf

    RenderOutGameUi_DisposeCacheLayer($iCacheIndex)

    ; Variable intermediaire : Render_CreateOffscreenBitmap prend le contexte en
    ; ByRef, ce qu'une case de tableau 2D ne peut pas fournir directement.
    Local $hCacheGfx = 0
    $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_BITMAP] = Render_CreateOffscreenBitmap($iWidth, $iHeight, $hCacheGfx)
    $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_GRAPHICS] = $hCacheGfx
    If $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_BITMAP] = 0 Then
        Return False
    EndIf

    Render_ConfigurePixelArtGraphics($hCacheGfx, False)
    $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_KEY] = ""
    $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_WIDTH] = $iWidth
    $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_HEIGHT] = $iHeight
    Return True
EndFunc

Func RenderOutGameUi_DisposeCache()
    For $iCacheIndex = 0 To $OUT_UI_CACHE_MAX - 1
        RenderOutGameUi_DisposeCacheLayer($iCacheIndex)
    Next
    $g_sOutUiDrawKey = ""
EndFunc

Func RenderOutGameUi_DisposeCacheLayer($iCacheIndex)
    If $iCacheIndex < 0 Or $iCacheIndex >= $OUT_UI_CACHE_MAX Then
        Return
    EndIf

    If $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_GRAPHICS] <> 0 Then
        _GDIPlus_GraphicsDispose($g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_GRAPHICS])
    EndIf
    If $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_BITMAP] <> 0 Then
        _GDIPlus_BitmapDispose($g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_BITMAP])
    EndIf
    $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_GRAPHICS] = 0
    $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_BITMAP] = 0
    $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_KEY] = ""
    $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_WIDTH] = 0
    $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_HEIGHT] = 0
EndFunc

Func RenderOutGameUi_BuildLayoutCacheKey()
    Return $g_tEngine[$ENGINE_LOGICAL_WIDTH] & "x" & $g_tEngine[$ENGINE_LOGICAL_HEIGHT] & "z" & $g_iOutUiZoom & _
            "p" & ZoomedPage_GetZoom() & "w" & ZoomedPage_GetZoneW()
EndFunc

Func RenderOutGameUi_BuildFixedCacheKey()
    ; Le cadre est dessine dans ce calque a un Y dependant de l'etat mission
    ; active (decalage si la timeline est cachee) : la cle doit en tenir compte.
    ; La hauteur de feuille varie aussi avec la taille de classe (issue #407) :
    ; on l'inclut pour redessiner la feuille quand la liste s'allonge.
    Return "fixed|" & RenderOutGameUi_BuildLayoutCacheKey() & "|" & (Mission_HasActive() ? 1 : 0) & _
            "|ph:" & Int(RenderOutGameUi_GetPaperHeight())
EndFunc

Func RenderOutGameUi_BuildTopStatusCacheKey()
    Return "top-status|" & RenderOutGameUi_BuildLayoutCacheKey() & "|" & _
            Int($g_tScene[$SCENE_PROF_GRADE]) & "|" & Int($g_tScene[$SCENE_PROF_LEVEL]) & "|" & Int($g_tScene[$SCENE_PROF_XP])
EndFunc

Func RenderOutGameUi_GetActiveTimelineCell()
    ; Une scene de pause (salle des profs apres un cours du matin, home apres
    ; un cours de l'apres-midi) est toujours rendue sur la cellule juste avant
    ; (COURSES_ELAPSED * 2), c'est-a-dire (COURSES_ELAPSED * 2 - 1).
    Local $iIsRest = ($g_tScene[$SCENE_ACTIVE_TYPE] = $SCENE_TYPE_STAFF_ROOM Or $g_tScene[$SCENE_ACTIVE_TYPE] = $SCENE_TYPE_HOME) ? 1 : 0
    Local $iCell = (Int($g_tMission[$MISSION_COURSES_ELAPSED]) * 2) - $iIsRest
    If $iCell < 0 Then $iCell = 0
    Return $iCell
EndFunc

Func RenderOutGameUi_BuildTimelineCacheKey()
    Return "timeline|" & RenderOutGameUi_BuildLayoutCacheKey() & "|" & _
            RenderOutGameUi_GetActiveTimelineCell() & "|" & Int($g_tMission[$MISSION_MAX_ROUNDS]) & "|" & _
            Int(Mission_GetBonusObjectiveCount()) & "|" & _
            Mission_GetDefeatedCourseCellsSignature() & "|" & _
            Int(RenderOutGameUi_GetTimelineScrollPx())
EndFunc

Func RenderOutGameUi_BuildObjectivesCacheKey()
    Return "objectives|" & RenderOutGameUi_BuildLayoutCacheKey() & "|" & _
            Mission_GetObjectiveText() & "|" & Int(Mission_GetCurrentXpReward()) & "|" & Mission_GetRemainingRoundsText() & _
            "|sb:" & Int(RenderOutGameUi_GetSeasonBreakOffset()) & _
            "|bonus-hover:" & Int($g_iOutUiHoveredBonus) & _
            "|bonus:" & BonusStudent_GetObjectiveText(0) & "," & BonusStudent_GetObjectiveText(1) & _
            "," & Int(BonusStudent_IsTargetMet(0)) & Int(BonusStudent_IsTargetMet(1))
EndFunc

Func RenderOutGameUi_BuildClassListCacheKey()
    Local $sKey = "class-list|" & RenderOutGameUi_BuildLayoutCacheKey() & "|sb:" & Int(RenderOutGameUi_GetSeasonBreakOffset()) & "|" & Mission_GetClassDisplayName() & "|" & Int(Mission_GetDifficulty()) & "|clh:" & Int($g_iOutUiHoveredStudent) & "|"
    ; Alpha de flash par eleve : varie a chaque frame tant qu'une ligne s'estompe,
    ; ce qui force la reconstruction du calque pendant l'animation (issue #435).
    For $i = 0 To UBound($g_aStudents) - 1
        $sKey &= String($g_aStudents[$i][$STUDENT_NAME]) & ":" & Number($g_aStudents[$i][$STUDENT_GRADE]) & ":" & Student_GetGradeFlashAlpha($i) & "|"
    Next
    Return $sKey
EndFunc

Func RenderOutGameUi_BuildSendStudentCacheKey()
    RenderOutGameUi_UpdateSendStudentRect()
    Return "send-student|" & RenderOutGameUi_BuildLayoutCacheKey() & "|" & _
            $g_iOutUiSendStudentX & "," & $g_iOutUiSendStudentY & "," & $g_iOutUiSendStudentW & "," & $g_iOutUiSendStudentH & _
            "|h:" & Int($g_iOutUiHoveredSendStudent) & "|Envoyer un eleve"
EndFunc

Func RenderOutGameUi_BuildMissionChoiceCacheKey()
    Local $sKey = "mission-choice|" & RenderOutGameUi_BuildLayoutCacheKey() & "|"
    RenderOutGameUi_ClampMissionChoiceScroll()
    $sKey &= $g_iOutUiMissionChoiceScrollY & "|"
    ; Carte survolee (bouton « Choisir cette mission ») et barre « Dossiers du
    ; psy » survolee : leur couleur change, la page en cache doit donc etre
    ; reconstruite a chaque transition de survol (issue #599).
    $sKey &= "bh:" & Int($g_iOutUiHoveredMissionOffer) & ",ph:" & Int($g_iOutUiHoveredMissionPsy) & "|"
    ; Le bandeau n'est plus dans la page : il est dessine en overlay apres le blit
    ; (issue #421), son survol n'invalide donc plus le cache de la page.
    For $iOffer = 0 To UBound($g_aMissionOffers) - 1
        $sKey &= RenderOutGameUi_GetMissionOfferCacheKey($iOffer)
    Next
    Return $sKey
EndFunc

Func RenderOutGameUi_RebuildCache($iCacheIndex, $sKey)
    Local $hCacheGraphics = $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_GRAPHICS]
    If $hCacheGraphics = 0 Then
        Return
    EndIf

    _GDIPlus_GraphicsClear($hCacheGraphics, 0x00000000)

    Switch $iCacheIndex
        Case $OUT_UI_CACHE_FIXED
            ReDim $g_aOutUiMissionOfferHitRects[0][4]
            ReDim $g_aOutUiMissionPsyHitRects[0][$OUT_UI_MISSION_PSY_HIT_FIELDS]
            RenderOutGameUi_DrawBackground($hCacheGraphics, Not Mission_ShouldChooseOffer())
            RenderOutGameUi_DrawPaper($hCacheGraphics)
            RenderOutGameUi_DrawFrame($hCacheGraphics)
        Case $OUT_UI_CACHE_TOP_STATUS
            RenderOutGameUi_DrawTopStatus($hCacheGraphics)
        Case $OUT_UI_CACHE_TIMELINE
            RenderOutGameUi_DrawTimelineZoomed($hCacheGraphics)
        Case $OUT_UI_CACHE_OBJECTIVES
            RenderOutGameUi_DrawObjectivesPanel($hCacheGraphics)
        Case $OUT_UI_CACHE_CLASS_LIST
            RenderOutGameUi_DrawClassList($hCacheGraphics)
        Case $OUT_UI_CACHE_SEND_STUDENT
            RenderOutGameUi_DrawSendStudentButton($hCacheGraphics)
        Case $OUT_UI_CACHE_MISSION_CHOICE
            ReDim $g_aOutUiMissionOfferHitRects[0][4]
            ReDim $g_aOutUiMissionPsyHitRects[0][$OUT_UI_MISSION_PSY_HIT_FIELDS]
            RenderOutGameUi_DrawBackground($hCacheGraphics, Not Mission_ShouldChooseOffer())
            RenderOutGameUi_ClampMissionChoiceScroll()
            RenderOutGameUi_DrawMissionChoicePage($hCacheGraphics)
        Case $OUT_UI_CACHE_MISSION_END
            MissionEnd_Draw($hCacheGraphics)
        Case $OUT_UI_CACHE_SKILL_CHOICE
            SkillChoice_Draw($hCacheGraphics)
    EndSwitch

    $g_aOutUiCaches[$iCacheIndex][$OUT_UI_CACHE_KEY] = $sKey
EndFunc

Func RenderOutGameUi_BuildCacheKey()
    If Mission_ShouldChooseOffer() Then
        Return RenderOutGameUi_BuildMissionChoiceCacheKey()
    EndIf
    Return RenderOutGameUi_BuildFixedCacheKey() & "|" & RenderOutGameUi_BuildTopStatusCacheKey() & "|" & _
            RenderOutGameUi_BuildTimelineCacheKey() & "|" & RenderOutGameUi_BuildObjectivesCacheKey() & "|" & _
            RenderOutGameUi_BuildClassListCacheKey() & "|" & RenderOutGameUi_BuildSendStudentCacheKey() & "|xp-hover:" & Int($g_iOutUiHoveredXp) & _
            "|grade-hover:" & Int($g_iOutUiHoveredGrade) & _
            "|sb-hover:" & Int($g_iOutUiHoveredSeasonBreak) & _
            "|mbox-reward-hover:" & Int($g_iOutUiHoveredMissionBoxReward) & _
            "|mbox-objective-hover:" & Int($g_iOutUiHoveredMissionBoxObjective) & _
            "|topbar:" & Int($g_iOutUiTopBarHoverIcon) & ":" & Int($g_iOutUiTopBarHoverBudget) & ":" & Int($g_tScene[$SCENE_PROF_BUDGET]) & _
            "|timeline-hover:" & Int($g_iOutUiHoveredTimelineCell) & ":" & Int($g_iOutUiHoveredTimelineLimit) & _
            "|mission-active:" & (Mission_HasActive() ? 1 : 0) & _
            "|left-column:" & RenderOutGameUi_GetLeftColumnOffsetY()
EndFunc

; Timeline dans son calque. Zoom de la zone de jeu (issue #1338) : dessinee en
; x1 dans un bitmap de passage, puis grossie depuis son coin haut-gauche. Le
; dessin lit la geometrie globale : elle est ramenee le temps du dessin a l'origine
; du bitmap (la timeline remet elle-meme sa transformation a zero).
Func RenderOutGameUi_DrawTimelineZoomed($hGraphics)
    Local $iZoom = $g_iOutUiZoom
    If $iZoom <= 1 Then
        RenderOutGameUi_DrawTimeline($hGraphics)
        Return
    EndIf

    ; Bande dessinee : la timeline et 8 px au-dessus et au-dessous (curseur, cases).
    Local $iMargin = 8
    Local $iW = $OUT_UI_FRAME_W
    Local $iH = $OUT_UI_TIMELINE_H + 2 * $iMargin
    Local $hBandGfx = 0
    Local $hBand = Render_CreateOffscreenBitmap($iW, $iH, $hBandGfx)
    If $hBand = 0 Then Return
    Render_ConfigurePixelArtGraphics($hBandGfx)

    Local $iSavedFrameX = $OUT_UI_FRAME_X
    Local $iSavedTimelineX = $OUT_UI_TIMELINE_X
    $OUT_UI_FRAME_X = 0
    $OUT_UI_TIMELINE_X = 0
    ; $OUT_UI_TIMELINE_Y est une constante : la bande est decalee a la pose.
    _GDIPlus_GraphicsTranslateTransform($hBandGfx, 0, $iMargin - $OUT_UI_TIMELINE_Y)
    RenderOutGameUi_DrawTimeline($hBandGfx)
    $OUT_UI_FRAME_X = $iSavedFrameX
    $OUT_UI_TIMELINE_X = $iSavedTimelineX

    _GDIPlus_GraphicsDrawImageRect($hGraphics, $hBand, $OUT_UI_TIMELINE_X, $OUT_UI_TIMELINE_Y - $iMargin * $iZoom, $iW * $iZoom, $iH * $iZoom)
    _GDIPlus_GraphicsDispose($hBandGfx)
    _GDIPlus_BitmapDispose($hBand)
EndFunc

; Vue de jeu grossie du zoom de la zone de jeu (issue #1338). Elle a ete posee
; en x1 a son coin, particules comprises : on la recopie dans un bitmap de
; passage puis on l'etire en GDI, au facteur entier, sans lissage. Le
; rectangle grossi recouvre celui d'origine.
Func RenderOutGameUi_ZoomGameView()
    Local $iZoom = $g_iOutUiZoom
    If $iZoom <= 1 Or Mission_ShouldChooseOffer() Then Return
    Local $hMemDC = $g_tEngine[$ENGINE_PRESENT_MEM_DC]
    If $hMemDC = 0 Or $g_tEngine[$ENGINE_LOGICAL_GFX] = 0 Then Return
    If Not RenderOutGameUi_EnsureZoomScratch() Then Return

    Local $iX = $g_tEngine[$ENGINE_GAME_VIEW_X]
    Local $iY = $g_tEngine[$ENGINE_GAME_VIEW_Y]
    ; Le buffer vient d'etre peint en GDI+ : sa file doit partir avant la copie.
    Layer_FlushGraphics($g_tEngine[$ENGINE_LOGICAL_GFX])
    _WinAPI_BitBlt($g_hOutUiZoomDC, 0, 0, $GAME_VIEW_WIDTH, $GAME_VIEW_HEIGHT, $hMemDC, $iX, $iY, $SRCCOPY)
    _WinAPI_SetStretchBltMode($hMemDC, $COLORONCOLOR)
    _WinAPI_StretchBlt($hMemDC, $iX, $iY, $GAME_VIEW_WIDTH * $iZoom, $GAME_VIEW_HEIGHT * $iZoom, _
            $g_hOutUiZoomDC, 0, 0, $GAME_VIEW_WIDTH, $GAME_VIEW_HEIGHT, $SRCCOPY)
    ; Les dessins GDI+ qui suivent doivent trouver l'etirement fini.
    Layer_FlushGraphicsGdi()
EndFunc

Func RenderOutGameUi_EnsureZoomScratch()
    If $g_hOutUiZoomDC <> 0 Then Return True
    If $g_tEngine[$ENGINE_PRESENT_MEM_DC] = 0 Then Return False
    $g_hOutUiZoomDC = _WinAPI_CreateCompatibleDC($g_tEngine[$ENGINE_PRESENT_MEM_DC])
    If $g_hOutUiZoomDC = 0 Then Return False
    $g_hOutUiZoomBitmap = _WinAPI_CreateDIB($GAME_VIEW_WIDTH, $GAME_VIEW_HEIGHT)
    If $g_hOutUiZoomBitmap = 0 Then
        RenderOutGameUi_DisposeZoomScratch()
        Return False
    EndIf
    $g_hOutUiZoomOldBitmap = _WinAPI_SelectObject($g_hOutUiZoomDC, $g_hOutUiZoomBitmap)
    Render_RegisterDisposer("RenderOutGameUi_DisposeZoomScratch")
    Return True
EndFunc

Func RenderOutGameUi_DisposeZoomScratch()
    If $g_hOutUiZoomDC <> 0 And $g_hOutUiZoomOldBitmap <> 0 Then
        _WinAPI_SelectObject($g_hOutUiZoomDC, $g_hOutUiZoomOldBitmap)
    EndIf
    If $g_hOutUiZoomBitmap <> 0 Then _WinAPI_DeleteObject($g_hOutUiZoomBitmap)
    If $g_hOutUiZoomDC <> 0 Then _WinAPI_DeleteDC($g_hOutUiZoomDC)
    $g_hOutUiZoomDC = 0
    $g_hOutUiZoomBitmap = 0
    $g_hOutUiZoomOldBitmap = 0
EndFunc

Func RenderOutGameUi_DrawGameView()
    If Mission_ShouldChooseOffer() Then
        Return
    EndIf

    If $g_tEngine[$ENGINE_GAME_VIEW_GFX] = 0 Or $g_tEngine[$ENGINE_GAME_VIEW_BITMAP] = 0 Then
        Return
    EndIf

    ; Page « reste » du profiler (issue #1191) : ce qui tourne entre les sections
    ; sc / hd / ov / bl. Gardees en ligne, un test chacune profiler eteint.
    Local $bPerf = $g_bPerfEnabled
    If $bPerf Then Perf_Begin($PERF_SECTION_RE_CLEAR)
    Local $hFinalGraphics = $g_tEngine[$ENGINE_LOGICAL_GFX]
    Local $iFinalWidth = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iFinalHeight = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]
    Local $iFinalWorldViewHeight = $g_tEngine[$ENGINE_WORLD_VIEW_HEIGHT]

    $g_tEngine[$ENGINE_LOGICAL_GFX] = $g_tEngine[$ENGINE_GAME_VIEW_GFX]
    $g_tEngine[$ENGINE_LOGICAL_WIDTH] = $GAME_VIEW_WIDTH
    $g_tEngine[$ENGINE_LOGICAL_HEIGHT] = $GAME_VIEW_HEIGHT
    $g_tEngine[$ENGINE_WORLD_VIEW_HEIGHT] = Int(($g_tEngine[$ENGINE_HUD_TOP] + 20) / $WORLD_RENDER_SCALE)

    ; Shake scene : decale uniquement le rendu de la scene (et les popups
    ; in-world ancrees a un sprite). Le HUD et l'editeur restent stables.
    ; Releve AVANT l'effacement, qui en depend (issue #1037).
    Local $iShakeX = 0
    Local $iShakeY = 0
    Local $bShakeActive = TeacherCutscene_GetScreenShakeOffset($iShakeX, $iShakeY)

    ; Effacement de la frame precedente, SAUF quand le blit opaque de la couche
    ; statique va de toute facon recouvrir toute la vue (issue #1037) : la scene
    ; ouvre sur ce blit, en SourceCopy. Un plein-vue coute ~0,14 ms.
    If Not Render_StaticSceneBlitCoversGameView($iShakeX, $iShakeY) Then
        _GDIPlus_GraphicsClear($g_tEngine[$ENGINE_LOGICAL_GFX], $BG_COLOR)
    EndIf

    If $bShakeActive Then _GDIPlus_GraphicsTranslateTransform($g_tEngine[$ENGINE_LOGICAL_GFX], $iShakeX, $iShakeY)
    If $bPerf Then Perf_End($PERF_SECTION_RE_CLEAR)
    Perf_Begin($PERF_SECTION_SCENE)
    Render_DrawScene()
    Perf_End($PERF_SECTION_SCENE)
    ; Mode photo (issue #1413) : la scene seule, avant le HUD et ce qui le suit.
    PhotoMode_OnSceneDrawn($g_tEngine[$ENGINE_GAME_VIEW_BITMAP])
    If $bPerf Then Perf_Begin($PERF_SECTION_RE_UNDER_HUD)
    ; Retour a l'identite par reset explicite (et non translate(-shake)) : garantit
    ; que le HUD/splash repartent de l'identite meme si un miroir de sprite a
    ; reinitialise le transform pendant Render_DrawScene, sinon le shake fuyait sur
    ; le HUD (#703). Base du game view = identite, reset = pas d'allocation.
    _GDIPlus_GraphicsResetTransform($g_tEngine[$ENGINE_LOGICAL_GFX])

    ; Calque overlay cinematique "sous le HUD" : assombrit la scene mais
    ; laisse le HUD lisible par dessus (ex. extinction de la lumiere). Aplat
    ; uniforme : pas de shake (eviterait une bande non couverte sur un bord).
    ; Arret maladie a la maison : l'image ondule (issue #1177).
    OffClassAmbience_ApplyWave($g_tEngine[$ENGINE_LOGICAL_GFX])
    ; Interface de la maison hors vague (issue #1179), avec le shake de la scene.
    If $bShakeActive Then _GDIPlus_GraphicsTranslateTransform($g_tEngine[$ENGINE_LOGICAL_GFX], $iShakeX, $iShakeY)
    Render_DrawHomeUiOverlays($g_tEngine[$ENGINE_LOGICAL_GFX])
    _GDIPlus_GraphicsResetTransform($g_tEngine[$ENGINE_LOGICAL_GFX])
    ; Maison : lumiere eteinte et halo de l'ordinateur (issue #1177), sous le
    ; voile des cinematiques.
    HomeLight_DrawUnderHud($g_tEngine[$ENGINE_LOGICAL_GFX])
    ; Classe : teinte orangee du cours de l'apres-midi (issue #1199).
    AfternoonTint_DrawUnderHud($g_tEngine[$ENGINE_LOGICAL_GFX])
    ; Bandes cinema des actions bloquees (issue #1200) : sous le HUD, et sous
    ; les voiles des cinematiques, qui les couvrent avec la scene. Posees dans
    ; le buffer de l'original, elles tremblent avec lui (issue #1502).
    If $bShakeActive Then _GDIPlus_GraphicsTranslateTransform($g_tEngine[$ENGINE_LOGICAL_GFX], $iShakeX, $iShakeY)
    CineBands_Draw($g_tEngine[$ENGINE_LOGICAL_GFX])
    _GDIPlus_GraphicsResetTransform($g_tEngine[$ENGINE_LOGICAL_GFX])
    TeacherCutscene_DrawUnderHudOverlays($g_tEngine[$ENGINE_LOGICAL_GFX])
    ; Bulles de dialogue (gscroller de l'original, issue #1309) : au-dessus de la
    ; scene et de ses voiles, sous le HUD et le fondu enchaine. Elles suivent
    ; le tremblement de la scene, comme les sprites qui les portent.
    If $bShakeActive Then _GDIPlus_GraphicsTranslateTransform($g_tEngine[$ENGINE_LOGICAL_GFX], $iShakeX, $iShakeY)
    SpeechBubble_DrawAll($g_tEngine[$ENGINE_LOGICAL_GFX])
    _GDIPlus_GraphicsResetTransform($g_tEngine[$ENGINE_LOGICAL_GFX])
    ; Voile d'arrivee (issue #1493) : couvre la scene et ses bulles, pas le HUD.
    SceneArrivalFade_Draw($g_tEngine[$ENGINE_LOGICAL_GFX])
    If $bPerf Then Perf_End($PERF_SECTION_RE_UNDER_HUD)

    Perf_Begin($PERF_SECTION_HUD)
    Render_DrawHud()
    Perf_End($PERF_SECTION_HUD)
    If $bPerf Then Perf_Begin($PERF_SECTION_RE_BANNERS)

    ; Composit de l'assistant selectionne : figee a l'ecran (hors shake, comme le
    ; HUD), dessine avant les overlays pour etre couvert par le fondu de scene.
    AssistantComposit_Draw($g_tEngine[$ENGINE_LOGICAL_GFX])
    AssistantComposit_DrawInvocation($g_tEngine[$ENGINE_LOGICAL_GFX])
    ReplayText_Draw($g_tEngine[$ENGINE_LOGICAL_GFX])
    TurnAnnounce_Draw($g_tEngine[$ENGINE_LOGICAL_GFX])
    CourseArrivalBanner_Draw($g_tEngine[$ENGINE_LOGICAL_GFX])
    GoodMorningSplash_Draw($g_tEngine[$ENGINE_LOGICAL_GFX])

    If $bShakeActive Then _GDIPlus_GraphicsTranslateTransform($g_tEngine[$ENGINE_LOGICAL_GFX], $iShakeX, $iShakeY)
    If $bPerf Then Perf_End($PERF_SECTION_RE_BANNERS)
    Perf_Begin($PERF_SECTION_OVERLAYS)
    Render_DrawOverlays()
    TeacherCutscene_DrawOverlays($g_tEngine[$ENGINE_LOGICAL_GFX])
    ; Fade-out des popups en scene (attaque, alerte fin de tour, bulle prof) non
    ; redessinees cette frame : compositees dans le bitmap game view (meme z-order
    ; et shake que les popups vivantes) avant son blit vers le buffer logique (#581).
    ; Popups HUD : apres les tips au curseur, dessines plus bas (issue #1258).
    PopupAnim_DrawExpiring($g_tEngine[$ENGINE_LOGICAL_GFX], True, False)
    Render_DrawStudentDetailOverlays()
    Perf_End($PERF_SECTION_OVERLAYS)
    If $bPerf Then Perf_Begin($PERF_SECTION_RE_POPUPS)
    ; Reset explicite (cf. plus haut) : identite garantie pour les overlays plein
    ; ecran suivants (ValeurTableau, BuyPopup, ErrorOverlay...) quoi qu'aient fait
    ; les miroirs de sprite dans les overlays de scene (#703).
    _GDIPlus_GraphicsResetTransform($g_tEngine[$ENGINE_LOGICAL_GFX])

    ; Fondu enchaine (fx.crossFade, DP_INTERF) : par-dessus la scene, ses bulles
    ; et le HUD (issue #1309).
    TeacherCutscene_DrawCrossFade($g_tEngine[$ENGINE_LOGICAL_GFX])

    ; Overlay tableau "valeur" (clic sur un cadre de la chambre, issue #429) :
    ; par-dessus toute la zone de jeu et le HUD, sans subir le shake.
    ValeurTableau_Render($g_tEngine[$ENGINE_LOGICAL_GFX])
    ; Dessin d'enfant de la classe (issue #1177), meme regime.
    KidsDrawing_Render($g_tEngine[$ENGINE_LOGICAL_GFX])

    ; Popup d'achat d'objet (issue #693) : ancree a la tete de James, par-dessus
    ; la zone de jeu et le HUD ; sous l'ErrorOverlay (budget insuffisant).
    BuyPopup_Render($g_tEngine[$ENGINE_LOGICAL_GFX])

    ; Popup de reponse a un eleve qui leve la main (US #735) : meme ancrage et
    ; meme z-order que la popup d'achat.
    RaiseHand_DrawChoicePopup($g_tEngine[$ENGINE_LOGICAL_GFX])

    ; Selecteur d'attaque du mode debug (US #1016) : meme repere et meme z-order
    ; que la popup d'achat, sous l'overlay d'erreur.
    DebugAttackPicker_Render($g_tEngine[$ENGINE_LOGICAL_GFX])

    ; Message d'une mise en scene (issue #1187) : sous l'overlay d'erreur.
    MessageOverlay_Render($g_tEngine[$ENGINE_LOGICAL_GFX])

    ; Popup « Rejouer le tutoriel ? » du bouton Aide (issue #1435) : meme regime.
    HelpTutoPopup_Render($g_tEngine[$ENGINE_LOGICAL_GFX])

    ; Fenetre des commandes du bouton Aide (issue #1439) : meme regime.
    ControlsHelp_Render($g_tEngine[$ENGINE_LOGICAL_GFX])

    ; Overlay de message d'erreur (issue #644) : par-dessus toute la zone de jeu
    ; et le HUD, sans subir le shake.
    ErrorOverlay_Render($g_tEngine[$ENGINE_LOGICAL_GFX])

    ; Overlay de deblocage d'action de chouchou (issue #764) : meme z-order que
    ; l'overlay d'erreur, dont il partage la chrome.
    PetUnlockOverlay_Render($g_tEngine[$ENGINE_LOGICAL_GFX])

    ; Bulle du tutoriel (issue #1204) : DP_TUTORIAL, au-dessus de toute
    ; l'interface de la zone de jeu.
    Tutorial_Render($g_tEngine[$ENGINE_LOGICAL_GFX])

    ; Tips au curseur (DP_TIP, au-dessus de DP_TUTORIAL) : rien ne les couvre.
    Render_DrawMouseTips($g_tEngine[$ENGINE_LOGICAL_GFX])
    PopupAnim_DrawExpiring($g_tEngine[$ENGINE_LOGICAL_GFX], False, True)

    $g_tEngine[$ENGINE_LOGICAL_GFX] = $hFinalGraphics
    $g_tEngine[$ENGINE_LOGICAL_WIDTH] = $iFinalWidth
    $g_tEngine[$ENGINE_LOGICAL_HEIGHT] = $iFinalHeight
    $g_tEngine[$ENGINE_WORLD_VIEW_HEIGHT] = $iFinalWorldViewHeight
    If $bPerf Then Perf_End($PERF_SECTION_RE_POPUPS)

    Perf_Begin($PERF_SECTION_VIEW_BLIT)
    ; La game view est opaque -- par son effacement au $BG_COLOR, ou par le blit
    ; en SourceCopy de la couche statique qui l'a remplace (issue #1037) : copie
    ; directe sans blend.
    _GDIPlus_GraphicsSetCompositingMode($hFinalGraphics, 1)
    _GDIPlus_GraphicsDrawImageRect($hFinalGraphics, $g_tEngine[$ENGINE_GAME_VIEW_BITMAP], _
            $g_tEngine[$ENGINE_GAME_VIEW_X], $g_tEngine[$ENGINE_GAME_VIEW_Y], $GAME_VIEW_WIDTH, $GAME_VIEW_HEIGHT)
    _GDIPlus_GraphicsSetCompositingMode($hFinalGraphics, 0)
    Perf_End($PERF_SECTION_VIEW_BLIT)
EndFunc

; Fond (bg.png en mosaique) et decorations du haut. $bDecorations = False : la page du choix de
; mission dessine elle-meme les decorations (elles defilent avec elle). Les
; ecrans pleins (Chez soi, Classement, Forums, Grandes vacances) les veulent
; toujours, meme ouverts par-dessus le choix de mission (issue #1319).
Func RenderOutGameUi_DrawBackground($hGraphics, $bDecorations = True)
    RenderOutGameUi_TileAsset($hGraphics, $ASSET_WWW_BG, 0, 0, $g_tEngine[$ENGINE_LOGICAL_WIDTH], $g_tEngine[$ENGINE_LOGICAL_HEIGHT])
    If $bDecorations Then RenderOutGameUi_DrawBackgroundDecorations($hGraphics, 0)
EndFunc

; Images des bords, collees en haut, dans les zones vides a gauche et a droite
; de la feuille : agrandies du plus grand facteur entier qui tient dans la
; largeur de leur zone, puis centrees dedans (fenetre elargie, issue #1338).
Func RenderOutGameUi_DrawBackgroundDecorations($hGraphics, $iOffsetY)
    Local $iX, $iScale
    If RenderOutGameUi_GetBorderImageLayout(False, $iX, $iScale) Then
        Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_BG_TOP_LEFT, $iX, $iOffsetY, $iScale)
    EndIf
    If RenderOutGameUi_GetBorderImageLayout(True, $iX, $iScale) Then
        Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_BG_TOP_RIGHT, $iX, $iOffsetY, $iScale)
    EndIf
EndFunc

; Position et facteur d'une image des bords (gauche ou droite). False si l'image
; manque ou si sa zone vide est nulle.
Func RenderOutGameUi_GetBorderImageLayout($bRight, ByRef $iX, ByRef $iScale)
    Local $iAsset = ($bRight ? $ASSET_WWW_BG_TOP_RIGHT : $ASSET_WWW_BG_TOP_LEFT)
    Local $iImageW = Render_GetAssetWidth($iAsset)
    ; Zones vides de part et d'autre de la feuille dessinee (agrandie sur les
    ; ecrans plein ecran, issue #1340).
    Local $iZoneX = 0
    Local $iZoneW = $g_iOutUiSheetX
    If $bRight Then
        $iZoneX = $g_iOutUiSheetX + $g_iOutUiSheetW
        $iZoneW = $g_tEngine[$ENGINE_LOGICAL_WIDTH] - $iZoneX
    EndIf
    If $iImageW <= 0 Or $iZoneW <= 0 Then Return False
    $iScale = WindowLayoutRules_BorderImageScale($iZoneW, $iImageW)
    $iX = WindowLayoutRules_BorderImageX($iZoneX, $iZoneW, $iImageW * $iScale)
    Return True
EndFunc

; Bas des images des bords, agrandissement compris.
Func RenderOutGameUi_GetBorderImagesBottom()
    Local $iX, $iScale
    Local $iBottom = 0
    If RenderOutGameUi_GetBorderImageLayout(False, $iX, $iScale) Then
        $iBottom = Render_GetAssetHeight($ASSET_WWW_BG_TOP_LEFT) * $iScale
    EndIf
    If RenderOutGameUi_GetBorderImageLayout(True, $iX, $iScale) Then
        Local $iRightBottom = Render_GetAssetHeight($ASSET_WWW_BG_TOP_RIGHT) * $iScale
        If $iRightBottom > $iBottom Then $iBottom = $iRightBottom
    EndIf
    Return $iBottom
EndFunc

Func RenderOutGameUi_DrawPaper($hGraphics)
    RenderOutGameUi_DrawPaperAt($hGraphics, $OUT_UI_PAPER_Y)
EndFunc

Func RenderOutGameUi_DrawPaperAt($hGraphics, $iY)
    RenderOutGameUi_DrawSheet($hGraphics, $iY, RenderOutGameUi_GetPaperHeight())
EndFunc

; Feuille tuilee a sa taille finale (issue #1340) : sur un ecran plein ecran
; agrandi, plus large que la mise en page x1 du contenu qu'elle porte.
Func RenderOutGameUi_DrawSheet($hGraphics, $iY, $iH)
    RenderOutGameUi_TileAsset($hGraphics, $ASSET_WWW_PAPER, $g_iOutUiSheetX, $iY, $g_iOutUiSheetW, $iH)
EndFunc

Func RenderOutGameUi_GetPaperHeight()
    Local $iPaperH = $OUT_UI_PAPER_H
    If Mission_ShouldChooseOffer() Then
        Local $iRequiredH = RenderOutGameUi_GetMissionChoicePageBottom() - $OUT_UI_PAPER_Y
        If $iRequiredH > $iPaperH Then
            $iPaperH = $iRequiredH
        EndIf
    ElseIf Mission_HasActive() Then
        ; Mission en cours : la liste des eleves (issue #407) peut depasser le bas
        ; par defaut quand la classe est grande (jusqu'a 8 eleves), surtout au
        ; plafond de grade. On allonge la feuille pour englober le bouton
        ; « Envoyer un eleve ». Hors mission active, la liste n'est pas dessinee.
        ; Colonne au repos : la feuille ne bouge pas quand elle suit le defilement.
        Local $iRequiredH = RenderOutGameUi_GetSendStudentY() + $OUT_UI_SEND_STUDENT_H + $OUT_UI_PAPER_BOTTOM_PAD - $OUT_UI_PAPER_Y
        If $iRequiredH > $iPaperH Then
            $iPaperH = $iRequiredH
        EndIf
    EndIf

    ; La feuille doit englober les boutons de volume Musique / Sons (issue #611) :
    ; le bouton « Aide » se pose alors proprement en dessous, sans les chevaucher.
    ; Hors du mode « choix d'offre » ou ces boutons ne sont pas dessines.
    If Not Mission_ShouldChooseOffer() Then
        Local $iVolRequiredH = RenderOutGameUi_GetBottomRowY() + RenderOutGameUi_GetBottomRowHeight($g_iOutUiZoom) + _
                $OUT_UI_PAPER_VOLUME_PAD - $OUT_UI_PAPER_Y
        If $iVolRequiredH > $iPaperH Then
            $iPaperH = $iVolRequiredH
        EndIf
    EndIf

    Return $iPaperH
EndFunc

Func RenderOutGameUi_DrawTopStatus($hGraphics)
    RenderOutGameUi_DrawTopStatusAt($hGraphics, $OUT_UI_LEFT_X, $OUT_UI_PAPER_MARGIN_TOP + $OUT_UI_CONTENT_Y, $OUT_UI_LEFT_W, True)
EndFunc

; Grade affiche dans le bloc de statut (borne au dernier grade avec son icone,
; rejoue en boucle au-dela, issue #1365).
Func RenderOutGameUi_GetTopStatusGrade()
    Return Progression_GetEffectiveGrade()
EndFunc

; Padding vertical de l'icone de grade dans le bloc de statut.
Global Const $OUT_UI_TOP_STATUS_GRADE_PAD_Y = 6

; Hauteur du bloc de statut (icone de grade + padding). Partagee pour que les
; ecrans qui reutilisent le bloc (ex. Chez soi) puissent reflower ce qui suit.
Func RenderOutGameUi_GetTopStatusHeight()
    Local $iGradeAsset = $ASSET_WWW_GRADE_1 + RenderOutGameUi_GetTopStatusGrade() - 1
    Local $iGradeH = Render_GetAssetHeight($iGradeAsset)
    If $iGradeH <= 0 Then
        $iGradeH = 40
    EndIf
    Return $iGradeH + ($OUT_UI_TOP_STATUS_GRADE_PAD_Y * 2)
EndFunc

Func RenderOutGameUi_DrawTopStatusAt($hGraphics, $iX, $iY, $iW, $bRegisterXpRect = True)
    Local $iGrade = RenderOutGameUi_GetTopStatusGrade()
    Local $iGradeAsset = $ASSET_WWW_GRADE_1 + $iGrade - 1
    Local $iGradePadY = $OUT_UI_TOP_STATUS_GRADE_PAD_Y
    Local $iGradeH = Render_GetAssetHeight($iGradeAsset)
    If $iGradeH <= 0 Then
        $iGradeH = 40
    EndIf
    Local $iH = $iGradeH + ($iGradePadY * 2)

    RenderOutGameUi_FillRect($hGraphics, $iX, $iY, $iW, $iH, $COLOR_HIGHLIGHT_YELLOW)
    Render_DrawAssetScreenToGraphics($hGraphics, $iGradeAsset, $iX - 2, $iY + $iGradePadY, 1)
    If $bRegisterXpRect Then
        ; Zone survolable de l'icone de grade pour la popup (issue #419).
        Local $iGradeW = Render_GetAssetWidth($iGradeAsset)
        If $iGradeW <= 0 Then $iGradeW = 40
        $g_iOutUiGradeRectX = $iX - 2
        $g_iOutUiGradeRectY = $iY + $iGradePadY
        $g_iOutUiGradeRectW = $iGradeW
        $g_iOutUiGradeRectH = $iGradeH
    EndIf
    Local $iTextY = $iY + Int(($iH - 18) / 2)
    Local $iXpY = RenderOutGameUi_GetXpBarY($iY)
    Local $iLevelX = $iX + 40
    $iLevelX += RenderOutGameUi_DrawTextInline($hGraphics, L10n_Get("OutUi_LevelLabel"), $iLevelX, $iTextY, 11, $COLOR_BRAND_TEAL, True, 18)
    RenderOutGameUi_DrawTextInline($hGraphics, String(Int($g_tScene[$SCENE_PROF_LEVEL])), $iLevelX, $iTextY, 11, $COLOR_BRAND_ORANGE, True, 18)
    If $bRegisterXpRect Then
        $g_iOutUiXpRectX = $iX + 112
        $g_iOutUiXpRectY = $iXpY
        $g_iOutUiXpRectW = $iW - 122
        $g_iOutUiXpRectH = $OUT_UI_XP_BAR_H
    EndIf
    RenderOutGameUi_DrawXpBar($hGraphics, $iX + $OUT_UI_XP_BAR_OFFSET_X, $iXpY, $iW - $OUT_UI_XP_BAR_WIDTH_TRIM, $OUT_UI_XP_BAR_H)
EndFunc

; Haut de la jauge d'XP, centree verticalement dans le bloc de statut pose en $iY.
Func RenderOutGameUi_GetXpBarY($iY)
    Return $iY + Int((RenderOutGameUi_GetTopStatusHeight() - $OUT_UI_XP_BAR_H) / 2)
EndFunc

; Horloge du fondu de la jauge pleine (issue #1365), partagee par tous les ecrans.
Func RenderOutGameUi_GetXpBarFxBlend()
    Local Static $hTimer = TimerInit()
    Return XpBarFxRules_GetBlend(TimerDiff($hTimer))
EndFunc

Func RenderOutGameUi_DrawXpBar($hGraphics, $iX, $iY, $iW, $iH)
    Local $iRequired = Progression_GetXpRequiredForLevel(Int($g_tScene[$SCENE_PROF_LEVEL]))
    ; Niveau maximum du grade : jauge toujours pleine (issue #1365).
    Local $bShownFull = Progression_IsTeacherXpBarShownFull()
    Local $fRatio = 1
    If Not $bShownFull And $iRequired > 0 Then
        $fRatio = $g_tScene[$SCENE_PROF_XP] / $iRequired
    EndIf
    ; Jauge pleine (passage de niveau en attente ou niveau maximum) : remplissage
    ; et bord en fondu entre leurs deux etats (issue #1365).
    Local $iBorderColor = $COLOR_XP_BAR_BORDER
    Local $iFillColor = $COLOR_XP_BAR_FILL
    If $bShownFull Then
        Local $fBlend = RenderOutGameUi_GetXpBarFxBlend()
        $iBorderColor = XpBarFxRules_LerpArgb($COLOR_XP_BAR_FULL_BORDER, $COLOR_XP_BAR_FULL_ALT_BORDER, $fBlend)
        $iFillColor = XpBarFxRules_LerpArgb($COLOR_XP_BAR_FILL, $COLOR_XP_BAR_FULL_ALT_FILL, $fBlend)
    EndIf
    If $fRatio < 0 Then
        $fRatio = 0
    ElseIf $fRatio > 1 Then
        $fRatio = 1
    EndIf

    ; Coins arrondis (issue #613) : antialiasing temporaire, patron
    ; RenderOutGameUi_DrawButtonBg ; le moteur rend en mode 0 (pixel art) ailleurs.
    ; Bord / piste / remplissage concentriques : la piste et le remplissage sont
    ; en retrait d'1px, leur rayon suit donc celui du bord moins 1.
    _GDIPlus_GraphicsSetSmoothingMode($hGraphics, 2)
    Local $iInnerRadius = $OUT_UI_XP_BAR_RADIUS - 1

    Local $hBorderBrush = Render_CreateSolidBrush($iBorderColor)
    If $hBorderBrush <> 0 Then
        Render_FillRoundedRect($hGraphics, $iX, $iY, $iW, $iH, $OUT_UI_XP_BAR_RADIUS, $hBorderBrush)
        _GDIPlus_BrushDispose($hBorderBrush)
    EndIf

    Local $hTrackBrush = Render_CreateSolidBrush($COLOR_XP_BAR_TRACK)
    If $hTrackBrush <> 0 Then
        Render_FillRoundedRect($hGraphics, $iX + 1, $iY + 1, $iW - 2, $iH - 2, $iInnerRadius, $hTrackBrush)
        _GDIPlus_BrushDispose($hTrackBrush)
    EndIf

    Local $iFillW = Int(($iW - 2) * $fRatio)
    If $iFillW > 0 Then
        Local $hFillBrush = Render_CreateSolidBrush($iFillColor)
        If $hFillBrush <> 0 Then
            Render_FillRoundedRect($hGraphics, $iX + 1, $iY + 1, $iFillW, $iH - 2, $iInnerRadius, $hFillBrush)
            _GDIPlus_BrushDispose($hFillBrush)
        EndIf
    EndIf

    _GDIPlus_GraphicsSetSmoothingMode($hGraphics, 0)
EndFunc

; Jauge pleine animee par-dessus une page en cache (issue #1365). Les ecrans qui
; montrent le bloc de statut le gardent dans un calque reconstruit seulement
; quand il change : la jauge pleine y est figee. Chaque frame, l'ecran rappelle
; ceci avec la position du bloc ($iTopX, $iTopY, $iTopW, comme pour
; RenderOutGameUi_DrawTopStatusAt) : la jauge est redessinee seule, fond jaune
; du bloc compris (elle est opaque, rien ne s'accumule dans un buffer garde
; d'une frame a l'autre). $bZoomed : bloc dans la zone agrandie par le zoom de
; la fenetre (ZoomedPage), dessine en x1 puis etire sans lissage comme elle.
; Jauge pas pleine : rien a faire, le calque est a jour.
Func RenderOutGameUi_DrawXpBarFx($hGraphics, $iTopX, $iTopY, $iTopW, $iScrollY = 0, $bZoomed = False)
    If $hGraphics = 0 Or Not Progression_IsTeacherXpBarShownFull() Then
        Return
    EndIf

    Local $iX = $iTopX + $OUT_UI_XP_BAR_OFFSET_X
    Local $iY = RenderOutGameUi_GetXpBarY($iTopY)
    Local $iW = $iTopW - $OUT_UI_XP_BAR_WIDTH_TRIM
    Local $iH = $OUT_UI_XP_BAR_H
    If $iW < 1 Then
        Return
    EndIf

    If $g_hOutUiXpBarFxBmp = 0 Or $g_iOutUiXpBarFxW <> $iW Then
        RenderOutGameUi_DisposeXpBarFx()
        Local $hFxGfx = 0
        $g_hOutUiXpBarFxBmp = Render_CreateOffscreenBitmap($iW, $iH, $hFxGfx)
        If $g_hOutUiXpBarFxBmp = 0 Then
            Return
        EndIf
        $g_hOutUiXpBarFxGfx = $hFxGfx
        $g_iOutUiXpBarFxW = $iW
        Render_ConfigurePixelArtGraphics($hFxGfx, False)
        Render_RegisterDisposer("RenderOutGameUi_DisposeXpBarFx")
    EndIf

    _GDIPlus_GraphicsClear($g_hOutUiXpBarFxGfx, $COLOR_HIGHLIGHT_YELLOW)
    RenderOutGameUi_DrawXpBar($g_hOutUiXpBarFxGfx, 0, 0, $iW, $iH)

    Local $iDstW = $iW
    Local $iDstH = $iH
    If $bZoomed Then
        ZoomedPage_ScaleRect($iX, $iY, $iDstW, $iDstH)
    EndIf
    _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_hOutUiXpBarFxBmp, $iX, $iY - $iScrollY, $iDstW, $iDstH)
EndFunc

Func RenderOutGameUi_DisposeXpBarFx()
    If $g_hOutUiXpBarFxGfx <> 0 Then
        _GDIPlus_GraphicsDispose($g_hOutUiXpBarFxGfx)
    EndIf
    If $g_hOutUiXpBarFxBmp <> 0 Then
        _GDIPlus_BitmapDispose($g_hOutUiXpBarFxBmp)
    EndIf
    $g_hOutUiXpBarFxGfx = 0
    $g_hOutUiXpBarFxBmp = 0
    $g_iOutUiXpBarFxW = 0
EndFunc

; Jauge pleine animee du bloc de statut de la colonne de gauche (issue #1365),
; pose par RenderOutGameUi_DrawTopStatus : hub, Chez soi, classement, forums.
; $iScrollY : defilement de la page qui le porte.
Func RenderOutGameUi_DrawSidebarXpBarFx($hGraphics, $iScrollY = 0)
    RenderOutGameUi_DrawXpBarFx($hGraphics, $OUT_UI_LEFT_X, $OUT_UI_PAPER_MARGIN_TOP + $OUT_UI_CONTENT_Y, $OUT_UI_LEFT_W, $iScrollY)
EndFunc

; Variante du hub : rien pendant le choix de mission (page sans bloc de statut).
Func RenderOutGameUi_DrawHubXpBarFx($hGraphics)
    If Mission_ShouldChooseOffer() Then
        Return
    EndIf
    RenderOutGameUi_DrawSidebarXpBarFx($hGraphics, -RenderOutGameUi_GetLeftColumnOffsetY())
EndFunc

; Hauteur reservee sous le bloc XP pour le bouton « Grandes vacances » (issue
; #389). Nulle hors plafond de grade ; sinon, tous les blocs qui suivent le bloc
; XP (objectifs, mission suivante, liste des eleves...) decalent d'autant.
Func RenderOutGameUi_GetSeasonBreakOffset()
    If Not RenderOutGameUi_IsSeasonBreakShown() Then
        Return 0
    EndIf
    Return $OUT_UI_SEASON_BREAK_MARGIN_TOP + $OUT_UI_SEASON_BREAK_H + $OUT_UI_SEASON_BREAK_MARGIN_BOTTOM
EndFunc

; Dessine le bouton « Grandes vacances » a la position donnee (coin haut-gauche)
; et enregistre sa zone cliquable/survolee. Hors plafond de grade, n'affiche rien
; et neutralise la zone (W=0) pour que le hit-test soit faux.
Func RenderOutGameUi_DrawSeasonBreakButtonAt($hGraphics, $iX, $iY)
    $g_iOutUiSeasonBreakX = $iX
    $g_iOutUiSeasonBreakY = $iY
    $g_iOutUiSeasonBreakH = $OUT_UI_SEASON_BREAK_H
    If Not RenderOutGameUi_IsSeasonBreakShown() Then
        $g_iOutUiSeasonBreakW = 0
        Return
    EndIf
    ; Bouton « fin » (issue #599) : largeur ajustee au libelle + marge interieure.
    Local $sLabel = L10n_Get("OutUi_SeasonBreakButton")
    $g_iOutUiSeasonBreakW = RenderOutGameUi_MeasureButtonWidth($hGraphics, $sLabel, $OUT_UI_SEASON_BREAK_TEXT_SIZE, False)
    If RenderOutGameUi_IsSeasonBreakEnabled() Then
        RenderOutGameUi_DrawButtonRect($hGraphics, $sLabel, $iX, $iY, $g_iOutUiSeasonBreakW, $OUT_UI_SEASON_BREAK_H, _
                $OUT_UI_SEASON_BREAK_TEXT_SIZE, False, $g_iOutUiHoveredSeasonBreak)
    Else
        ; Toutes les competences possedees : grise, l'infobulle explique pourquoi
        ; (issue #1367). Zone gardee pour le survol.
        RenderOutGameUi_DrawButtonRect($hGraphics, $sLabel, $iX, $iY, $g_iOutUiSeasonBreakW, $OUT_UI_SEASON_BREAK_H, _
                $OUT_UI_SEASON_BREAK_TEXT_SIZE, False, False, $COLOR_BTN_DISABLED_BG, $COLOR_BTN_DISABLED_TEXT)
    EndIf
EndFunc

; Bouton « Grandes vacances » affiche : au niveau maximum du grade, ou grise
; une fois toutes les competences possedees (issue #1367).
Func RenderOutGameUi_IsSeasonBreakShown()
    Return Progression_IsTeacherAtGradeCap() Or Progression_IsEndless()
EndFunc

; Bouton cliquable : plus rien a conserver une fois tout possede (issue #1367).
Func RenderOutGameUi_IsSeasonBreakEnabled()
    Return Not Progression_IsEndless()
EndFunc

; Position du bouton dans le hub (juste sous le bloc XP, au-dessus des objectifs).
Func RenderOutGameUi_GetSeasonBreakButtonY()
    Return $OUT_UI_PAPER_MARGIN_TOP + $OUT_UI_CONTENT_Y + 60 + $OUT_UI_SEASON_BREAK_MARGIN_TOP
EndFunc

; Variante hub : positionne le bouton sous le bloc XP de la colonne de gauche.
Func RenderOutGameUi_DrawSeasonBreakButton($hGraphics)
    RenderOutGameUi_DrawSeasonBreakButtonAt($hGraphics, $OUT_UI_LEFT_X, _
            RenderOutGameUi_GetSeasonBreakButtonY() + RenderOutGameUi_GetLeftColumnOffsetY())
EndFunc

Func RenderOutGameUi_IsSeasonBreakRectHovered($iMouseX, $iMouseY)
    If $g_iOutUiSeasonBreakW <= 0 Or $g_iOutUiSeasonBreakH <= 0 Then
        Return 0
    EndIf

    Return HitTest_PointInRect($iMouseX, $iMouseY, $g_iOutUiSeasonBreakX, $g_iOutUiSeasonBreakY, $g_iOutUiSeasonBreakX + $g_iOutUiSeasonBreakW, $g_iOutUiSeasonBreakY + $g_iOutUiSeasonBreakH)
EndFunc

; Popup au survol du bouton, dessinee via cache bitmap (issue #698).
Func RenderOutGameUi_DrawSeasonBreakPopup($hGraphics)
    If Not $g_iOutUiHoveredSeasonBreak Then
        Return
    EndIf

    Local $iAnchorX = $g_iOutUiSeasonBreakX + Int($g_iOutUiSeasonBreakW / 2)
    Local $iAnchorY = $g_iOutUiSeasonBreakY
    Local $sKey = "sb|" & $iAnchorX & "|" & $iAnchorY & "|" & Int(RenderOutGameUi_IsSeasonBreakEnabled())
    RenderOutGameUi__DrawCachedAnchorPopup($hGraphics, "seasonbreak", $sKey, $iAnchorX, $iAnchorY, _
            L10n_Get(RenderOutGameUi_IsSeasonBreakEnabled() ? "OutUi_MaxLevelPopup" : "OutUi_AllSkillsPopup"), $g_hOutUiSeasonBreakPopupBmp, _
            $g_hOutUiSeasonBreakPopupGfx, $g_sOutUiSeasonBreakPopupKey)
EndFunc

; Index du bloc « Objectif bonus » sous le curseur, -1 si aucun (issue #433).
Func RenderOutGameUi_GetHoveredBonus($iMouseX, $iMouseY)
    $iMouseY -= RenderOutGameUi_GetLeftColumnOffsetY()
    For $i = 0 To UBound($g_aOutUiBonusHitRects) - 1
        Local $iW = $g_aOutUiBonusHitRects[$i][2]
        Local $iH = $g_aOutUiBonusHitRects[$i][3]
        If $iW <= 0 Or $iH <= 0 Then ContinueLoop
        Local $iX = $g_aOutUiBonusHitRects[$i][0]
        Local $iY = $g_aOutUiBonusHitRects[$i][1]
        If HitTest_PointInRect($iMouseX, $iMouseY, $iX, $iY, $iX + $iW, $iY + $iH) Then
            Return $i
        EndIf
    Next
    Return -1
EndFunc

; Popup au survol d'un bloc « Objectif bonus » (issue #433), dessinee via cache
; bitmap pour ne pas rejouer le rendu texte chaque frame au survol (issue #698).
Func RenderOutGameUi_DrawBonusPopup($hGraphics)
    If $g_iOutUiHoveredBonus < 0 Or $g_iOutUiHoveredBonus >= UBound($g_aOutUiBonusHitRects) Then
        Return
    EndIf

    Local $iAnchorX = $g_aOutUiBonusHitRects[$g_iOutUiHoveredBonus][0] + Int($g_aOutUiBonusHitRects[$g_iOutUiHoveredBonus][2] / 2)
    Local $iAnchorY = $g_aOutUiBonusHitRects[$g_iOutUiHoveredBonus][1] + RenderOutGameUi_GetLeftColumnOffsetY()
    ; Emplacement rempli (issue #1187) : l'eleve recu, son expediteur et ce qu'il
    ; rapporte, a la place de l'invitation a demander un eleve.
    Local $sText = L10n_Get("OutUi_BonusObjectivePopupL1")
    If $g_iOutUiHoveredBonus < BonusStudent_GetSlotCount() Then $sText = BonusStudent_GetPopupText($g_iOutUiHoveredBonus)
    Local $sKey = $g_iOutUiHoveredBonus & "|" & $iAnchorX & "|" & $iAnchorY & "|" & $sText
    RenderOutGameUi__DrawCachedAnchorPopup($hGraphics, "bonus", $sKey, $iAnchorX, $iAnchorY, $sText, _
            $g_hOutUiBonusPopupBmp, $g_hOutUiBonusPopupGfx, $g_sOutUiBonusPopupKey)
EndFunc

; Rendu cache d'une popup ancree (non-HUD). (Re)cree le bitmap plein ecran si
; besoin, rejoue le rendu texte+outline seulement quand la cle change, puis
; re-blitte via PopupAnim (fade-in + montee + fade-out). Meme pattern que
; ChezSoi_DrawSkillPopup (issue #698). Les handles du cache sont passes ByRef :
; chaque popup a ses propres globals (bitmaps distincts, un fade-out pouvant se
; compositer apres qu'un autre a repris le survol).
Func RenderOutGameUi__DrawCachedAnchorPopup($hGraphics, $sPopupId, $sKey, $iAnchorX, $iAnchorY, _
        $sContent, ByRef $hBmp, ByRef $hGfx, ByRef $sCacheKey)
    Local $iLogicalW = $g_tEngine[$ENGINE_LOGICAL_WIDTH]
    Local $iLogicalH = $g_tEngine[$ENGINE_LOGICAL_HEIGHT]

    ; (Re)creation du bitmap (absent ou resolution changee). Les deux caches
    ; partagent les dimensions courantes : on les libere tous les deux au besoin.
    If $hBmp = 0 Or $hGfx = 0 Or $g_iOutUiPopupCacheW <> $iLogicalW Or $g_iOutUiPopupCacheH <> $iLogicalH Then
        RenderOutGameUi_DisposePopupCaches()
        $g_iOutUiPopupCacheW = $iLogicalW
        $g_iOutUiPopupCacheH = $iLogicalH
        $hBmp = Render_CreateOffscreenBitmap($iLogicalW, $iLogicalH, $hGfx)
        If $hBmp = 0 Then
            ; Secours (allocation echouee) : dessin direct, sans cache ni animation.
            Render_DrawSimpleHelperPopupToGraphics($hGraphics, $iAnchorX, $iAnchorY, $sContent)
            Return
        EndIf
        Render_ConfigurePixelArtGraphics($hGfx, False)
        $sCacheKey = ""
        Render_RegisterDisposer("RenderOutGameUi_DisposePopupCaches")
    EndIf

    ; Tant que la cle (ancrage) est stable, on re-blitte sans rejouer le rendu texte.
    If $sKey <> $sCacheKey Then
        _GDIPlus_GraphicsClear($hGfx, 0x00000000)
        Render_DrawSimpleHelperPopupToGraphics($hGfx, $iAnchorX, $iAnchorY, $sContent)
        $sCacheKey = $sKey
    EndIf
    ; Cache plein ecran (emprunte) : PopupAnim en conserve la reference pour
    ; compositer le fade-out apres le survol. Blit a (0,0) : les coords sont deja
    ; absolues dans le bitmap.
    PopupAnim_BlitBitmap($hGraphics, $sPopupId, $hBmp, 0, 0, False)
EndFunc

; Libere les bitmaps des caches de popup ancree (survol bonus / pause de saison).
; Enregistree comme disposer (Game_Shutdown) ; les references empruntees par
; PopupAnim sont videes a chaque changement de scene via PopupAnim_Reset.
Func RenderOutGameUi_DisposePopupCaches()
    If $g_hOutUiBonusPopupGfx <> 0 Then
        _GDIPlus_GraphicsDispose($g_hOutUiBonusPopupGfx)
        $g_hOutUiBonusPopupGfx = 0
    EndIf
    If $g_hOutUiBonusPopupBmp <> 0 Then
        _GDIPlus_BitmapDispose($g_hOutUiBonusPopupBmp)
        $g_hOutUiBonusPopupBmp = 0
    EndIf
    $g_sOutUiBonusPopupKey = ""
    If $g_hOutUiSeasonBreakPopupGfx <> 0 Then
        _GDIPlus_GraphicsDispose($g_hOutUiSeasonBreakPopupGfx)
        $g_hOutUiSeasonBreakPopupGfx = 0
    EndIf
    If $g_hOutUiSeasonBreakPopupBmp <> 0 Then
        _GDIPlus_BitmapDispose($g_hOutUiSeasonBreakPopupBmp)
        $g_hOutUiSeasonBreakPopupBmp = 0
    EndIf
    $g_sOutUiSeasonBreakPopupKey = ""
    $g_iOutUiPopupCacheW = 0
    $g_iOutUiPopupCacheH = 0
EndFunc

; Encadre de la mission en cours (hub, bilan de fin de cours), haut de
; $OUT_UI_MISSION_BOX_H. $iHoverSlot ($OUT_UI_MISSION_BOX_SLOT_*) : emplacement
; des rects de survol (cf. RenderOutGameUi_DrawObjectiveBox) ; -1 = pas de survol.
Func RenderOutGameUi_DrawMissionBox($hGraphics, $iX, $iY, $iW, $iHoverSlot = -1)
    RenderOutGameUi_DrawObjectiveBox($hGraphics, $iX, $iY, $iW, Mission_GetObjectiveText(), _
            (Mission_GetObjectivePopupText() <> ""), Mission_GetCurrentXpReward(), Mission_GetRemainingRoundsText(), _
            $g_aOutUiMissionBoxObjectiveRects, $g_aOutUiMissionBoxRewardRects, $iHoverSlot)
EndFunc

; Cadre objectif commun a l'encadre de mission et aux cartes du choix de mission
; (issue #1083) : texte de l'objectif puis ligne « XP + icone + (reste N cours) »,
; l'encre a $OUT_UI_MISSION_BOX_MARGIN px des quatre bords ; haut de
; $OUT_UI_MISSION_BOX_H. Enregistre a la ligne $iRow les rects de survol du texte
; de l'objectif ($aObjectiveRects, popup d'objectif si $bHasObjectivePopup, issue
; #1081) et de la ligne XP ($aRewardRects, popup de recompense, issue #1079) ;
; $iRow = -1 : pas de survol.
Func RenderOutGameUi_DrawObjectiveBox($hGraphics, $iX, $iY, $iW, $sObjective, $bHasObjectivePopup, $iXpReward, $sRemaining, _
        ByRef $aObjectiveRects, ByRef $aRewardRects, $iRow)
    RenderOutGameUi_DrawInfoBlockBg($hGraphics, $iX, $iY, $iW, $OUT_UI_MISSION_BOX_H, $COLOR_LIGHT_GREY, $OUT_UI_MISSION_BOX_RADIUS, $COLOR_BRAND_TEAL_MUTED)
    ; C'est l'encre, pas la cellule de texte, qui se pose a MARGIN px de la
    ; bordure (1 px) : cellules reculees de l'ecart cellule/encre.
    Local $iInset = 1 + $OUT_UI_MISSION_BOX_MARGIN
    Local $iTextX = $iX + $iInset - $OUT_UI_MISSION_BOX_INK_LEFT
    Local $iTextW = $iW - (2 * $iInset) + (2 * $OUT_UI_MISSION_BOX_INK_LEFT)
    Local $iObjectiveY = $iY + $iInset - $OUT_UI_MISSION_BOX_INK_TOP
    Local $iRewardY = $iObjectiveY + $OUT_UI_MISSION_BOX_LINE_GAP

    RenderOutGameUi_DrawTextFit($hGraphics, $sObjective, $iTextX, $iObjectiveY, 10, $COLOR_BRAND_TEAL, False, $iTextW, 16)

    Local $sXpReward = String(Int($iXpReward))
    Local $iXpRewardW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sXpReward, 10, True)
    RenderOutGameUi_DrawText($hGraphics, $sXpReward, $iTextX, $iRewardY, 10, $COLOR_BRAND_ORANGE, True, $iXpRewardW + 4, 16)
    Local $iIconX = $iTextX + $iXpRewardW + 3
    Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_ICON_SMALL_XP, $iIconX, $iRewardY + 2, 1)
    Local $iRemainingX = $iIconX + Render_GetAssetWidth($ASSET_WWW_ICON_SMALL_XP) + 5
    Local $iRemainingMaxW = ($iTextX + $iTextW) - $iRemainingX
    RenderOutGameUi_DrawTextFit($hGraphics, $sRemaining, $iRemainingX, $iRewardY, 9, $COLOR_BRAND_TEAL, False, $iRemainingMaxW, 16)

    If $iRow < 0 Then
        Return
    EndIf
    RenderOutGameUi_SetObjectiveHoverRect($hGraphics, $aObjectiveRects, $iRow, $bHasObjectivePopup, $sObjective, _
            $iTextX, $iObjectiveY, $iTextW, 16)
    Local $iRemainingW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sRemaining, 9, False)
    If $iRemainingW > $iRemainingMaxW Then $iRemainingW = $iRemainingMaxW
    RenderOutGameUi_SetLineHoverRect($aRewardRects, $iRow, _
            $iTextX, $iRewardY, ($iRemainingX + $iRemainingW) - $iTextX, 16, $iX, $iW)
EndFunc

; Ligne du bloc objectif (recompense « XP + icone + (reste N cours) », issue
; #1079 ; texte de l'objectif, issue #1081) : rect de survol de la
; ligne et ancre de sa popup, centree horizontalement sur le bloc objectif
; ($iBlockX/$iBlockW), pointe 2 px au-dessus de la ligne.
Func RenderOutGameUi_SetLineHoverRect(ByRef $aRects, $iRow, $iLineX, $iLineY, $iLineW, $iLineH, $iBlockX, $iBlockW)
    If $iRow < 0 Or $iRow >= UBound($aRects) Then
        Return
    EndIf
    $aRects[$iRow][$OUT_UI_MISSION_LINE_HOVER_X] = $iLineX
    $aRects[$iRow][$OUT_UI_MISSION_LINE_HOVER_Y] = $iLineY
    $aRects[$iRow][$OUT_UI_MISSION_LINE_HOVER_W] = $iLineW
    $aRects[$iRow][$OUT_UI_MISSION_LINE_HOVER_H] = $iLineH
    $aRects[$iRow][$OUT_UI_MISSION_LINE_HOVER_ANCHOR_X] = $iBlockX + Int($iBlockW / 2)
    $aRects[$iRow][$OUT_UI_MISSION_LINE_HOVER_ANCHOR_Y] = $iLineY - 2
EndFunc

; Texte de l'objectif (issue #1081) : survolable seulement s'il a une popup
; d'explication ($bHasPopup), sur la largeur mesuree du texte ($iMaxW au plus) ;
; sinon largeur nulle, pour
; qu'un rect d'un objectif precedent ne reste pas actif. Popup centree sur le
; texte (maquette docs/exemple/hover_mention.png), pas sur le bloc.
Func RenderOutGameUi_SetObjectiveHoverRect($hGraphics, ByRef $aRects, $iRow, $bHasPopup, $sObjective, $iLineX, $iLineY, $iMaxW, $iLineH)
    Local $iObjectiveW = 0
    If $bHasPopup Then
        $iObjectiveW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sObjective, 10, False)
        If $iObjectiveW > $iMaxW Then $iObjectiveW = $iMaxW
    EndIf
    RenderOutGameUi_SetLineHoverRect($aRects, $iRow, $iLineX, $iLineY, $iObjectiveW, $iLineH, $iLineX, $iObjectiveW)
EndFunc

Func RenderOutGameUi_IsLineHoverRectHit(ByRef $aRects, $iRow, $iMouseX, $iMouseY)
    If $iRow < 0 Or $iRow >= UBound($aRects) Then
        Return False
    EndIf
    Local $iW = Int($aRects[$iRow][$OUT_UI_MISSION_LINE_HOVER_W])
    Local $iH = Int($aRects[$iRow][$OUT_UI_MISSION_LINE_HOVER_H])
    If $iW <= 0 Or $iH <= 0 Then
        Return False
    EndIf
    Local $iX = Int($aRects[$iRow][$OUT_UI_MISSION_LINE_HOVER_X])
    Local $iY = Int($aRects[$iRow][$OUT_UI_MISSION_LINE_HOVER_Y])
    Return HitTest_PointInRect($iMouseX, $iMouseY, $iX, $iY, $iX + $iW, $iY + $iH)
EndFunc

; Popup de recompense (issue #1079) : XP pleine si l'objectif est atteint dans le
; nombre de cours prevu, XP des heures sup (la moitie, valeur reellement
; creditee) au-dela. Meme rendu que la popup « Votre experience ».
Func RenderOutGameUi_DrawRewardPopup($hGraphics, ByRef $aRects, $iRow, $iXp, $iCourses, $sLayerName)
    Local $mParams[]
    $mParams["xp"] = Int($iXp)
    $mParams["tours_max"] = Int($iCourses)
    $mParams["xp_sup"] = MissionXp_GetOvertimeReward($iXp)

    RenderOutGameUi_DrawLinePopup($hGraphics, $aRects, $iRow, L10n_Get("OutUi_MissionRewardPopup", $mParams), 220, True, $sLayerName)
EndFunc

; Popup d'explication d'un objectif (issue #1081, cf.
; Mission_FormatObjectivePopupText), lignes calees a gauche. Les lignes sont
; courtes et coupees a la main : pas d'enroulement, qui les redecouperait.
Func RenderOutGameUi_DrawObjectivePopup($hGraphics, ByRef $aRects, $iRow, $sText, $sLayerName)
    If $sText = "" Then
        Return
    EndIf
    RenderOutGameUi_DrawLinePopup($hGraphics, $aRects, $iRow, $sText, 0, False, $sLayerName)
EndFunc

; Popup ancree sur une ligne du bloc objectif ($aRects[$iRow], cf.
; RenderOutGameUi_SetLineHoverRect). Meme rendu que la popup « Votre experience »,
; lignes centrees ou non ($bCenterLines).
Func RenderOutGameUi_DrawLinePopup($hGraphics, ByRef $aRects, $iRow, $sContent, $iMaxWidth, $bCenterLines, $sLayerName)
    If $iRow < 0 Or $iRow >= UBound($aRects) Then
        Return
    EndIf

    Local $iAnchorX = Int($aRects[$iRow][$OUT_UI_MISSION_LINE_HOVER_ANCHOR_X])
    Local $iAnchorY = Int($aRects[$iRow][$OUT_UI_MISSION_LINE_HOVER_ANCHOR_Y]) + RenderOutGameUi_GetLeftColumnOffsetY()
    ; Meme contenu au meme endroit : le calque est repose tel quel, sans refaire
    ; son dessin a chaque frame (issue #1193).
    Local $sLayerKey = $sContent & "|" & $iAnchorX & "|" & $iAnchorY & "|" & $iMaxWidth & "|" & ($bCenterLines ? 1 : 0)
    If PopupAnim_ReuseLayer($hGraphics, $sLayerName, $sLayerKey, False) Then Return
    Local $hLayer = PopupAnim_BeginLayer($hGraphics, $sLayerName)
    Render_DrawSimpleHelperPopupToGraphics($hLayer, $iAnchorX, $iAnchorY, $sContent, _
            $COLOR_POPUP_BG, False, $COLOR_POPUP_BORDER, False, $COLOR_WHITE, $POPUP_CONTENT_PADDING, 0, $iMaxWidth, $bCenterLines)
    PopupAnim_EndLayer($hGraphics, $sLayerName, False, $sLayerKey)
EndFunc

; Survol de la ligne de recompense de l'encadre de mission de l'ecran $iSlot.
Func RenderOutGameUi_IsMissionBoxRewardHovered($iSlot, $iMouseX, $iMouseY)
    Return (RenderOutGameUi_IsLineHoverRectHit($g_aOutUiMissionBoxRewardRects, $iSlot, $iMouseX, $iMouseY) ? 1 : 0)
EndFunc

; Popup de recompense de la mission en cours, ancree sur l'encadre de l'ecran $iSlot.
Func RenderOutGameUi_DrawMissionBoxRewardPopup($hGraphics, $iSlot)
    RenderOutGameUi_DrawRewardPopup($hGraphics, $g_aOutUiMissionBoxRewardRects, $iSlot, _
            Mission_GetBoostedXpReward($g_tMission[$MISSION_XP_REWARD]), Mission_GetTotalCoursesPlayed(), "mission_box_reward")
EndFunc

; Survol du texte de l'objectif de l'encadre de mission de l'ecran $iSlot (rect
; de largeur nulle, donc jamais survole, si l'objectif n'a pas de popup).
Func RenderOutGameUi_IsMissionBoxObjectiveHovered($iSlot, $iMouseX, $iMouseY)
    Return (RenderOutGameUi_IsLineHoverRectHit($g_aOutUiMissionBoxObjectiveRects, $iSlot, $iMouseX, $iMouseY) ? 1 : 0)
EndFunc

; Popup d'objectif de la mission en cours, ancree sur l'encadre de l'ecran $iSlot.
Func RenderOutGameUi_DrawMissionBoxObjectivePopup($hGraphics, $iSlot)
    RenderOutGameUi_DrawObjectivePopup($hGraphics, $g_aOutUiMissionBoxObjectiveRects, $iSlot, _
            Mission_GetObjectivePopupText(), "mission_box_objective")
EndFunc

; Affichage generique d'une note d'eleve : « XX /20 », rouge si < 10, verte sinon.
; Centralise ici pour rester identique sur tous les ecrans (bilan, recap, ...).
Func RenderOutGameUi_FormatStudentGrade($vGrade)
    Return Student_FormatGrade($vGrade) & " /20"
EndFunc

Func RenderOutGameUi_GetGradeColor($vGrade)
    If Number($vGrade) >= 10 Then
        Return $OUT_UI_GRADE_PASS_COLOR
    EndIf
    Return $OUT_UI_GRADE_FAIL_COLOR
EndFunc

; Bloc d'informations « carte » (bilan, recap, ...) : legere ombre portee, fond de
; couleur parametrable, coins arrondis optionnels ($iCornerRadius = 0 : coins
; droits) et fine bordure d'1px optionnelle ($iBorderColor = 0 : pas de bordure).
; L'ombre et la bordure suivent le contour du bloc (arrondi ou droit). Le rect
; recu est celui du BLOC ; l'appelant place son contenu a
; $OUT_UI_INFO_BLOCK_MARGIN px des bords (issue #597).
Func RenderOutGameUi_DrawInfoBlockBg($hGraphics, $iX, $iY, $iW, $iH, $iBgColor, $iCornerRadius = 0, $iBorderColor = 0)
    ; Arrondis et fondu de l'ombre : antialiasing temporaire (patron RenderEffects),
    ; le moteur travaille en mode 0 (pixel art) partout ailleurs.
    _GDIPlus_GraphicsSetSmoothingMode($hGraphics, 2)

    ; Ombre : couches concentriques translucides, du halo exterieur (1 couche)
    ; vers le bord du bloc (SHADOW_SIZE couches superposees), le fond opaque du
    ; bloc recouvrant ensuite le centre. Le rayon suit celui du bloc.
    Local $hShadowBrush = Render_CreateSolidBrush(BitShift($OUT_UI_INFO_BLOCK_SHADOW_LAYER_ALPHA, -24))
    If $hShadowBrush <> 0 Then
        For $i = $OUT_UI_INFO_BLOCK_SHADOW_SIZE To 1 Step -1
            Local $iLayerRadius = ($iCornerRadius > 0) ? ($iCornerRadius + $i) : 0
            Render_FillRoundedRect($hGraphics, $iX - $i, $iY - $i, $iW + ($i * 2), $iH + ($i * 2), $iLayerRadius, $hShadowBrush)
        Next
        _GDIPlus_BrushDispose($hShadowBrush)
    EndIf

    Local $hBgBrush = Render_CreateSolidBrush($iBgColor)
    If $hBgBrush <> 0 Then
        Render_FillRoundedRect($hGraphics, $iX, $iY, $iW, $iH, $iCornerRadius, $hBgBrush)
        _GDIPlus_BrushDispose($hBgBrush)
    EndIf

    If $iBorderColor <> 0 Then
        ; Contour trace sur des demi-pixels (+0.5, rect reduit d'1px) avec un pen
        ; 1px centre : sur des coordonnees entieres, l'antialiasing etalerait le
        ; trait sur 2px a ~50% d'opacite (bordure qui parait epaisse et delavee).
        ; Ainsi le trait couvre exactement la rangee de pixels du bord du bloc.
        Local $hBorderPath = Render_CreateRoundedRectPath($iX + 0.5, $iY + 0.5, $iW - 1, $iH - 1, $iCornerRadius)
        If $hBorderPath <> 0 Then
            Local $hBorderPen = _GDIPlus_PenCreate($iBorderColor, 1)
            If $hBorderPen <> 0 Then
                _GDIPlus_GraphicsDrawPath($hGraphics, $hBorderPath, $hBorderPen)
                _GDIPlus_PenDispose($hBorderPen)
            EndIf
            _GDIPlus_PathDispose($hBorderPath)
        EndIf
    EndIf

    _GDIPlus_GraphicsSetSmoothingMode($hGraphics, 0)
EndFunc

; Marge interieure d'un bouton plat selon sa declinaison (issue #599).
Func RenderOutGameUi_GetButtonPad($bBold)
    Return $bBold ? $OUT_UI_BUTTON_BOLD_PAD : $OUT_UI_BUTTON_THIN_PAD
EndFunc

; Largeur d'un bouton plat dimensionne sur son libelle (marge interieure de
; part et d'autre du texte).
Func RenderOutGameUi_MeasureButtonWidth($hGraphics, $sLabel, $iTextSize, $bBold)
    Return RenderOutGameUi_MeasureTextWidth($hGraphics, $sLabel, $iTextSize, $bBold) + (2 * RenderOutGameUi_GetButtonPad($bBold))
EndFunc

; Fond arrondi d'un bouton plat, en couleur normale ou survolee. $iBgColor <> 0
; force une couleur (ex. bouton desactive) qui ignore alors l'etat survole.
; Antialiasing temporaire pour les arrondis, patron RenderOutGameUi_DrawInfoBlockBg.
Func RenderOutGameUi_DrawButtonBg($hGraphics, $iX, $iY, $iW, $iH, $bHovered = False, $iBgColor = 0)
    If $iBgColor = 0 Then
        $iBgColor = $bHovered ? $COLOR_BRAND_BUTTON_HOVER : $COLOR_BRAND_BUTTON
    EndIf
    Local $hBrush = Render_CreateSolidBrush($iBgColor)
    If $hBrush = 0 Then
        Return
    EndIf
    _GDIPlus_GraphicsSetSmoothingMode($hGraphics, 2)
    Render_FillRoundedRect($hGraphics, $iX, $iY, $iW, $iH, $OUT_UI_BUTTON_RADIUS, $hBrush)
    _GDIPlus_GraphicsSetSmoothingMode($hGraphics, 0)
    _GDIPlus_BrushDispose($hBrush)
EndFunc

; Bouton plat complet : fond arrondi + libelle centre dans le rect fourni.
; $bBold vaut pour la declinaison (« gras » = marge 10px) ET le style du texte.
Func RenderOutGameUi_DrawButtonRect($hGraphics, $sLabel, $iX, $iY, $iW, $iH, $iTextSize, $bBold, $bHovered = False, $iBgColor = 0, $iTextColor = $COLOR_WHITE)
    RenderOutGameUi_DrawButtonBg($hGraphics, $iX, $iY, $iW, $iH, $bHovered, $iBgColor)
    Local $iTextW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sLabel, $iTextSize, $bBold)
    Local $iTextH = RenderOutGameUi_MeasureTextHeight($hGraphics, $sLabel, $iTextSize, $bBold)
    RenderOutGameUi_DrawText($hGraphics, $sLabel, $iX + Int(($iW - $iTextW) / 2), $iY + Int(($iH - $iTextH) / 2), _
            $iTextSize, $iTextColor, $bBold, $iTextW + 8, $iTextH + 4)
EndFunc

; Survol immediat d'un rect en coordonnees logiques : pour les boutons dessines
; chaque frame hors cache (volume, bilan / recap), sans global d'etat a keyer.
Func RenderOutGameUi_IsRectHoveredNow($iX, $iY, $iW, $iH)
    If $iW <= 0 Or $iH <= 0 Then
        Return False
    EndIf
    Return ($g_tEngine[$ENGINE_MOUSE_X] >= $iX And $g_tEngine[$ENGINE_MOUSE_X] < ($iX + $iW) And _
            $g_tEngine[$ENGINE_MOUSE_Y] >= $iY And $g_tEngine[$ENGINE_MOUSE_Y] < ($iY + $iH))
EndFunc

; Bloc jaune « Resultats de la classe » : tableau Prenom / Note (colorisee, « XX /20 »,
; alignee a droite) de TOUS les eleves, hauteur de ligne adaptative pour eviter le
; defilement. Le titre optionnel ($sCaption) s'affiche a l'interieur du bloc ; il
; n'apparait que sur les ecrans qui le demandent (recap), pas sur le bilan.
; $bShowEvolution : tampon vert a droite des eleves ayant ete battus (HP <= 0)
; pendant le cours (masque sur l'ecran recapitulatif).
Func RenderOutGameUi_DrawClassResultsBox($hGraphics, $iX, $iY, $iW, $iH, $sCaption = "", $bShowEvolution = True)
    If $iH < 40 Then
        Return
    EndIf

    Local $iTopPad = $OUT_UI_INFO_BLOCK_MARGIN
    ; +10px d'espace entre le titre « Resultats de la classe » et l'entete Prenom/Note.
    Local $iCaptionH = ($sCaption <> "") ? 32 : 0
    Local $iHeaderH = 24
    Local $iBottomPad = $OUT_UI_INFO_BLOCK_MARGIN
    Local $iStudentCount = UBound($g_aStudents)

    Local $iRowsAreaH = $iH - $iTopPad - $iCaptionH - $iHeaderH - $iBottomPad
    If $iRowsAreaH < 0 Then
        $iRowsAreaH = 0
    EndIf

    Local $iRowH = 18
    If $iStudentCount > 0 Then
        $iRowH = Int($iRowsAreaH / $iStudentCount)
        If $iRowH > 20 Then
            $iRowH = 20
        ElseIf $iRowH < 14 Then
            $iRowH = 14
        EndIf
    EndIf

    Local $iBoxH = $iTopPad + $iCaptionH + $iHeaderH + ($iStudentCount * $iRowH) + $iBottomPad
    If $iBoxH > $iH Then
        $iBoxH = $iH
    EndIf
    RenderOutGameUi_DrawInfoBlockBg($hGraphics, $iX, $iY, $iW, $iBoxH, $OUT_UI_RESULTS_BG_COLOR)

    ; Bord droit de la colonne « Note » : on reserve la place du tampon d'evolution
    ; quand il peut s'afficher, pour que les notes alignees a droite ne le chevauchent pas.
    Local $iEvolutionReserve = $bShowEvolution ? 22 : 0
    Local $iNoteRight = $iX + $iW - $OUT_UI_INFO_BLOCK_MARGIN - $iEvolutionReserve

    Local $iCurY = $iY + $iTopPad
    If $sCaption <> "" Then
        RenderOutGameUi_DrawTextFit($hGraphics, $sCaption, $iX + $OUT_UI_INFO_BLOCK_MARGIN, $iCurY, 12, $OUT_UI_TEXT_BLUE_COLOR, True, $iW - ($OUT_UI_INFO_BLOCK_MARGIN * 2), 18)
        $iCurY += $iCaptionH
    EndIf

    RenderOutGameUi_DrawTextFit($hGraphics, L10n_Get("OutUi_ColFirstName"), $iX + $OUT_UI_INFO_BLOCK_MARGIN, $iCurY, 10, $OUT_UI_TEXT_BLUE_COLOR, True, 100, 16)
    RenderOutGameUi_DrawTextRight($hGraphics, L10n_Get("OutUi_ColNote"), $iNoteRight, $iCurY, 10, $OUT_UI_TEXT_BLUE_COLOR, True, 16)
    $iCurY += $iHeaderH

    For $i = 0 To $iStudentCount - 1
        If ($iCurY + $iRowH) > ($iY + $iBoxH) Then
            ExitLoop
        EndIf
        RenderOutGameUi_DrawTextFit($hGraphics, String($g_aStudents[$i][$STUDENT_NAME]), $iX + $OUT_UI_INFO_BLOCK_MARGIN, $iCurY, 10, $OUT_UI_TEXT_BLUE_COLOR, False, 100, 16)
        RenderOutGameUi_DrawTextRight($hGraphics, RenderOutGameUi_FormatStudentGrade($g_aStudents[$i][$STUDENT_GRADE]), _
                $iNoteRight, $iCurY, 10, RenderOutGameUi_GetGradeColor($g_aStudents[$i][$STUDENT_GRADE]), False, 16)
        If $bShowEvolution And Int($g_aStudents[$i][$STUDENT_HP]) <= 0 And $g_aAssets[$ASSET_WWW_ICON_EVOLV_UP] <> 0 Then
            Local $iEvolvW = Render_GetAssetWidth($ASSET_WWW_ICON_EVOLV_UP)
            Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_ICON_EVOLV_UP, $iX + $iW - $iEvolvW - $OUT_UI_INFO_BLOCK_MARGIN, $iCurY, 1)
        EndIf
        $iCurY += $iRowH
    Next
EndFunc

Func RenderOutGameUi_DrawBonusBox($hGraphics, $iX, $iY, $iIndex = 0)
    Local $iBoxX = $iX + $OUT_UI_BONUS_ICON_W + 5
    Local $iBoxW = ($iX + $OUT_UI_LEFT_W) - $iBoxX - $OUT_UI_BONUS_RIGHT_PAD

    ; Memorise la zone survolable du bloc (issue #433) : reutilisee par
    ; RenderOutGameUi_UpdateHover pour declencher soulignement + popup.
    If $iIndex >= 0 And $iIndex < UBound($g_aOutUiBonusHitRects) Then
        $g_aOutUiBonusHitRects[$iIndex][0] = $iBoxX
        $g_aOutUiBonusHitRects[$iIndex][1] = $iY
        $g_aOutUiBonusHitRects[$iIndex][2] = $iBoxW
        $g_aOutUiBonusHitRects[$iIndex][3] = $OUT_UI_BONUS_BOX_H
    EndIf
    Local $bHover = ($g_iOutUiHoveredBonus = $iIndex)

    ; Emplacement rempli par un eleve recu (issue #1187) : cadre partage avec le
    ; bilan de fin de cours.
    If $iIndex >= 0 And $iIndex < BonusStudent_GetSlotCount() Then
        RenderOutGameUi_DrawFilledBonusFrame($hGraphics, $iX, $iY, $OUT_UI_LEFT_W - $OUT_UI_BONUS_RIGHT_PAD, $iIndex, $bHover)
        Return
    EndIf

    Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_ICON_PLUS, $iX, $iY + ($OUT_UI_BONUS_BOX_H - $OUT_UI_BONUS_ICON_W)/2, 1)
    RenderOutGameUi_FillRect($hGraphics, $iBoxX, $iY, $iBoxW, $OUT_UI_BONUS_BOX_H, $COLOR_LIGHT_GREY)
    RenderOutGameUi_DrawRect($hGraphics, $iBoxX, $iY, $iBoxW, $OUT_UI_BONUS_BOX_H, 0xFFDBDBDF)
    Local $iTextX = $iX + 30
    Local $iTextY = $iY + 6

    ; « en attente » suit le libelle, mesure dans la langue courante (issue #1476).
    Local $iEnAttenteX = $iTextX + RenderOutGameUi_DrawTextInline($hGraphics, L10n_Get("OutUi_BonusObjective") & " ", $iTextX, $iTextY, 9, $COLOR_BRAND_TEAL, False, 14)
    Local $iEnAttenteW = RenderOutGameUi_DrawTextFit($hGraphics, L10n_Get("OutUi_Pending"), $iEnAttenteX, $iTextY - 1, 9, $COLOR_BRAND_TEAL, True, _
            $iBoxX + $iBoxW - $iEnAttenteX, 14)

    ; Soulignement de la ligne « Objectif bonus : en attente » au survol du bloc.
    If $bHover Then
        RenderOutGameUi_FillRect($hGraphics, $iTextX, $iTextY + 13, ($iEnAttenteX + $iEnAttenteW) - $iTextX, 1, $COLOR_BRAND_TEAL)
    EndIf
EndFunc

; « 14 /20 pour christ-staline » de l'original (issue #1187) : la note a la couleur
; de note, « pour » en teal, le prenom en italique orange. Rend la largeur dessinee.
Func RenderOutGameUi_DrawBonusObjectiveLine($hGraphics, $iSlot, $iX, $iY, $iSize)
    Local $iLineH = $iSize + 6
    Local $sGrade = BonusStudent_GetObjectiveGradeText($iSlot) & " "
    Local $sFor = L10n_Get("BonusObjective_For") & " "
    Local $sName = BonusStudent_GetStudentName($iSlot)
    Local $iCurX = $iX
    Local $iPartW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sGrade, $iSize, False)
    RenderOutGameUi_DrawText($hGraphics, $sGrade, $iCurX, $iY, $iSize, _
            RenderOutGameUi_GetGradeColor(BonusStudent_GetTarget($iSlot)), False, $iPartW + 8, $iLineH)
    $iCurX += $iPartW
    $iPartW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sFor, $iSize, False)
    RenderOutGameUi_DrawText($hGraphics, $sFor, $iCurX, $iY, $iSize, $COLOR_BRAND_TEAL, False, $iPartW + 8, $iLineH)
    $iCurX += $iPartW
    $iPartW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sName, $iSize, $OUT_UI_FONT_ITALIC)
    RenderOutGameUi_DrawText($hGraphics, $sName, $iCurX, $iY, $iSize, $COLOR_BRAND_ORANGE, $OUT_UI_FONT_ITALIC, $iPartW + 8, $iLineH)
    $iCurX += $iPartW
    Return $iCurX - $iX
EndFunc

; Cadre d'un objectif bonus rempli (capture de l'original) : le « + » a gauche, le
; cadre gris sur la largeur restante ($iW comptee depuis $iX), « 14 /20 pour
; <prenom> » sans libelle, et la coche verte des que l'eleve a la note visee.
; Partage par le panneau de gauche et le bilan de fin de cours.
Func RenderOutGameUi_DrawFilledBonusFrame($hGraphics, $iX, $iY, $iW, $iSlot, $bHover = False)
    Local $iBoxX = $iX + $OUT_UI_BONUS_ICON_W + 5
    Local $iBoxW = $iX + $iW - $iBoxX
    Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_ICON_PLUS, $iX, $iY + ($OUT_UI_BONUS_BOX_H - $OUT_UI_BONUS_ICON_W) / 2, 1)
    RenderOutGameUi_FillRect($hGraphics, $iBoxX, $iY, $iBoxW, $OUT_UI_BONUS_BOX_H, $COLOR_LIGHT_GREY)
    RenderOutGameUi_DrawRect($hGraphics, $iBoxX, $iY, $iBoxW, $OUT_UI_BONUS_BOX_H, 0xFFDBDBDF)
    Local $iTextX = $iX + 30
    Local $iTextY = $iY + 6
    Local $iLineW = RenderOutGameUi_DrawBonusObjectiveLine($hGraphics, $iSlot, $iTextX, $iTextY, 9)
    If $bHover Then RenderOutGameUi_FillRect($hGraphics, $iTextX, $iTextY + 13, $iLineW, 1, $COLOR_BRAND_TEAL)
    If BonusStudent_IsTargetMet($iSlot) Then RenderOutGameUi_DrawBonusTick($hGraphics, $iBoxX + $iBoxW, $iY, $OUT_UI_BONUS_BOX_H)
EndFunc

; Coche verte d'un objectif bonus atteint, a droite de son cadre et un peu
; debordante (capture de l'original).
Func RenderOutGameUi_DrawBonusTick($hGraphics, $iBoxRight, $iBoxY, $iBoxH)
    If $g_aAssets[$ASSET_WWW_GREEN_TICK] = 0 Then Return
    Local $iTickW = Render_GetAssetWidth($ASSET_WWW_GREEN_TICK)
    Local $iTickH = Render_GetAssetHeight($ASSET_WWW_GREEN_TICK)
    Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_GREEN_TICK, $iBoxRight - $iTickW - 2, $iBoxY + Int(($iBoxH - $iTickH) / 2), 1)
EndFunc

Func RenderOutGameUi_DrawClassInfo($hGraphics, $iX, $iY, $bDrawSendStudentButton = True)
    Local $iClassNameW = RenderOutGameUi_DrawTextInline($hGraphics, Mission_GetClassDisplayName(), $iX, $iY, 12, $COLOR_BRAND_ORANGE, True, 18)
    ; L'icone garde sa place, sauf derriere un nom plus long (issue #1476).
    If $iClassNameW < $OUT_UI_CLASS_DIFFICULTY_X Then $iClassNameW = $OUT_UI_CLASS_DIFFICULTY_X
    Local $iDifficultyAsset = $ASSET_WWW_ICON_DIFF_1 + Mission_GetDifficulty() - 1
    Render_DrawAssetScreenToGraphics($hGraphics, $iDifficultyAsset, $iX + $iClassNameW, $iY - 2, 1)

    $iY += 26
    RenderOutGameUi_DrawTextFit($hGraphics, L10n_Get("OutUi_ColFirstName"), $iX + 7, $iY, 10, $COLOR_BRAND_TEAL, True, 115, 16)
    Local $iClassRightX = $iX + $OUT_UI_LEFT_W - 20 - $OUT_UI_LEFT_SECTION_RIGHT_PAD
    RenderOutGameUi_DrawTextRight($hGraphics, L10n_Get("OutUi_ColNote"), $iClassRightX, $iY, 10, $COLOR_BRAND_TEAL, True, 16)
    $iY += 20

    Local $iRows = RenderOutGameUi_GetDisplayedStudentRows()

    ; Largeur de surbrillance de ligne : alignee sur la zone survolable
    ; (cf. RenderOutGameUi_GetHoveredClassListStudent).
    Local $iRowW = $OUT_UI_LEFT_W - $OUT_UI_LEFT_SECTION_RIGHT_PAD

    For $i = 0 To $iRows - 1
        ; Fond jaune de la ligne : plein au survol, sinon flash anime au gain de note.
        If $g_iOutUiHoveredStudent = $i Then
            RenderOutGameUi_FillRect($hGraphics, $iX, $iY, $iRowW, 18, 0xFFFFFCCA)
        Else
            Local $iFlashAlpha = Student_GetGradeFlashAlpha($i)
            If $iFlashAlpha > 0 Then
                RenderOutGameUi_FillRect($hGraphics, $iX, $iY, $iRowW, 18, BitOR(BitShift($iFlashAlpha, -24), 0xFFFCCA))
            EndIf
        EndIf
        RenderOutGameUi_DrawTextFit($hGraphics, String($g_aStudents[$i][$STUDENT_NAME]), $iX + 7, $iY, 10, $COLOR_BRAND_TEAL, False, 90, 16)
        Local $fGrade = Number($g_aStudents[$i][$STUDENT_GRADE])
        Local $iGradeColor = RenderOutGameUi_GetGradeColor($fGrade)
        RenderOutGameUi_DrawTextRight($hGraphics, Student_FormatGrade($fGrade) & " / 20", $iClassRightX, $iY, 10, $iGradeColor, False, 16)
        $iY += 21
    Next

    RenderOutGameUi_UpdateSendStudentRect()
    If $bDrawSendStudentButton Then
        RenderOutGameUi_DrawSendStudentButton($hGraphics)
    EndIf
EndFunc

Func RenderOutGameUi_DrawFrame($hGraphics)
    Local $iFrameY = $OUT_UI_FRAME_Y + RenderOutGameUi_GetGameZoneOffsetY()
    If $g_aAssets[$ASSET_WWW_FRAME_2] <> 0 Then
        Render_DrawAssetScreenToGraphics($hGraphics, $ASSET_WWW_FRAME_2, $OUT_UI_FRAME_X, $iFrameY, $g_iOutUiZoom)
    Else
        RenderOutGameUi_FillRect($hGraphics, $OUT_UI_FRAME_X, $iFrameY, $OUT_UI_FRAME_W * $g_iOutUiZoom, $OUT_UI_FRAME_H * $g_iOutUiZoom, $COLOR_BRAND_YELLOW)
    EndIf
EndFunc

Func RenderOutGameUi_DrawBottomButtons($hGraphics)
    ; Bouton « Aide », skin JAUNE distinct des boutons plats teal (fond de
    ; marque + texte teal, comme avant #599), jaune pale au survol ; un clic
    ; propose de rejouer le tutoriel (issue #1435). Coins A ANGLE DROIT : on
    ; N'UTILISE PAS le helper de bouton plat (arrondi), on remplit un rect net puis
    ; on centre le libelle (issue #611). COLLE au bord bas de la feuille (haut du
    ; bouton = bas de la feuille, sans ecart) et aligne PILE a droite dessus (bord
    ; droit du bouton = bord droit de la feuille, sans marge). Y depuis la hauteur
    ; DYNAMIQUE de la feuille (GetPaperHeight), qui englobe desormais les boutons de
    ; volume : le bouton se pose sous eux. En classe tres chargee la feuille
    ; s'allonge : le bouton descend et se decouvre au defilement (validation user).
    Local $sLabel = L10n_Get("OutUi_Help")
    Local $iBtnW = RenderOutGameUi_MeasureButtonWidth($hGraphics, $sLabel, 9, False)
    Local $iBtnH = 24
    Local $iBtnX = $OUT_UI_PAPER_X + $OUT_UI_PAPER_W - $iBtnW
    Local $iBtnY = $OUT_UI_PAPER_Y + RenderOutGameUi_GetPaperHeight()
    $g_aOutUiHelpHit[0] = $iBtnX
    $g_aOutUiHelpHit[1] = $iBtnY
    $g_aOutUiHelpHit[2] = $iBtnW
    $g_aOutUiHelpHit[3] = $iBtnH
    Local $bHovered = RenderOutGameUi_IsRectHoveredNow($iBtnX, $iBtnY, $iBtnW, $iBtnH)
    RenderOutGameUi_FillRect($hGraphics, $iBtnX, $iBtnY, $iBtnW, $iBtnH, ($bHovered ? $COLOR_BRAND_YELLOW_PALE : $COLOR_BRAND_YELLOW))
    Local $iTextW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sLabel, 9, False)
    Local $iTextH = RenderOutGameUi_MeasureTextHeight($hGraphics, $sLabel, 9, False)
    RenderOutGameUi_DrawText($hGraphics, $sLabel, $iBtnX + Int(($iBtnW - $iTextW) / 2), $iBtnY + Int(($iBtnH - $iTextH) / 2), _
            9, $COLOR_BRAND_TEAL, False, $iTextW + 8, $iTextH + 4)
EndFunc

; Rangee des boutons du bas (langue, zoom, bug, musique, sons) : haut, sous le
; cadre agrandi de la zone de jeu. Partage entre leur dessin et la feuille qui
; doit les englober (issue #611) pour que les deux restent d'accord sur leur
; position quel que soit l'etat mission.
Func RenderOutGameUi_GetBottomRowY()
    Return $OUT_UI_FRAME_Y + RenderOutGameUi_GetGameZoneOffsetY() + $OUT_UI_FRAME_H * $g_iOutUiZoom + $OUT_UI_VOLUME_BTN_FRAME_GAP
EndFunc

; Hauteur de la rangee : les boutons restent en x1, les drapeaux sont agrandis et
; peuvent les depasser. Boutons et drapeaux y sont centres.
Func RenderOutGameUi_GetBottomRowHeight($iZoom)
    Local $iFlagsH = LanguageSelector_GetHeight($iZoom)
    If $iFlagsH > $OUT_UI_VOLUME_BTN_H Then Return $iFlagsH
    Return $OUT_UI_VOLUME_BTN_H
EndFunc

; Etat des trois boutons du bas (issue #1193) : survol de chacun, icone des deux
; volumes, position. Tout ce qui change leur dessin, et rien d'autre.
Func RenderOutGameUi_BuildVolumeButtonsKey()
    Local $iMouseX = $g_tEngine[$ENGINE_MOUSE_X]
    Local $iMouseY = $g_tEngine[$ENGINE_MOUSE_Y]
    Return (RenderOutGameUi_PointInVolumeRect($iMouseX, $iMouseY, $g_aOutUiReportBugHit) ? "1" : "0") & _
            (RenderOutGameUi_PointInVolumeRect($iMouseX, $iMouseY, $g_aOutUiHelpHit) ? "1" : "0") & _
            (RenderOutGameUi_PointInVolumeRect($iMouseX, $iMouseY, $g_aOutUiVolumeMusicHit) ? "1" : "0") & _
            (RenderOutGameUi_PointInVolumeRect($iMouseX, $iMouseY, $g_aOutUiVolumeSfxHit) ? "1" : "0") & _
            (WindowZoom_IsButtonHovered($iMouseX, $iMouseY) ? "1" : "0") & _
            "|" & Sound_GetVolumeIconIndex(Sound_GetMusicVolume()) & "|" & Sound_GetVolumeIconIndex(Sound_GetSfxVolume()) & _
            "|" & WindowZoom_BuildButtonKey() & _
            "|" & LanguageSelector_BuildKey() & _
            "|" & RenderOutGameUi_GetBottomRowY()
EndFunc

; A appeler une fois par frame, AVANT de decider si l'UI hors-jeu est redessinee
; (issue #1193). Les boutons du bas sont sous la zone de jeu : la frame ne
; repeint que la vue de jeu, le buffer les garde tels quels. Ils ne sont donc
; dessines qu'avec l'UI hors-jeu ; quand leur etat change, c'est ce redessin
; complet qui est demande -- ils repartent ainsi d'un fond propre, au lieu
; d'etre repeints par-dessus eux-memes.
Func RenderOutGameUi_SyncVolumeButtons()
    Local $sKey = RenderOutGameUi_BuildVolumeButtonsKey()
    If $sKey == $g_sOutUiVolumeButtonsKey Then
        Return
    EndIf
    $g_sOutUiVolumeButtonsKey = $sKey
    RenderOutGameUi_RequestRedraw()
EndFunc

; Boutons de volume Musique / Sons, ancres en bas a droite de la zone de jeu,
; precedes a gauche du bouton « Signaler un bug » (issue #1096), lui-meme
; precede du bouton « Zoom » (issue #1338).
; Dessines en overlay APRES le blit de la game view (issue #323), et seulement
; les frames ou l'UI hors-jeu est redessinee (issue #1193) : trois libelles et
; trois fonds arrondis coutaient 0,7 ms par frame pour une image qui ne change
; qu'au survol ou au clic. RenderOutGameUi_SyncVolumeButtons demande ce
; redessin des que leur etat change.
Func RenderOutGameUi_DrawVolumeButtons($hGraphics)
    If $hGraphics = 0 Or Mission_ShouldChooseOffer() Then
        Return
    EndIf

    Local $iGameRight = $OUT_UI_GAME_X + $GAME_VIEW_WIDTH * $g_iOutUiZoom
    ; Hauteur = texte (size 9, ~14px) + marge interieure « fin » haut et bas.
    Local $iBtnH = $OUT_UI_VOLUME_BTN_H
    Local $iBtnGap = 8
    Local $iRowY = RenderOutGameUi_GetBottomRowY()
    Local $iRowH = RenderOutGameUi_GetBottomRowHeight($g_iOutUiZoom)
    Local $iBtnY = $iRowY + Int(($iRowH - $iBtnH) / 2)
    Local $iRightX = $iGameRight

    ; Ordre visuel gauche -> droite : Musique, Sons. On part de la droite (Sons
    ; colle au bord droit) et on chaine vers la gauche.
    $iRightX = RenderOutGameUi_DrawVolumeButton($hGraphics, L10n_Get("OutUi_VolumeSfx"), Sound_GetSfxVolume(), _
            $iRightX, $iBtnY, $iBtnH, $g_aOutUiVolumeSfxHit)
    $iRightX -= $iBtnGap
    $iRightX = RenderOutGameUi_DrawVolumeButton($hGraphics, L10n_Get("OutUi_VolumeMusic"), Sound_GetMusicVolume(), _
            $iRightX, $iBtnY, $iBtnH, $g_aOutUiVolumeMusicHit)
    $iRightX -= $iBtnGap
    $iRightX = RenderOutGameUi_DrawReportBugButton($hGraphics, $iRightX, $iBtnY, $iBtnH)
    $iRightX -= $iBtnGap
    WindowZoom_DrawButton($hGraphics, $iRightX, $iBtnY, $iBtnH)
    ; Drapeaux du selecteur de langue (issue #1415) : meme rangee, cales sur le
    ; bord gauche de la zone de jeu et agrandis comme elle.
    LanguageSelector_Draw($hGraphics, $OUT_UI_GAME_X, $iRowY, $iRowH, $g_iOutUiZoom)
EndFunc

; Bouton « Signaler un bug » (issue #1096) aligne sur son bord DROIT : meme fond
; et meme survol que les boutons de volume, libelle seul. Remplit son hit-rect,
; retourne son bord gauche (pour chainer a gauche).
Func RenderOutGameUi_DrawReportBugButton($hGraphics, $iRightX, $iY, $iH)
    Local $iPadX = $OUT_UI_BUTTON_THIN_PAD
    Local $iTextSize = 9
    Local $sLabel = L10n_Get("OutUi_ReportBug")
    Local $iTextW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sLabel, $iTextSize, False)
    Local $iBtnW = $iPadX + $iTextW + $iPadX
    Local $iX = $iRightX - $iBtnW

    RenderOutGameUi_DrawButtonBg($hGraphics, $iX, $iY, $iBtnW, $iH, RenderOutGameUi_IsRectHoveredNow($iX, $iY, $iBtnW, $iH))
    RenderOutGameUi_DrawText($hGraphics, $sLabel, $iX + $iPadX, $iY + Int(($iH - 14) / 2), _
            $iTextSize, $COLOR_WHITE, False, $iTextW + 6, 14)

    $g_aOutUiReportBugHit[0] = $iX
    $g_aOutUiReportBugHit[1] = $iY
    $g_aOutUiReportBugHit[2] = $iBtnW
    $g_aOutUiReportBugHit[3] = $iH
    Return $iX
EndFunc

Func RenderOutGameUi_IsReportBugButtonHit($iMouseX, $iMouseY)
    Return RenderOutGameUi_PointInVolumeRect($iMouseX, $iMouseY, $g_aOutUiReportBugHit)
EndFunc

Func RenderOutGameUi_IsHelpButtonHit($iMouseX, $iMouseY)
    Return RenderOutGameUi_PointInVolumeRect($iMouseX, $iMouseY, $g_aOutUiHelpHit)
EndFunc

; Dessine un bouton de volume aligne sur son bord DROIT ($iRightX). Remplit le
; hit-rect (ByRef) et retourne le bord gauche du bouton (pour chainer a gauche).
Func RenderOutGameUi_DrawVolumeButton($hGraphics, $sLabel, $iVolume, $iRightX, $iY, $iH, ByRef $aHit)
    Local $iPadX = $OUT_UI_BUTTON_THIN_PAD
    Local $iIconSize = 16
    Local $iTextIconGap = 5
    Local $iTextSize = 9

    Local $iTextW = RenderOutGameUi_MeasureTextWidth($hGraphics, $sLabel, $iTextSize, False)
    Local $iBtnW = $iPadX + $iTextW + $iTextIconGap + $iIconSize + $iPadX
    Local $iX = $iRightX - $iBtnW

    ; Dessine chaque frame en overlay : le survol se lit directement a la souris.
    RenderOutGameUi_DrawButtonBg($hGraphics, $iX, $iY, $iBtnW, $iH, RenderOutGameUi_IsRectHoveredNow($iX, $iY, $iBtnW, $iH))
    RenderOutGameUi_DrawText($hGraphics, $sLabel, $iX + $iPadX, $iY + Int(($iH - 14) / 2), _
            $iTextSize, $COLOR_WHITE, False, $iTextW + 6, 14)

    Local $iIconAsset = $ASSET_WWW_VOL_0 + Sound_GetVolumeIconIndex($iVolume)
    If $g_aAssets[$iIconAsset] <> 0 Then
        _GDIPlus_GraphicsDrawImageRect($hGraphics, $g_aAssets[$iIconAsset], _
                $iX + $iPadX + $iTextW + $iTextIconGap, $iY + Int(($iH - $iIconSize) / 2), $iIconSize, $iIconSize)
    EndIf

    $aHit[0] = $iX
    $aHit[1] = $iY
    $aHit[2] = $iBtnW
    $aHit[3] = $iH
    Return $iX
EndFunc

; Clic sur un bouton de volume : cycle le palier (0 -> 50 -> 100 -> 0) du type
; concerne et joue un SFX de retour (audible au nouveau volume pour « Sons »).
; Retourne True si le clic est consomme.
Func RenderOutGameUi_HandleVolumeButtonsClick($iMouseX, $iMouseY)
    If RenderOutGameUi_PointInVolumeRect($iMouseX, $iMouseY, $g_aOutUiVolumeMusicHit) Then
        Sound_CycleMusicVolume()
        Sound_PlaySfx("assets/sounds/sfx/56__SFX_actionSelect.wav")
        Return True
    EndIf
    If RenderOutGameUi_PointInVolumeRect($iMouseX, $iMouseY, $g_aOutUiVolumeSfxHit) Then
        Sound_CycleSfxVolume()
        Sound_PlaySfx("assets/sounds/sfx/56__SFX_actionSelect.wav")
        Return True
    EndIf
    Return False
EndFunc

Func RenderOutGameUi_PointInVolumeRect($iX, $iY, ByRef $aRect)
    If $aRect[2] <= 0 Or $aRect[3] <= 0 Then
        Return False
    EndIf
    Return ($iX >= $aRect[0] And $iX < ($aRect[0] + $aRect[2]) And _
            $iY >= $aRect[1] And $iY < ($aRect[1] + $aRect[3]))
EndFunc

Func RenderOutGameUi_ScreenToGamePoint($iScreenX, $iScreenY, ByRef $iGameX, ByRef $iGameY)
    RenderOutGameUi_UpdateLayout()
    If Mission_ShouldChooseOffer() Then
        $iGameX = $iScreenX
        $iGameY = $iScreenY
        Return False
    EndIf

    ; Vue de jeu affichee grossie du zoom de la zone de jeu (issue #1338).
    Local $iZoom = $g_iOutUiZoom
    Local $iX = $g_tEngine[$ENGINE_GAME_VIEW_X]
    Local $iY = $g_tEngine[$ENGINE_GAME_VIEW_Y]
    Local $iW = $g_tEngine[$ENGINE_GAME_VIEW_WIDTH] * $iZoom
    Local $iH = $g_tEngine[$ENGINE_GAME_VIEW_HEIGHT] * $iZoom

    If $iScreenX < $iX Or $iScreenX >= ($iX + $iW) Or $iScreenY < $iY Or $iScreenY >= ($iY + $iH) Then
        $iGameX = $iScreenX
        $iGameY = $iScreenY
        Return False
    EndIf

    $iGameX = Int(($iScreenX - $iX) / $iZoom)
    $iGameY = Int(($iScreenY - $iY) / $iZoom)
    Return True
EndFunc

Func RenderOutGameUi_HandleLeftClick($iMouseX, $iMouseY)
    If Mission_ShouldChooseOffer() Then
        Return RenderOutGameUi_HandleMissionChoiceClick($iMouseX, $iMouseY)
    EndIf

    If RenderOutGameUi_HandleTimelineNavClick($iMouseX, $iMouseY) Then
        Return True
    EndIf

    If RenderOutGameUi_IsSendStudentRectHovered($iMouseX, $iMouseY) Then
        ; Envoyer un eleve = le recevoir aussitot (issue #1187).
        If Mission_HasActive() Then BonusStudent_TryReceive()
        Return True
    EndIf

    Return True
EndFunc

; Mode debug F1 : un clic sur la note d'un eleve dans le panneau de gauche
; (liste de classe) ajuste sa note de +/- $iDelta (issue #343). Seule la colonne
; de la note reagit : le clic droit sur le reste de la ligne ouvre le detail de
; l'eleve (issue #1315).
Func RenderOutGameUi_HandleClassListGradeDebugClick($iMouseX, $iMouseY, $iDelta)
    If Not Skills_IsDebugRandomHandEnabled() Then
        Return False
    EndIf

    ; Colonne de la note : texte cale a droite sur $iClassRightX, sur 65 px
    ; (RenderOutGameUi_DrawClassInfo).
    Local $iGradeRightX = $OUT_UI_LEFT_X + $OUT_UI_LEFT_W - 20 - $OUT_UI_LEFT_SECTION_RIGHT_PAD
    If $iMouseX < $iGradeRightX - 65 Then
        Return False
    EndIf

    Local $iStudent = RenderOutGameUi_GetHoveredClassListStudent($iMouseX, $iMouseY)
    If $iStudent < 0 Then
        Return False
    EndIf

    Return Student_ApplyDebugGradeDelta($iStudent, $iDelta)
EndFunc

Func RenderOutGameUi_HandleTimelineNavClick($iMouseX, $iMouseY)
    ; Timeline grossie du zoom (issue #1338) : le clic est ramene en x1.
    $iMouseX = WindowLayoutRules_ZoneToBase($iMouseX, $OUT_UI_TIMELINE_X, $g_iOutUiZoom)
    $iMouseY = WindowLayoutRules_ZoneToBase($iMouseY, $OUT_UI_TIMELINE_Y, $g_iOutUiZoom)
    Local $iY = $OUT_UI_TIMELINE_Y
    If $iMouseY < $iY Or $iMouseY >= ($iY + $OUT_UI_TIMELINE_H) Then
        Return False
    EndIf

    Local $iLeftNavX = $OUT_UI_TIMELINE_X
    Local $iRightNavX = $OUT_UI_FRAME_X + $OUT_UI_FRAME_W - $OUT_UI_TIMELINE_NAV_W

    If $iMouseX >= $iLeftNavX And $iMouseX < ($iLeftNavX + $OUT_UI_TIMELINE_NAV_W) Then
        RenderOutGameUi_StepTimeline(-1)
        Return True
    EndIf

    If $iMouseX >= $iRightNavX And $iMouseX < ($iRightNavX + $OUT_UI_TIMELINE_NAV_W) Then
        RenderOutGameUi_StepTimeline(1)
        Return True
    EndIf

    Return False
EndFunc

; Fait defiler la timeline d'un pas vers la gauche ($iDir < 0) ou la droite :
; fleches de navigation, ou L2 / R2 de la manette (issue #1421).
Func RenderOutGameUi_StepTimeline($iDir)
    Local $iScrollStep = RenderOutGameUi_GetTimelineCellWidth(0) + RenderOutGameUi_GetTimelineCellWidth(1)
    Local $iCurrent = RenderOutGameUi_GetTimelineScrollPx()
    Local $iMaxScroll = RenderOutGameUi_GetTimelineMaxScrollPx()
    Local $iNew = $iCurrent + ($iDir < 0 ? -$iScrollStep : $iScrollStep)
    If $iNew < 0 Then $iNew = 0
    If $iNew > $iMaxScroll Then $iNew = $iMaxScroll
    If $iNew = $iCurrent Then Return False
    $g_iOutUiTimelineScrollPx = $iNew
    Render_InvalidateAllCaches()
    Return True
EndFunc

; Remet a « aucun » toutes les cibles de survol de l'UI hors-jeu (issue #577).
; Appele quand la souris entre dans la zone de jeu et a chaque changement de
; scene, pour qu'aucune popup de survol (objectif bonus, XP, note, coupure de
; saison, choix de mission, bandeau du haut) ne reste figee a l'ecran.
Func RenderOutGameUi_ResetHover()
    $g_iOutUiHoveredStudent = -1
    $g_iOutUiHoveredXp = 0
    $g_iOutUiHoveredGrade = 0
    $g_iOutUiHoveredSeasonBreak = 0
    $g_iOutUiHoveredBonus = -1
    $g_iOutUiHoveredMissionCharacter = -1
    $g_iOutUiHoveredMissionDifficulty = -1
    $g_iOutUiHoveredMissionReward = -1
    $g_iOutUiHoveredMissionBoxReward = 0
    $g_iOutUiHoveredMissionObjective = -1
    $g_iOutUiHoveredMissionBoxObjective = 0
    $g_iOutUiHoveredMissionPsy = -1
    $g_iOutUiHoveredMissionOffer = -1
    $g_iOutUiHoveredTimelineCell = -1
    $g_iOutUiHoveredTimelineLimit = 0
    $g_iOutUiTopBarHoverIcon = -1
    $g_iOutUiTopBarHoverBudget = 0
EndFunc

Func RenderOutGameUi_UpdateHover($iMouseX, $iMouseY)
    If Mission_ShouldChooseOffer() Then
        $g_iOutUiHoveredStudent = -1
        $g_iOutUiHoveredXp = 0
        $g_iOutUiHoveredGrade = 0
        $g_iOutUiHoveredSeasonBreak = 0
        $g_iOutUiHoveredBonus = -1
        $g_iOutUiHoveredTimelineCell = -1
        $g_iOutUiHoveredTimelineLimit = 0
        $g_iOutUiHoveredSendStudent = 0
        $g_iOutUiHoveredMissionBoxReward = 0
        $g_iOutUiHoveredMissionBoxObjective = 0
        $g_iOutUiHoveredMissionCharacter = RenderOutGameUi_GetHoveredMissionCharacter($iMouseX, $iMouseY)
        $g_iOutUiHoveredMissionDifficulty = RenderOutGameUi_GetHoveredMissionDifficulty($iMouseX, $iMouseY)
        $g_iOutUiHoveredMissionReward = RenderOutGameUi_GetHoveredMissionReward($iMouseX, $iMouseY)
        $g_iOutUiHoveredMissionObjective = RenderOutGameUi_GetHoveredMissionObjective($iMouseX, $iMouseY)
        $g_iOutUiHoveredMissionPsy = RenderOutGameUi_GetHoveredMissionPsy($iMouseX, $iMouseY)
        $g_iOutUiHoveredMissionOffer = RenderOutGameUi_GetHoveredMissionOffer($iMouseX, $iMouseY)
        Return
    EndIf

    $g_iOutUiHoveredMissionCharacter = -1
    $g_iOutUiHoveredMissionDifficulty = -1
    $g_iOutUiHoveredMissionReward = -1
    $g_iOutUiHoveredMissionObjective = -1
    $g_iOutUiHoveredMissionPsy = -1
    $g_iOutUiHoveredMissionOffer = -1
    ; Zones du bloc de statut et de l'encadre de mission : colonne au repos. Elles
    ; servent a plusieurs ecrans, le decalage de la colonne se retire donc ici.
    Local $iColumnY = $iMouseY - RenderOutGameUi_GetLeftColumnOffsetY()
    ; Le marqueur de limite d'objectif chevauche deux cases : il passe devant.
    $g_iOutUiHoveredTimelineLimit = RenderOutGameUi_IsTimelineLimitAt($iMouseX, $iMouseY) ? 1 : 0
    $g_iOutUiHoveredTimelineCell = ($g_iOutUiHoveredTimelineLimit ? -1 : RenderOutGameUi_GetHoveredTimelineCell($iMouseX, $iMouseY))
    If Not Scene_IsSchool() Then
        $g_iOutUiHoveredStudent = -1
        $g_iOutUiHoveredXp = RenderOutGameUi_IsXpRectHovered($iMouseX, $iColumnY)
        $g_iOutUiHoveredGrade = RenderOutGameUi_IsGradeRectHovered($iMouseX, $iColumnY)
        $g_iOutUiHoveredSeasonBreak = RenderOutGameUi_IsSeasonBreakRectHovered($iMouseX, $iMouseY)
        $g_iOutUiHoveredBonus = Mission_HasActive() ? RenderOutGameUi_GetHoveredBonus($iMouseX, $iMouseY) : -1
        $g_iOutUiHoveredSendStudent = Mission_HasActive() ? RenderOutGameUi_IsSendStudentRectHovered($iMouseX, $iMouseY) : 0
        $g_iOutUiHoveredMissionBoxReward = Mission_HasActive() ? RenderOutGameUi_IsMissionBoxRewardHovered($OUT_UI_MISSION_BOX_SLOT_HUB, $iMouseX, $iColumnY) : 0
        $g_iOutUiHoveredMissionBoxObjective = Mission_HasActive() ? RenderOutGameUi_IsMissionBoxObjectiveHovered($OUT_UI_MISSION_BOX_SLOT_HUB, $iMouseX, $iColumnY) : 0
        Return
    EndIf

    $g_iOutUiHoveredStudent = RenderOutGameUi_GetHoveredClassListStudent($iMouseX, $iMouseY)
    $g_iOutUiHoveredXp = RenderOutGameUi_IsXpRectHovered($iMouseX, $iColumnY)
    $g_iOutUiHoveredGrade = RenderOutGameUi_IsGradeRectHovered($iMouseX, $iColumnY)
    $g_iOutUiHoveredSeasonBreak = RenderOutGameUi_IsSeasonBreakRectHovered($iMouseX, $iMouseY)
    $g_iOutUiHoveredBonus = Mission_HasActive() ? RenderOutGameUi_GetHoveredBonus($iMouseX, $iMouseY) : -1
    $g_iOutUiHoveredSendStudent = Mission_HasActive() ? RenderOutGameUi_IsSendStudentRectHovered($iMouseX, $iMouseY) : 0
    $g_iOutUiHoveredMissionBoxReward = Mission_HasActive() ? RenderOutGameUi_IsMissionBoxRewardHovered($OUT_UI_MISSION_BOX_SLOT_HUB, $iMouseX, $iColumnY) : 0
    $g_iOutUiHoveredMissionBoxObjective = Mission_HasActive() ? RenderOutGameUi_IsMissionBoxObjectiveHovered($OUT_UI_MISSION_BOX_SLOT_HUB, $iMouseX, $iColumnY) : 0
    ; Cadre « Objectif bonus » d'un eleve recu (issue #1429) : meme survol que sa
    ; ligne dans la liste (fleche au-dessus de la tete, ligne surlignee).
    If $g_iOutUiHoveredStudent < 0 Then $g_iOutUiHoveredStudent = BonusStudent_GetStudentIndex($g_iOutUiHoveredBonus)
EndFunc

; Eleve vise par un clic dans le panneau de gauche (issue #1429) : ligne de la
; liste de classe sous la souris, sinon eleve recu du cadre « Objectif bonus »
; sous la souris, -1 si aucun. Relu sous la souris : hors classe, le survol de la
; liste reste a -1 alors que le detail s'ouvre dans toutes les scenes.
Func RenderOutGameUi_GetClickedStudent($iMouseX, $iMouseY)
    If Mission_ShouldChooseOffer() Then Return -1
    Local $iStudent = RenderOutGameUi_GetHoveredClassListStudent($iMouseX, $iMouseY)
    If $iStudent >= 0 Then Return $iStudent
    If Not Mission_HasActive() Then Return -1
    Return BonusStudent_GetStudentIndex(RenderOutGameUi_GetHoveredBonus($iMouseX, $iMouseY))
EndFunc

; Survol du bouton « Envoyer un eleve » (rect renseigne par
; RenderOutGameUi_UpdateSendStudentRect, colonne au repos).
Func RenderOutGameUi_IsSendStudentRectHovered($iMouseX, $iMouseY)
    $iMouseY -= RenderOutGameUi_GetLeftColumnOffsetY()
    If $g_iOutUiSendStudentW <= 0 Or $g_iOutUiSendStudentH <= 0 Then
        Return 0
    EndIf
    Return HitTest_PointInRect($iMouseX, $iMouseY, $g_iOutUiSendStudentX, $g_iOutUiSendStudentY, $g_iOutUiSendStudentX + $g_iOutUiSendStudentW, $g_iOutUiSendStudentY + $g_iOutUiSendStudentH)
EndFunc

Func RenderOutGameUi_IsXpRectHovered($iMouseX, $iMouseY)
    If $g_iOutUiXpRectW <= 0 Or $g_iOutUiXpRectH <= 0 Then
        Return 0
    EndIf

    Return HitTest_PointInRect($iMouseX, $iMouseY, $g_iOutUiXpRectX, $g_iOutUiXpRectY, $g_iOutUiXpRectX + $g_iOutUiXpRectW, $g_iOutUiXpRectY + $g_iOutUiXpRectH)
EndFunc

Func RenderOutGameUi_IsGradeRectHovered($iMouseX, $iMouseY)
    If $g_iOutUiGradeRectW <= 0 Or $g_iOutUiGradeRectH <= 0 Then
        Return 0
    EndIf

    Return HitTest_PointInRect($iMouseX, $iMouseY, $g_iOutUiGradeRectX, $g_iOutUiGradeRectY, $g_iOutUiGradeRectX + $g_iOutUiGradeRectW, $g_iOutUiGradeRectY + $g_iOutUiGradeRectH)
EndFunc

Func RenderOutGameUi_GetHoveredClassListStudent($iMouseX, $iMouseY)
    Local $iRows = RenderOutGameUi_GetDisplayedStudentRows()
    If $iRows <= 0 Then
        Return -1
    EndIf

    Local $iRowX = $OUT_UI_LEFT_X
    Local $iRowRightX = $OUT_UI_LEFT_X + $OUT_UI_LEFT_W - $OUT_UI_LEFT_SECTION_RIGHT_PAD
    Local $iRowY = RenderOutGameUi_GetClassListY() + 26 + 20 + RenderOutGameUi_GetLeftColumnOffsetY()
    Local $iRowHeight = 18
    Local $iRowPitch = 21

    For $iStudent = 0 To $iRows - 1
        If HitTest_PointInRect($iMouseX, $iMouseY, $iRowX, $iRowY, $iRowRightX, $iRowY + $iRowHeight) Then
            Return $iStudent
        EndIf
        $iRowY += $iRowPitch
    Next

    Return -1
EndFunc

Func RenderOutGameUi_TileAsset($hGraphics, $iAsset, $iX, $iY, $iW, $iH)
    If $g_aAssets[$iAsset] = 0 Then
        Return
    EndIf
    Local $iTileW = Render_GetAssetWidth($iAsset)
    Local $iTileH = Render_GetAssetHeight($iAsset)
    If $iTileW < 1 Or $iTileH < 1 Then
        Return
    EndIf

    ; Grand carreau (le motif repete en bloc, issue #1340) : une feuille agrandie
    ; par le zoom de la fenetre ferait des dizaines de milliers de poses du
    ; carreau de 19 px. Meme motif au pixel pres, aligne sur ($iX, $iY).
    Local $hImage = $g_aAssets[$iAsset]
    Local $hBig = RenderOutGameUi_GetBigTile($iAsset, $iTileW, $iTileH)
    If $hBig <> 0 Then
        $hImage = $hBig
        $iTileW = _GDIPlus_ImageGetWidth($hBig)
        $iTileH = _GDIPlus_ImageGetHeight($hBig)
    EndIf

    For $iDrawY = $iY To $iY + $iH - 1 Step $iTileH
        For $iDrawX = $iX To $iX + $iW - 1 Step $iTileW
            Local $iDrawW = $iTileW
            Local $iDrawH = $iTileH
            If $iDrawX + $iDrawW > $iX + $iW Then
                $iDrawW = ($iX + $iW) - $iDrawX
            EndIf
            If $iDrawY + $iDrawH > $iY + $iH Then
                $iDrawH = ($iY + $iH) - $iDrawY
            EndIf
            _GDIPlus_GraphicsDrawImageRectRect($hGraphics, $hImage, 0, 0, $iDrawW, $iDrawH, $iDrawX, $iDrawY, $iDrawW, $iDrawH)
        Next
    Next
EndFunc

; Carreau $iAsset repete en un bloc d'au moins $OUT_UI_BIG_TILE_MIN px de cote
; (nombre entier de carreaux), cree a la premiere demande. 0 si l'allocation
; echoue (le carreau seul est alors pose).
Func RenderOutGameUi_GetBigTile($iAsset, $iTileW, $iTileH)
    Local $sKey = String($iAsset)
    If MapExists($g_mOutUiBigTiles, $sKey) Then Return $g_mOutUiBigTiles[$sKey]

    Local $iCols = Ceiling($OUT_UI_BIG_TILE_MIN / $iTileW)
    Local $iRows = Ceiling($OUT_UI_BIG_TILE_MIN / $iTileH)
    Local $hGfx = 0
    Local $hBig = Render_CreateOffscreenBitmap($iCols * $iTileW, $iRows * $iTileH, $hGfx)
    If $hBig = 0 Then Return 0
    Render_ConfigurePixelArtGraphics($hGfx)
    For $iRow = 0 To $iRows - 1
        For $iCol = 0 To $iCols - 1
            _GDIPlus_GraphicsDrawImageRectRect($hGfx, $g_aAssets[$iAsset], 0, 0, $iTileW, $iTileH, _
                    $iCol * $iTileW, $iRow * $iTileH, $iTileW, $iTileH)
        Next
    Next
    _GDIPlus_GraphicsDispose($hGfx)
    $g_mOutUiBigTiles[$sKey] = $hBig
    Render_RegisterDisposer("RenderOutGameUi_DisposeBigTiles")
    Return $hBig
EndFunc

Func RenderOutGameUi_DisposeBigTiles()
    For $sKey In MapKeys($g_mOutUiBigTiles)
        If $g_mOutUiBigTiles[$sKey] <> 0 Then _GDIPlus_BitmapDispose($g_mOutUiBigTiles[$sKey])
    Next
    Local $mEmpty[]
    $g_mOutUiBigTiles = $mEmpty
EndFunc

Func RenderOutGameUi_FillRect($hGraphics, $iX, $iY, $iW, $iH, $iColor)
    Local $hBrush = Render_CreateSolidBrush($iColor)
    If $hBrush = 0 Then
        Return
    EndIf
    _GDIPlus_GraphicsFillRect($hGraphics, $iX, $iY, $iW, $iH, $hBrush)
    _GDIPlus_BrushDispose($hBrush)
EndFunc

Func RenderOutGameUi_DrawRect($hGraphics, $iX, $iY, $iW, $iH, $iColor)
    Local $hPen = _GDIPlus_PenCreate($iColor, 1)
    If $hPen = 0 Then
        Return
    EndIf
    _GDIPlus_GraphicsDrawRect($hGraphics, $iX, $iY, $iW, $iH, $hPen)
    _GDIPlus_PenDispose($hPen)
EndFunc

Func RenderOutGameUi_DrawText($hGraphics, $sText, $iX, $iY, $iSize, $iColor, $bBold = False, $iLayoutW = 200, $iLayoutH = 24)
    If $g_hFontFamily = 0 Or $sText = "" Then
        Return
    EndIf
    ; Police en cache (issue #979) : elle etait creee puis detruite a chaque appel.
    ; Elle appartient au cache, donc pas de FontDispose ici.
    Local $hFont = Render_GetStyledFont($iSize, $bBold)
    If $hFont = 0 Then
        Return
    EndIf
    Local $hBrush = Render_CreateSolidBrush($iColor)
    Local $tLayout = _GDIPlus_RectFCreate($iX, $iY, $iLayoutW, $iLayoutH)
    _GDIPlus_GraphicsDrawStringEx($hGraphics, $sText, $hFont, $tLayout, $g_hStringFormat, $hBrush)
    _GDIPlus_BrushDispose($hBrush)
EndFunc

; Texte centre horizontalement dans [$iX, $iX + $iW] : GDI+ centre lui-meme le
; trace (format typographique), plus juste qu'un calcul sur la largeur mesuree.
Func RenderOutGameUi_DrawTextCentered($hGraphics, $sText, $iX, $iY, $iW, $iH, $iSize, $iColor, $bBold = False)
    If $g_hFontFamily = 0 Or $sText = "" Then
        Return
    EndIf
    Local $hFont = Render_GetStyledFont($iSize, $bBold)
    If $hFont = 0 Then
        Return
    EndIf
    Local $hBrush = Render_CreateSolidBrush($iColor)
    Local $tLayout = _GDIPlus_RectFCreate($iX, $iY, $iW, $iH)
    _GDIPlus_GraphicsDrawStringEx($hGraphics, $sText, $hFont, $tLayout, Render_GetCenteredTypoStringFormat(), $hBrush)
    _GDIPlus_BrushDispose($hBrush)
EndFunc

; Texte d'une ligne aligne a droite sur $iRightX, jamais coupe.
Func RenderOutGameUi_DrawTextRight($hGraphics, $sText, $iRightX, $iY, $iSize, $iColor, $bBold = False, $iLayoutH = 24)
    Local $iTextWidth = RenderOutGameUi_MeasureTextWidth($hGraphics, $sText, $iSize, $bBold)
    RenderOutGameUi_DrawText($hGraphics, $sText, $iRightX - $iTextWidth, $iY, $iSize, $iColor, $bBold, _
            $iTextWidth + $OUT_UI_TEXT_LAYOUT_SLACK, $iLayoutH)
EndFunc

; Texte d'une ligne suivi d'un autre element (issue #1476) : jamais coupe, rend la
; largeur dessinee, a laquelle poser la suite.
Func RenderOutGameUi_DrawTextInline($hGraphics, $sText, $iX, $iY, $iSize, $iColor, $bBold = False, $iLayoutH = 24)
    Local $iTextWidth = RenderOutGameUi_MeasureTextWidth($hGraphics, $sText, $iSize, $bBold)
    RenderOutGameUi_DrawText($hGraphics, $sText, $iX, $iY, $iSize, $iColor, $bBold, $iTextWidth + $OUT_UI_TEXT_LAYOUT_SLACK, $iLayoutH)
    Return $iTextWidth
EndFunc

; Texte d'une ligne dans une largeur bornee (issue #1476) : police reduite puis texte
; abrege s'il deborde de $iMaxW. La ligne de base reste a sa place. Rend la largeur
; dessinee.
Func RenderOutGameUi_DrawTextFit($hGraphics, $sText, $iX, $iY, $iSize, $iColor, $bBold, $iMaxW, $iLayoutH = 24)
    Local $iFitSize = TextFitRules_GetSize(RenderOutGameUi_MeasureTextWidth, $hGraphics, $sText, $iSize, $bBold, $iMaxW)
    $sText = TextFitRules_Abridge(RenderOutGameUi_MeasureTextWidth, $hGraphics, $sText, $iFitSize, $bBold, $iMaxW)
    Return RenderOutGameUi_DrawTextInline($hGraphics, $sText, $iX, $iY + Int(($iSize - $iFitSize) * $OUT_UI_TEXT_FIT_DROP + 0.5), _
            $iFitSize, $iColor, $bBold, $iLayoutH)
EndFunc

Func RenderOutGameUi_ClearTextWidths()
    Local $mEmpty[]
    $g_mOutUiTextWidths = $mEmpty
EndFunc

Func RenderOutGameUi_MeasureTextWidth($hGraphics, $sText, $iSize, $bBold = False)
    If $g_hFontFamily = 0 Or $sText = "" Then
        Return 0
    EndIf
    Local $sKey = Int($iSize) & "|" & BitAND(Int($bBold), 3) & "|" & $sText
    If MapExists($g_mOutUiTextWidths, $sKey) Then Return $g_mOutUiTextWidths[$sKey]
    Local $hFont = Render_GetStyledFont($iSize, $bBold)
    If $hFont = 0 Then
        Return 0
    EndIf
    Local $fW = 0, $fH = 0
    If Not Render_MeasureStringWH($hGraphics, $sText, $hFont, $g_hStringFormat, 1000, 100, $fW, $fH) Then
        Return 0
    EndIf
    If UBound($g_mOutUiTextWidths) >= $OUT_UI_TEXT_WIDTHS_MAX Then RenderOutGameUi_ClearTextWidths()
    Local $iTextWidth = Int($fW + 0.5)
    $g_mOutUiTextWidths[$sKey] = $iTextWidth
    Return $iTextWidth
EndFunc

Func RenderOutGameUi_MeasureTextHeight($hGraphics, $sText, $iSize, $bBold = False)
    If $g_hFontFamily = 0 Or $sText = "" Then
        Return 0
    EndIf
    Local $hFont = Render_GetStyledFont($iSize, $bBold)
    If $hFont = 0 Then
        Return 0
    EndIf
    Local $fW = 0, $fH = 0
    If Not Render_MeasureStringWH($hGraphics, $sText, $hFont, $g_hStringFormat, 1000, 100, $fW, $fH) Then
        Return 0
    EndIf
    Return Int($fH + 0.5)
EndFunc
