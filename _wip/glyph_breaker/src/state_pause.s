; ============================================================
; state_pause.s - ポーズ状態
; ============================================================

.include "constants.inc"
.include "ram.inc"
.include "text.inc"

.import ppu_rendering_off, ppu_rendering_on
.import ppu_wait_vblank_start, ppu_oam_dma
.import draw_string
.import build_oam
.import common_init, common_close
.import state_game_redraw, state_game_loop
.import state_title_enter, state_title_loop
.import vram_queue_clear

.export state_pause_enter
.export state_pause_loop

.segment "RODATA"

str_pause_top:
    .byte "+------------+", 0

str_pause_mid1:
    .byte "|   PAUSED   |", 0

str_pause_mid2:
    .byte "| START PLAY |", 0

str_pause_mid3:
    .byte "| SEL  TITLE |", 0

str_pause_bot:
    .byte "+------------+", 0

.segment "CODE"

; 破壊: A, X, Y
.proc state_pause_enter
    lda #STATE_PAUSE
    sta game_state

    jsr ppu_rendering_off
    jsr vram_queue_clear

    DRAW_STR str_pause_top, 13, 9
    DRAW_STR str_pause_mid1, 14, 9
    DRAW_STR str_pause_mid2, 15, 9
    DRAW_STR str_pause_mid3, 16, 9
    DRAW_STR str_pause_bot, 17, 9

    jsr build_oam
    jsr ppu_wait_vblank_start
    jsr ppu_oam_dma
    jsr ppu_rendering_on
    rts
.endproc

; 破壊: A, X, Y (戻らない)
.proc state_pause_loop
@frame:
    jsr common_init

    lda pad1_pressed
    and #BTN_START
    beq @chkSel
    lda #STATE_GAME
    sta game_state
    jsr ppu_rendering_off
    jsr vram_queue_clear
    jsr state_game_redraw
    jsr build_oam
    jsr ppu_wait_vblank_start
    jsr ppu_oam_dma
    jsr ppu_rendering_on
    jsr common_close
    jmp state_game_loop

@chkSel:
    lda pad1_pressed
    and #BTN_SELECT
    beq @done
    jsr state_title_enter
    jsr common_close
    jmp state_title_loop

@done:
    jsr common_close
    jmp @frame
.endproc
