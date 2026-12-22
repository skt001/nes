; ============================================================
; state_title.s - タイトル状態 (STAR VECTOR)
; ============================================================

.include "constants.inc"
.include "ram.inc"

.import ppu_rendering_off, ppu_rendering_on, clear_nametable
.import ppu_wait_vblank_start, ppu_oam_dma, ppu_set_bg_color
.import draw_string
.import build_oam
.import sound_play_bgm, sound_play_sfx
.import sfx_hit_desc
.import sfx_power_desc
.import bgm_title_desc
.import common_init, common_close
.import state_game_enter, state_game_loop
.import rng_init
.import state_config_enter, state_config_loop

.export state_title_enter
.export state_title_loop

.segment "RODATA"

str_t_stars1: .byte ".   *      .      +    .     *", 0
str_t_stars2: .byte "  +     .     *      .    +   ", 0
str_t_line:   .byte "========================", 0
str_t_logo1:  .byte "S T A R   V E C T O R", 0
str_t_sub:    .byte "ASCII VERTICAL SHOOTER", 0
str_t_hi:     .byte "HI-SCORE ", 0
str_t_start:  .byte "START GAME", 0
str_t_cfg:    .byte "CONFIG", 0
str_t_ctrl1:  .byte "DPAD : MOVE    A : FIRE", 0
str_t_ctrl2:  .byte "B:BOMB  ST:GO  SEL:MENU", 0
str_t_blank:  .byte "           ", 0

.segment "CODE"

; タイトル画面の装飾属性を設定 ($23C0..$23FF)
; 破壊: A, X
.proc title_set_attrs
    lda PPUSTATUS
    lda #>(BG_NT_ADDR + $03C0)
    sta PPUADDR
    lda #<(BG_NT_ADDR + $03C0)
    sta PPUADDR
    ldx #0
@loop:
    cpx #8                  ; 行0..3: 白(BG0)
    bcc @bg0
    cpx #16                 ; 行4..7: 上半分白・下半分シアン(BG2: 上の===線)
    bcc @bg02
    cpx #24                 ; 行8..11: シアン(BG2: STAR VECTOR + 下の===線)
    bcc @bg2
    cpx #32                 ; 行12..15: オレンジ(BG3: サブ・HI-SCORE)
    bcc @bg3
    jmp @bg0                ; 行16..29: 白(BG0: PRESS START・操作説明)
@bg0:
    lda #$00
    jmp @put
@bg02:
    lda #$A0
    jmp @put
@bg2:
    lda #$AA
    jmp @put
@bg3:
    lda #$FF
@put:
    sta PPUDATA
    inx
    cpx #64
    bne @loop
    rts
.endproc

; ハイスコア文字列を描画 (描画OFF時)
; 破壊: A, X, Y
.proc draw_hiscore_line
    lda #<str_t_hi
    sta ptr0
    lda #>str_t_hi
    sta ptr0+1
    lda #>(BG_NT_ADDR + 15*32 + 8)
    ldy #<(BG_NT_ADDR + 15*32 + 8)
    jsr draw_string

    ldx #0
@d:
    lda hiscore_bcd,x
    clc
    adc #'0'
    sta PPUDATA
    inx
    cpx #6
    bne @d
    rts
.endproc

