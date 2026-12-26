; ============================================================
; state_clear.s - ステージクリア状態
; ============================================================

.include "constants.inc"
.include "ram.inc"
.include "text.inc"

.import ppu_rendering_off, ppu_rendering_on, clear_nametable
.import ppu_wait_vblank_start, ppu_oam_dma
.import draw_string
.import num_dec5
.import build_oam
.import common_init, common_close
.import state_game_next_stage, state_game_loop
.import vram_queue_clear

.export state_clear_enter
.export state_clear_loop

.segment "RODATA"

str_clr_title:
    .byte "STAGE CLEAR!", 0

str_clr_bonus:
    .byte "CLEAR BONUS +500", 0

str_clr_score:
    .byte "SCORE ", 0

str_clr_next:
    .byte "PRESS START", 0

.segment "CODE"

; 破壊: A, X, Y
.proc state_clear_enter
    lda #STATE_STAGE_CLEAR
    sta game_state
    lda #150
    sta state_timer

    jsr ppu_rendering_off
    jsr vram_queue_clear
    lda #>BG_NT_ADDR
    jsr clear_nametable

    DRAW_STR str_clr_title, 10, 10
    DRAW_STR str_clr_bonus, 13, 8
    DRAW_STR str_clr_score, 16, 10
    lda score_lo
    ldy score_hi
    jsr num_dec5
    lda #<num_buf
    sta ptr0
    lda #>num_buf
    sta ptr0+1
    lda #>(BG_NT_ADDR + 16*32 + 16)
    ldy #<(BG_NT_ADDR + 16*32 + 16)
    jsr draw_string

    DRAW_STR str_clr_next, 20, 10

    jsr build_oam
    jsr ppu_wait_vblank_start
    jsr ppu_oam_dma
    jsr ppu_rendering_on
    rts
.endproc

; 破壊: A, X, Y (戻らない)
.proc state_clear_loop
@frame:
    jsr common_init

    lda pad1_pressed
    and #(BTN_START | BTN_A | BTN_B)
    bne @goNext

    lda state_timer
    beq @goNext
    dec state_timer
    jmp @done

@goNext:
    jsr state_game_next_stage
    jsr common_close
    jmp state_game_loop

@done:
    jsr common_close
    jmp @frame
.endproc
