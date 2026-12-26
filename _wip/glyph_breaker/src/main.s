; ============================================================
; main.s - 起動処理
; ============================================================

.include "constants.inc"
.include "ram.inc"

.import load_palettes
.import build_oam
.import sound_init
.import rng_init
.import state_title_enter, state_title_loop

.export main

.segment "CODE"

; 破壊: A, X, Y (戻らない)
.proc main
    jsr load_palettes
    jsr sound_init
    lda #0
    sta hiscore_lo
    sta hiscore_hi
    jsr rng_init

    lda #STATE_TITLE
    sta game_state

    jsr build_oam

    lda #SYNC_FLAGS_INIT
    sta sync_flags

    jsr state_title_enter
    jmp state_title_loop
.endproc
