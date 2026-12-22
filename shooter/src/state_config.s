; ============================================================
; state_config.s - コンフィグ画面 (初期残機・初期ボム設定)
; ============================================================

.include "constants.inc"
.include "ram.inc"

.import ppu_rendering_off, ppu_rendering_on, clear_nametable
.import ppu_wait_vblank_start, ppu_oam_dma, ppu_set_bg_color
.import draw_string
.import build_oam
.import sound_play_sfx
.import sfx_hit_desc
.import sfx_power_desc
.import common_init, common_close
.import state_title_enter, state_title_loop

.export state_config_enter
.export state_config_loop
.export config_update_vblank

.segment "RODATA"

str_cfg_line:   .byte "========================", 0
str_cfg_title:  .byte "C O N F I G", 0
str_cfg_lives:  .byte "LIVES       <   >", 0
str_cfg_bombs:  .byte "BOMBS       <   >", 0
str_cfg_exit:   .byte "BACK TO TITLE", 0
str_cfg_help1:  .byte "UP/DN : SELECT", 0
str_cfg_help2:  .byte "LT/RT : CHANGE", 0
str_cfg_help3:  .byte "ST/B  : BACK", 0

.segment "CODE"

; コンフィグ画面の属性を設定 ($23C0..$23FF)
; 破壊: A, X
.proc config_set_attrs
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
    cpx #24                 ; 行8..11: シアン(BG2: CONFIG + 下の===線)
    bcc @bg2
    jmp @bg0                ; 行12..29: 白(BG0)
@bg0:
    lda #$00
    jmp @put
@bg02:
    lda #$A0
    jmp @put
@bg2:
    lda #$AA
@put:
    sta PPUDATA
    inx
    cpx #64
    bne @loop
    rts
.endproc

; 残機・ボム設定値を1桁ずつVRAMへ書く (描画OFFまたはVBlank中に呼ぶこと)
; 破壊: A
.proc config_draw_values_raw
    ; LIVES digit: row 13, col 21
    lda PPUSTATUS
    lda #>(BG_NT_ADDR + 13*32 + 21)
    sta PPUADDR
    lda #<(BG_NT_ADDR + 13*32 + 21)
    sta PPUADDR
    lda config_lives
    clc
    adc #'0'
    sta PPUDATA

    ; BOMBS digit: row 15, col 21
    lda PPUSTATUS
    lda #>(BG_NT_ADDR + 15*32 + 21)
    sta PPUADDR
    lda #<(BG_NT_ADDR + 15*32 + 21)
    sta PPUADDR
    lda config_bombs
    clc
    adc #'0'
    sta PPUDATA
    rts
.endproc

; NMIから呼ぶ: cfg_dirty != 0 のときだけ設定値2桁を更新
; 破壊: A
.proc config_update_vblank
    lda cfg_dirty
    beq @done
    lda #0
    sta cfg_dirty
    jsr config_draw_values_raw
@done:
    rts
.endproc

; 破壊: A, Y
.proc cfg_play_tick
    lda #<sfx_hit_desc
    ldy #>sfx_hit_desc
    jsr sound_play_sfx
    rts
.endproc

; 破壊: A, Y
.proc cfg_play_ok
    lda #<sfx_power_desc
    ldy #>sfx_power_desc
    jsr sound_play_sfx
    rts
.endproc

