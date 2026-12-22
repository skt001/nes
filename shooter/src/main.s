; ============================================================
; main.s - 起動処理とタイトル状態への入口
; ============================================================

.include "constants.inc"
.include "ram.inc"

.import load_palettes
.import build_oam
.import sound_init
.import rng_init
.import score_init_all
.import state_title_enter, state_title_loop

.export main

.segment "CODE"

.proc main
    jsr load_palettes
    jsr sound_init
    lda frame_counter
    jsr rng_init
    jsr score_init_all

    lda #START_LIVES
    sta config_lives
    lda #START_BOMBS
    sta config_bombs

    lda #STATE_TITLE
    sta game_state

    jsr build_oam

    lda #SYNC_FLAGS_INIT
    sta sync_flags

    lda #PPUCTRL_NMI_ON
    sta PPUCTRL

    jsr state_title_enter
    jmp state_title_loop
.endproc
