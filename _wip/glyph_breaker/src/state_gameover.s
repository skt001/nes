; ============================================================
; state_gameover.s - ゲームオーバー状態
; ============================================================

.include "constants.inc"
.include "ram.inc"
.include "text.inc"

.import ppu_rendering_off, ppu_rendering_on, clear_nametable
.import ppu_wait_vblank_start, ppu_oam_dma
.import draw_string
.import num_dec5, num_dec3
.import build_oam
.import sound_stop_bgm
.import common_init, common_close
.import state_title_enter, state_title_loop
.import state_game_enter, state_game_loop
.import vram_queue_clear

.export state_gameover_enter
.export state_gameover_loop

.segment "RODATA"

str_go_title:
    .byte "GAME OVER", 0

str_go_score:
    .byte "SCORE  ", 0

str_go_hi:
    .byte "HI     ", 0

str_go_stage:
    .byte "STAGE  ", 0

str_go_retry:
    .byte "START  PLAY AGAIN", 0

str_go_back:
    .byte "SELECT TITLE", 0

.segment "CODE"

; 破壊: A, X, Y
.proc state_gameover_enter
    lda #STATE_GAMEOVER
    sta game_state

    jsr sound_stop_bgm

    jsr ppu_rendering_off
    jsr vram_queue_clear
    lda #>BG_NT_ADDR
    jsr clear_nametable

    DRAW_STR str_go_title, 9, 11

    DRAW_STR str_go_score, 13, 10
    lda score_lo
    ldy score_hi
    jsr num_dec5
    lda #<num_buf
    sta ptr0
    lda #>num_buf
    sta ptr0+1
    lda #>(BG_NT_ADDR + 13*32 + 17)
    ldy #<(BG_NT_ADDR + 13*32 + 17)
    jsr draw_string

    DRAW_STR str_go_hi, 15, 10
    lda hiscore_lo
    ldy hiscore_hi
    jsr num_dec5
    lda #<num_buf
    sta ptr0
    lda #>num_buf
    sta ptr0+1
    lda #>(BG_NT_ADDR + 15*32 + 17)
    ldy #<(BG_NT_ADDR + 15*32 + 17)
    jsr draw_string

    DRAW_STR str_go_stage, 17, 10
    lda stage_num
    jsr num_dec3
    lda #<(num_buf+1)
    sta ptr0
    lda #>(num_buf+1)
    sta ptr0+1
    lda #>(BG_NT_ADDR + 17*32 + 17)
    ldy #<(BG_NT_ADDR + 17*32 + 17)
    jsr draw_string

    DRAW_STR str_go_retry, 21, 7
    DRAW_STR str_go_back, 23, 10

    jsr build_oam
    jsr ppu_wait_vblank_start
    jsr ppu_oam_dma
    jsr ppu_rendering_on
    rts
.endproc

; 破壊: A, X, Y (戻らない)
.proc state_gameover_loop
@frame:
    jsr common_init

    lda pad1_pressed
    and #(BTN_START | BTN_A)
    beq @chkSel
    jsr state_game_enter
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
