#include-once

; Version du jeu et mode release (issue #1090).
;
; Ce fichier versionne porte TOUJOURS les valeurs de developpement : le build de
; release (issue #1091) en ecrit sa propre copie, avec le numero de
; version et $GAME_IS_RELEASE = True, sans toucher a celui-ci. Pour essayer le
; mode release en local, passer $GAME_IS_RELEASE a True sans le commiter
; (tests\test_version.au3 le refuse).
;
; En release, les outils de developpement sont inaccessibles : raccourcis
; clavier de debug, editeurs, autopilote de mesure, FPS dans le titre.

Global Const $GAME_VERSION = "0.0.0-dev"
Global Const $GAME_IS_RELEASE = False
