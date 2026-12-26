; ============================================================
; state_title.s - タイトル状態 (BLACKJACK)
; ============================================================

.include "constants.inc"
.include "ram.inc"

.import ppu_rendering_off, ppu_rendering_on, clear_nametable, ppu_write_attr_table
.import ppu_wait_vblank_start, ppu_oam_dma
.import rng_init
.import draw_string
.import build_oam
.import sound_play_bgm, sound_play_sfx
.import title_bgm_desc, sfx_start_desc
.import common_init, common_close
.import state_game_enter, state_game_loop

.export state_title_enter
.export state_title_loop

.segment "RODATA"

str_rule:     .byte "========================", 0
str_title1:   .byte "B L A C K J A C K", 0
str_sub:      .byte "CLASSIC CASINO 21", 0
str_card_top: .byte "+--++--+", 0
str_card_mid: .byte "|AS||KH|", 0
str_card_gap: .byte "|  ||  |", 0
str_info:     .byte "START 100   GOAL 200", 0
str_press:    .byte "PRESS START", 0
str_ctrl:     .byte "A:HIT  B:STAND  SEL:TITLE", 0

; タイトル画面の属性テーブル (2x2タイル境界に完全整列)
;   行4-5:  罫線(BG2 シアン)   行6-7:  BLACKJACK(BG3 ゴールド)
;   行8-9:  罫線(BG2 シアン)   行10-11: サブタイトル(BG0 白)
;   行12-17: 飾りカード 左AS(列12-15 BG0 白) / 右KH(列16-19 BG1 赤)
;   行18-19: START/GOAL(BG3 ゴールド)
;   行22-23: PRESS START(BG3 ゴールド)
;   行26-27: 操作説明(BG0 白)
title_attr_table:
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行0-3
    .byte $00,$FA,$FA,$FA,$FA,$FA,$FA,$00   ; 行4-7
    .byte $00,$0A,$0A,$0A,$0A,$0A,$0A,$00   ; 行8-11
    .byte $00,$00,$00,$00,$55,$00,$00,$00   ; 行12-15
    .byte $00,$F0,$F0,$F0,$F5,$F0,$F0,$00   ; 行16-19
    .byte $00,$00,$F0,$F0,$F0,$F0,$00,$00   ; 行20-23
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行24-27
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行28-31

.macro T_DRAW str, row, col
    lda #<str
    sta ptr0
    lda #>str
    sta ptr0+1
    lda #>(BG_NT_ADDR + row*32 + col)
    ldy #<(BG_NT_ADDR + row*32 + col)
    jsr draw_string
.endmacro

.segment "CODE"

; 破壊: A, X, Y
.proc state_title_enter
    lda #STATE_TITLE
    sta game_state

    jsr ppu_rendering_off
    lda #>BG_NT_ADDR
    jsr clear_nametable
    lda #<title_attr_table
    sta ptr0
    lda #>title_attr_table
    sta ptr0+1
    jsr ppu_write_attr_table
    jsr title_bgm_play

    T_DRAW str_rule,     4,  4
    T_DRAW str_title1,   6,  7
    T_DRAW str_rule,     8,  4
    T_DRAW str_sub,     10,  7
    T_DRAW str_card_top, 12, 12
    T_DRAW str_card_mid, 13, 12
    T_DRAW str_card_gap, 14, 12
    T_DRAW str_card_gap, 15, 12
    T_DRAW str_card_mid, 16, 12
    T_DRAW str_card_top, 17, 12
    T_DRAW str_info,    19,  6
    T_DRAW str_press,   22, 10
    T_DRAW str_ctrl,    26,  3

    jsr build_oam
    jsr ppu_wait_vblank_start
    jsr ppu_oam_dma
    jsr ppu_rendering_on
    rts
.endproc

; タイトルBGMを再生開始する。
; 破壊: A, Y
.proc title_bgm_play
    lda #<title_bgm_desc
    ldy #>title_bgm_desc
    jsr sound_play_bgm
    rts
.endproc

; 破壊: A, X, Y (遷移先のループへ制御を移すため戻らない)
.proc state_title_loop
@frame:
    jsr common_init
    jsr build_oam

    lda pad1_pressed
    and #(BTN_START | BTN_A)
    beq @done
    lda #<sfx_start_desc
    ldy #>sfx_start_desc
    jsr sound_play_sfx
    lda frame_counter       ; START押下タイミングで乱数を初期化
    jsr rng_init
    jsr state_game_enter
    jsr common_close
    jmp state_game_loop
@done:
    jsr common_close
    jmp @frame
.endproc
