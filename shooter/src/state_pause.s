; ============================================================
; state_pause.s - ポーズ状態
;   $2400 プレイフィールドと全スプライトを凍結表示したまま、
;   $2000 行0に "PAUSED ST:GO SEL:TITLE" を表示する。
; ============================================================

.include "constants.inc"
.include "ram.inc"

.import ppu_rendering_off, ppu_rendering_on
.import ppu_wait_vblank_start, ppu_oam_dma
.import hud_draw_pause_bar
.import scroll_split_wait
.import build_oam
.import common_init, common_close
.import state_game_redraw, state_game_loop
.import state_title_enter, state_title_loop

.export state_pause_enter
.export state_pause_loop

.segment "CODE"

; 破壊: A, X, Y
.proc state_pause_enter
    lda #STATE_PAUSE
    sta game_state

    jsr ppu_rendering_off
    jsr hud_draw_pause_bar
    jsr build_oam
    jsr ppu_wait_vblank_start
    jsr ppu_oam_dma
    jsr ppu_rendering_on
    rts
.endproc

; 破壊: A, X, Y
.proc state_pause_loop
@frame:
    jsr common_init
    jsr scroll_split_wait

    lda pad1_pressed
    and #BTN_START
    beq @chkSel
    lda #STATE_GAME
    sta game_state
    jsr ppu_rendering_off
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
