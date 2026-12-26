; ============================================================
; state_title.s - タイトル状態 (TRACKER)
; ============================================================

.include "constants.inc"
.include "ram.inc"

.import ppu_rendering_off, ppu_rendering_on, clear_nametable, ppu_write_attr_table
.import ppu_wait_vblank_start, ppu_oam_dma
.import draw_string
.import build_oam
.import sound_play_bgm, sound_play_sfx
.import title_bgm_desc, sfx_start_desc
.import common_init, common_close
.import state_game_enter, state_game_loop

.export state_title_enter
.export state_title_loop

.segment "RODATA"

str_rule:   .byte "========================", 0
str_title1: .byte "T R A C K E R", 0
str_sub:    .byte "KEYBOARD TRACKER", 0
str_feat:   .byte "2CH PULSE SEQUENCER", 0
str_press:  .byte "PRESS START", 0
str_ctrl1:  .byte "LR:KEY   A:PUT   B:DEL", 0
str_ctrl2:  .byte "SEL:CH   START:PLAY/STOP", 0

; タイトル画面の属性テーブル (2x2タイル境界整列)
;   行4-5:   罫線(BG1 シアン)
;   行6-7:   TRACKER(BG1 シアン)
;   行8-9:   罫線(BG1 シアン)
;   行10-11: KEYBOARD TRACKER(BG0 白)
;   行12-13: 2CH PULSE SEQUENCER(BG3 グリーン)
;   行16-17: PRESS START(BG2 オレンジ)
;   行22-25: 操作説明(BG0 白)
title_attr_table:
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行0-3
    .byte $00,$55,$55,$55,$55,$55,$55,$00   ; 行4-7
    .byte $00,$05,$05,$05,$05,$05,$05,$00   ; 行8-11
    .byte $00,$0F,$0F,$0F,$0F,$0F,$0F,$00   ; 行12-15
    .byte $00,$00,$0A,$0A,$0A,$0A,$00,$00   ; 行16-19
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行20-23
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

    T_DRAW str_rule,    4,  4
    T_DRAW str_title1,  6,  9
    T_DRAW str_rule,    8,  4
    T_DRAW str_sub,    10,  8
    T_DRAW str_feat,   12,  6
    T_DRAW str_press,  16, 10
    T_DRAW str_ctrl1,  22,  5
    T_DRAW str_ctrl2,  24,  4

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
    jsr state_game_enter
    jsr common_close
    jmp state_game_loop
@done:
    jsr common_close
    jmp @frame
.endproc
