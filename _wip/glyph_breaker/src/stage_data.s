; ============================================================
; stage_data.s - ステージ構成・属性テーブル・描画テーブル
;
; 各ステージは BRICK_ROWS(8) x BRICK_COLS(12) = 96byte。
;   0 = 空白, 1 = [] (1HP), 2 = == (2HP), 3 = ## (3HP)
; ============================================================

.include "constants.inc"

.export stage_ptr_lo, stage_ptr_hi
.export stage_name_lo, stage_name_hi
.export game_attr_table, title_attr_table
.export brick_row_off
.export brick_tile_left, brick_tile_right
.export brick_row_pts

.segment "RODATA"

; 行添字(0..7) -> bricks[]内オフセット (row * 12)
brick_row_off:
    .byte 0, 12, 24, 36, 48, 60, 72, 84

; ブロック耐久度(0..3)ごとの左右タイル文字
brick_tile_left:
    .byte ' ', '[', '=', '#'

brick_tile_right:
    .byte ' ', ']', '=', '#'

; 行ごとの破壊時基本スコア (上段ほど高得点)
brick_row_pts:
    .byte 40, 40, 30, 30, 20, 20, 10, 10

; ステージデータポインタ表
stage_ptr_lo:
    .byte <stage_0, <stage_1, <stage_2, <stage_3

stage_ptr_hi:
    .byte >stage_0, >stage_1, >stage_2, >stage_3

stage_name_lo:
    .byte <str_stg_0, <str_stg_1, <str_stg_2, <str_stg_3

stage_name_hi:
    .byte >str_stg_0, >str_stg_1, >str_stg_2, >str_stg_3

str_stg_0:
    .byte "STAGE: PYRAMID ", 0

str_stg_1:
    .byte "STAGE: FORTRESS", 0

str_stg_2:
    .byte "STAGE: CHECKER ", 0

str_stg_3:
    .byte "STAGE: MONOLITH", 0

; Stage 1: PYRAMID (46 bricks)
stage_0:
    .byte 0,0,0,0,0,2,2,0,0,0,0,0
    .byte 0,0,0,0,2,2,2,2,0,0,0,0
    .byte 0,0,0,1,2,1,1,2,1,0,0,0
    .byte 0,0,1,1,1,1,1,1,1,1,0,0
    .byte 0,1,1,1,1,1,1,1,1,1,1,0
    .byte 1,1,1,1,0,0,0,0,1,1,1,1
    .byte 1,1,0,1,1,0,0,1,1,0,1,1
    .byte 0,0,0,0,0,0,0,0,0,0,0,0

; Stage 2: FORTRESS (60 bricks)
stage_1:
    .byte 2,2,2,2,2,2,2,2,2,2,2,2
    .byte 2,0,0,0,0,0,0,0,0,0,0,2
    .byte 2,0,3,3,1,1,1,1,3,3,0,2
    .byte 2,0,3,2,2,2,2,2,2,3,0,2
    .byte 2,0,1,1,1,1,1,1,1,1,0,2
    .byte 2,0,0,0,1,0,0,1,0,0,0,2
    .byte 2,2,1,1,1,0,0,1,1,1,2,2
    .byte 0,0,0,0,0,0,0,0,0,0,0,0

; Stage 3: CHECKER (48 bricks)
stage_2:
    .byte 3,0,2,0,3,0,2,0,3,0,2,0
    .byte 0,2,0,3,0,2,0,3,0,2,0,3
    .byte 2,0,2,0,2,0,2,0,2,0,2,0
    .byte 0,2,0,2,0,2,0,2,0,2,0,2
    .byte 1,0,2,0,1,0,2,0,1,0,2,0
    .byte 0,2,0,1,0,2,0,1,0,2,0,1
    .byte 1,0,1,0,1,0,1,0,1,0,1,0
    .byte 0,1,0,1,0,1,0,1,0,1,0,1

; Stage 4: MONOLITH (54 bricks)
stage_3:
    .byte 0,0,3,0,0,0,0,0,0,3,0,0
    .byte 0,0,0,3,3,3,3,3,3,0,0,0
    .byte 0,0,2,2,2,2,2,2,2,2,0,0
    .byte 0,2,2,0,3,2,2,3,0,2,2,0
    .byte 1,2,2,2,2,2,2,2,2,2,2,1
    .byte 1,0,1,2,2,2,2,2,2,1,0,1
    .byte 1,0,1,0,0,0,0,0,0,1,0,1
    .byte 0,0,0,1,1,0,0,1,1,0,0,0

; ゲーム画面属性テーブル (64byte)
;   Rows 0..3: BG0 (白)
;   Rows 4..5 (Cols 4..27): BG1 (赤) / Rows 6..7 (Cols 4..27): BG2 (金) -> $A5
;   Rows 8..9 (Cols 4..27): BG3 (シアン) / Rows 10..11 (Cols 4..27): BG0 (白) -> $0F
;   Rows 12..29: BG0 (白)
game_attr_table:
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; rows 0..3
    .byte $00,$A5,$A5,$A5,$A5,$A5,$A5,$00   ; rows 4..7
    .byte $00,$0F,$0F,$0F,$0F,$0F,$0F,$00   ; rows 8..11
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; rows 12..15
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; rows 16..19
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; rows 20..23
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; rows 24..27
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; rows 28..29

; タイトル画面属性テーブル (64byte)
;   Rows 4..7 (ロゴ装飾): 赤/金 ($A5)
;   Rows 8..9 (GLYPH BREAKER本体): シアン ($0F)
;   Rows 12..15 (ブロック凡例): 各行色付き
title_attr_table:
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; rows 0..3
    .byte $00,$55,$55,$55,$55,$55,$55,$00   ; rows 4..7 (上=BG1赤, 下=BG1赤)
    .byte $00,$FA,$FA,$FA,$FA,$FA,$FA,$00   ; rows 8..11 (上=BG2金, 下=BG3シアン)
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; rows 12..15
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; rows 16..19
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; rows 20..23
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; rows 24..27
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; rows 28..29
