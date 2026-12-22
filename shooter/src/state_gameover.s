; ============================================================
; state_gameover.s - ゲームオーバー状態
; ============================================================

.include "constants.inc"
.include "ram.inc"

.import ppu_rendering_off, ppu_rendering_on, clear_nametable
.import ppu_wait_vblank_start, ppu_oam_dma, ppu_set_bg_color
.import draw_string
.import build_oam
.import sound_play_bgm
.import bgm_go_desc
.import common_init, common_close
.import state_game_enter, state_game_loop
.import state_title_enter, state_title_loop

.export state_gameover_enter
.export state_gameover_loop

.segment "RODATA"
str_go_title: .byte "G A M E   O V E R", 0
str_go_score: .byte "SCORE    ", 0
str_go_hi:    .byte "HI-SCORE ", 0
str_go_stage: .byte "STAGE    ", 0
str_go_new:   .byte "** NEW RECORD **", 0
str_go_cmd1:  .byte "START  : RETRY", 0
str_go_cmd2:  .byte "SELECT : TITLE", 0

.segment "CODE"

; 破壊: A, X, Y
.proc state_gameover_enter
    lda #STATE_GAMEOVER
    sta game_state
    lda #0
    sta boss_active
    sta flash_timer
    lda #30
    sta go_wait

    jsr ppu_rendering_off
    lda #$0F
    jsr ppu_set_bg_color
    lda #>BG_NT_ADDR
    jsr clear_nametable

    ; 属性: 上段ロゴ赤/オレンジ(BG3), 他白(BG0)
    lda PPUSTATUS
    lda #>(BG_NT_ADDR + $03C0)
    sta PPUADDR
    lda #<(BG_NT_ADDR + $03C0)
    sta PPUADDR
    ldx #0
@attr:
    cpx #16
    bcc @a0
    cpx #24
    bcc @a3
    lda #$00
    jmp @aput
@a0:
    lda #$00
    jmp @aput
@a3:
    lda #$FF
@aput:
    sta PPUDATA
    inx
    cpx #64
    bne @attr

    ; GAME OVER BGM (単発ジングル)
    lda #<bgm_go_desc
    ldy #>bgm_go_desc
    jsr sound_play_bgm

    lda #<str_go_title
    sta ptr0
    lda #>str_go_title
    sta ptr0+1
    lda #>(BG_NT_ADDR + 8*32 + 7)
    ldy #<(BG_NT_ADDR + 8*32 + 7)
    jsr draw_string

    ; SCORE
    lda #<str_go_score
    sta ptr0
    lda #>str_go_score
    sta ptr0+1
    lda #>(BG_NT_ADDR + 12*32 + 8)
    ldy #<(BG_NT_ADDR + 12*32 + 8)
    jsr draw_string
    ldx #0
@sc:
    lda score_bcd,x
    clc
    adc #'0'
    sta PPUDATA
    inx
    cpx #6
    bne @sc

    ; HI-SCORE
    lda #<str_go_hi
    sta ptr0
    lda #>str_go_hi
    sta ptr0+1
    lda #>(BG_NT_ADDR + 14*32 + 8)
    ldy #<(BG_NT_ADDR + 14*32 + 8)
    jsr draw_string
    ldx #0
@hi:
    lda hiscore_bcd,x
    clc
    adc #'0'
    sta PPUDATA
    inx
    cpx #6
    bne @hi

    ; STAGE
    lda #<str_go_stage
    sta ptr0
    lda #>str_go_stage
    sta ptr0+1
    lda #>(BG_NT_ADDR + 16*32 + 8)
    ldy #<(BG_NT_ADDR + 16*32 + 8)
    jsr draw_string
    lda stage_disp
    cmp #10
    bcc @st1
    sbc #10
    clc
    adc #'A'
    jmp @stOut
@st1:
    clc
    adc #'0'
@stOut:
    sta PPUDATA

    ; NEW RECORD!
    lda new_record
    beq @cmds
    lda #<str_go_new
    sta ptr0
    lda #>str_go_new
    sta ptr0+1
    lda #>(BG_NT_ADDR + 18*32 + 8)
    ldy #<(BG_NT_ADDR + 18*32 + 8)
    jsr draw_string

@cmds:
    lda #<str_go_cmd1
    sta ptr0
    lda #>str_go_cmd1
    sta ptr0+1
    lda #>(BG_NT_ADDR + 22*32 + 9)
    ldy #<(BG_NT_ADDR + 22*32 + 9)
    jsr draw_string

    lda #<str_go_cmd2
    sta ptr0
    lda #>str_go_cmd2
    sta ptr0+1
    lda #>(BG_NT_ADDR + 24*32 + 9)
    ldy #<(BG_NT_ADDR + 24*32 + 9)
    jsr draw_string

    jsr build_oam
    jsr ppu_wait_vblank_start
    jsr ppu_oam_dma
    jsr ppu_rendering_on
    rts
.endproc

; 破壊: A, X, Y
.proc state_gameover_loop
@frame:
    jsr common_init
    jsr build_oam

    lda go_wait
    beq @input
    dec go_wait
    jmp @done

@input:
    lda pad1_pressed
    and #BTN_START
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