; 破壊: A, X, Y
.proc state_config_enter
    lda #STATE_CONFIG
    sta game_state
    lda #0
    sta cfg_menu_sel
    sta cfg_dirty
    sta flash_timer
    sta boss_active

    jsr ppu_rendering_off
    lda #$0F
    jsr ppu_set_bg_color
    lda #>BG_NT_ADDR
    jsr clear_nametable
    jsr config_set_attrs

    ; 上罫線 (row 6, col 4)
    lda #<str_cfg_line
    sta ptr0
    lda #>str_cfg_line
    sta ptr0+1
    lda #>(BG_NT_ADDR + 6*32 + 4)
    ldy #<(BG_NT_ADDR + 6*32 + 4)
    jsr draw_string

    ; 見出し (row 8, col 10)
    lda #<str_cfg_title
    sta ptr0
    lda #>str_cfg_title
    sta ptr0+1
    lda #>(BG_NT_ADDR + 8*32 + 10)
    ldy #<(BG_NT_ADDR + 8*32 + 10)
    jsr draw_string

    ; 下罫線 (row 10, col 4)
    lda #<str_cfg_line
    sta ptr0
    lda #>str_cfg_line
    sta ptr0+1
    lda #>(BG_NT_ADDR + 10*32 + 4)
    ldy #<(BG_NT_ADDR + 10*32 + 4)
    jsr draw_string

    ; 項目
    lda #<str_cfg_lives
    sta ptr0
    lda #>str_cfg_lives
    sta ptr0+1
    lda #>(BG_NT_ADDR + 13*32 + 7)
    ldy #<(BG_NT_ADDR + 13*32 + 7)
    jsr draw_string

    lda #<str_cfg_bombs
    sta ptr0
    lda #>str_cfg_bombs
    sta ptr0+1
    lda #>(BG_NT_ADDR + 15*32 + 7)
    ldy #<(BG_NT_ADDR + 15*32 + 7)
    jsr draw_string

    lda #<str_cfg_exit
    sta ptr0
    lda #>str_cfg_exit
    sta ptr0+1
    lda #>(BG_NT_ADDR + 18*32 + 9)
    ldy #<(BG_NT_ADDR + 18*32 + 9)
    jsr draw_string

    ; 操作説明
    lda #<str_cfg_help1
    sta ptr0
    lda #>str_cfg_help1
    sta ptr0+1
    lda #>(BG_NT_ADDR + 23*32 + 6)
    ldy #<(BG_NT_ADDR + 23*32 + 6)
    jsr draw_string

    lda #<str_cfg_help2
    sta ptr0
    lda #>str_cfg_help2
    sta ptr0+1
    lda #>(BG_NT_ADDR + 25*32 + 6)
    ldy #<(BG_NT_ADDR + 25*32 + 6)
    jsr draw_string

    lda #<str_cfg_help3
    sta ptr0
    lda #>str_cfg_help3
    sta ptr0+1
    lda #>(BG_NT_ADDR + 27*32 + 6)
    ldy #<(BG_NT_ADDR + 27*32 + 6)
    jsr draw_string

    jsr config_draw_values_raw

    jsr build_oam
    jsr ppu_wait_vblank_start
    jsr ppu_oam_dma
    jsr ppu_rendering_on
    rts
.endproc

; 破壊: A, X, Y
.proc state_config_loop
@frame:
    jsr common_init

    ; B / SELECT は即座にタイトルへ戻る
    lda pad1_pressed
    and #(BTN_B | BTN_SELECT)
    bne @backToTitle

    ; START はどの行でもタイトルへ戻る
    lda pad1_pressed
    and #BTN_START
    bne @backToTitle

    ; A は EXIT 行でタイトルへ戻る
    lda pad1_pressed
    and #BTN_A
    beq @chkUp
    lda cfg_menu_sel
    cmp #2
    beq @backToTitle
    jmp @chkUp

@backToTitle:
    jsr cfg_play_ok
    jsr state_title_enter
    jsr common_close
    jmp state_title_loop

@chkUp:
    lda pad1_pressed
    and #BTN_UP
    beq @chkDown
    lda cfg_menu_sel
    bne @decSel
    lda #2
    sta cfg_menu_sel
    jmp @selMoved
@decSel:
    dec cfg_menu_sel
@selMoved:
    jsr cfg_play_tick
    jmp @draw

@chkDown:
    lda pad1_pressed
    and #BTN_DOWN
    beq @chkLeft
    lda cfg_menu_sel
    cmp #2
    bcc @incSel
    lda #0
    sta cfg_menu_sel
    jmp @selMoved
@incSel:
    inc cfg_menu_sel
    jmp @selMoved

@chkLeft:
    lda pad1_pressed
    and #BTN_LEFT
    beq @chkRight
    lda cfg_menu_sel
    beq @livesDec
    cmp #1
    beq @bombsDec
    jmp @draw
@livesDec:
    lda config_lives
    cmp #MIN_START_LIVES
    beq @draw
    dec config_lives
    jmp @valChanged
@bombsDec:
    lda config_bombs
    cmp #MIN_START_BOMBS
    beq @draw
    dec config_bombs
    jmp @valChanged

@chkRight:
    lda pad1_pressed
    and #BTN_RIGHT
    beq @draw
    lda cfg_menu_sel
    beq @livesInc
    cmp #1
    beq @bombsInc
    jmp @draw
@livesInc:
    lda config_lives
    cmp #MAX_START_LIVES
    bcs @draw
    inc config_lives
    jmp @valChanged
@bombsInc:
    lda config_bombs
    cmp #MAX_START_BOMBS
    bcs @draw
    inc config_bombs

@valChanged:
    lda #1
    sta cfg_dirty
    jsr cfg_play_tick

@draw:
    jsr build_oam
    jsr common_close
    jmp @frame
.endproc