; 破壊: A, X, Y
.proc state_title_enter
    lda #STATE_TITLE
    sta game_state
    lda #0
    sta flash_timer
    sta boss_active
    sta hud_dirty
    sta boss_hud_dirty
    sta title_menu_sel

    jsr ppu_rendering_off
    lda #$0F
    jsr ppu_set_bg_color
    lda #>BG_NT_ADDR
    jsr clear_nametable
    jsr title_set_attrs
    jsr title_bgm_play

    ; 星飾り
    lda #<str_t_stars1
    sta ptr0
    lda #>str_t_stars1
    sta ptr0+1
    lda #>(BG_NT_ADDR + 3*32 + 1)
    ldy #<(BG_NT_ADDR + 3*32 + 1)
    jsr draw_string

    lda #<str_t_stars2
    sta ptr0
    lda #>str_t_stars2
    sta ptr0+1
    lda #>(BG_NT_ADDR + 22*32 + 1)
    ldy #<(BG_NT_ADDR + 22*32 + 1)
    jsr draw_string

    ; ロゴ & 罫線
    lda #<str_t_line
    sta ptr0
    lda #>str_t_line
    sta ptr0+1
    lda #>(BG_NT_ADDR + 7*32 + 4)
    ldy #<(BG_NT_ADDR + 7*32 + 4)
    jsr draw_string

    lda #<str_t_logo1
    sta ptr0
    lda #>str_t_logo1
    sta ptr0+1
    lda #>(BG_NT_ADDR + 9*32 + 5)
    ldy #<(BG_NT_ADDR + 9*32 + 5)
    jsr draw_string

    lda #<str_t_line
    sta ptr0
    lda #>str_t_line
    sta ptr0+1
    lda #>(BG_NT_ADDR + 11*32 + 4)
    ldy #<(BG_NT_ADDR + 11*32 + 4)
    jsr draw_string

    lda #<str_t_sub
    sta ptr0
    lda #>str_t_sub
    sta ptr0+1
    lda #>(BG_NT_ADDR + 13*32 + 5)
    ldy #<(BG_NT_ADDR + 13*32 + 5)
    jsr draw_string

    jsr draw_hiscore_line

    lda #<str_t_start
    sta ptr0
    lda #>str_t_start
    sta ptr0+1
    lda #>(BG_NT_ADDR + 18*32 + 11)
    ldy #<(BG_NT_ADDR + 18*32 + 11)
    jsr draw_string

    lda #<str_t_cfg
    sta ptr0
    lda #>str_t_cfg
    sta ptr0+1
    lda #>(BG_NT_ADDR + 20*32 + 13)
    ldy #<(BG_NT_ADDR + 20*32 + 13)
    jsr draw_string

    lda #<str_t_ctrl1
    sta ptr0
    lda #>str_t_ctrl1
    sta ptr0+1
    lda #>(BG_NT_ADDR + 25*32 + 4)
    ldy #<(BG_NT_ADDR + 25*32 + 4)
    jsr draw_string

    lda #<str_t_ctrl2
    sta ptr0
    lda #>str_t_ctrl2
    sta ptr0+1
    lda #>(BG_NT_ADDR + 27*32 + 4)
    ldy #<(BG_NT_ADDR + 27*32 + 4)
    jsr draw_string

    jsr build_oam
    jsr ppu_wait_vblank_start
    jsr ppu_oam_dma
    jsr ppu_rendering_on
    rts
.endproc

; 破壊: A, Y
.proc title_bgm_play
    lda #<bgm_title_desc
    ldy #>bgm_title_desc
    jsr sound_play_bgm
    rts
.endproc

; 破壊: A, X, Y
.proc state_title_loop
@frame:
    jsr common_init

    ; UP / DOWN / SELECT で START GAME <-> CONFIG 切替
    lda pad1_pressed
    and #(BTN_UP | BTN_DOWN | BTN_SELECT)
    beq @chkConfirm
    lda title_menu_sel
    eor #1
    sta title_menu_sel
    lda #<sfx_hit_desc
    ldy #>sfx_hit_desc
    jsr sound_play_sfx
    jmp @draw

@chkConfirm:
    lda pad1_pressed
    and #(BTN_START | BTN_A)
    beq @draw
    lda title_menu_sel
    bne @goConfig
    lda frame_counter       ; 開始タイミングで乱数を初期化
    jsr rng_init
    jsr state_game_enter
    jsr common_close
    jmp state_game_loop

@goConfig:
    lda #<sfx_power_desc
    ldy #>sfx_power_desc
    jsr sound_play_sfx
    jsr state_config_enter
    jsr common_close
    jmp state_config_loop

@draw:
    jsr build_oam
    jsr common_close
    jmp @frame
.endproc
