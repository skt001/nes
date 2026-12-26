; ============================================================
; state_title.s - タイトル状態
; ============================================================

.include "constants.inc"
.include "ram.inc"
.include "text.inc"

.import ppu_rendering_off, ppu_rendering_on, clear_nametable
.import ppu_wait_vblank_start, ppu_oam_dma, ppu_write_attr_table
.import title_attr_table
.import rng_init
.import draw_string
.import num_dec5
.import build_oam
.import sound_play_bgm
.import title_bgm_desc
.import common_init, common_close
.import state_game_enter, state_game_loop
.import vram_queue_clear, vram_queue_put

.export state_title_enter
.export state_title_loop

.segment "RODATA"

str_t_bar1:
    .byte "####  ====  []  ====  ####", 0

str_t_logo:
    .byte "G L Y P H   B R E A K E R", 0

str_t_sub:
    .byte "ASCII ARCADE BREAKOUT", 0

str_t_hi:
    .byte "HI ", 0

str_t_start:
    .byte "PRESS START", 0

str_t_blank:
    .byte "           ", 0

str_t_bricks:
    .byte "[] 1HP   == 2HP   ## 3HP", 0

str_t_items1:
    .byte "W WIDE  S SLOW  $ 500", 0

str_t_items2:
    .byte "L +1UP  A/B LAUNCH", 0

str_t_ctrl:
    .byte "LEFT/RIGHT MOVE  START PAUSE", 0

.segment "CODE"

; 破壊: A, X, Y
.proc state_title_enter
    lda #STATE_TITLE
    sta game_state

    jsr ppu_rendering_off
    jsr vram_queue_clear
    lda #>BG_NT_ADDR
    jsr clear_nametable

    lda #<title_attr_table
    sta ptr0
    lda #>title_attr_table
    sta ptr0+1
    jsr ppu_write_attr_table

    lda #<title_bgm_desc
    ldy #>title_bgm_desc
    jsr sound_play_bgm

    DRAW_STR str_t_bar1, 5, 3
    DRAW_STR str_t_logo, 8, 3
    DRAW_STR str_t_sub, 10, 5

    DRAW_STR str_t_hi, 13, 12
    lda hiscore_lo
    ldy hiscore_hi
    jsr num_dec5
    lda #<num_buf
    sta ptr0
    lda #>num_buf
    sta ptr0+1
    lda #>(BG_NT_ADDR + 13*32 + 15)
    ldy #<(BG_NT_ADDR + 13*32 + 15)
    jsr draw_string

    DRAW_STR str_t_start, 16, 10
    DRAW_STR str_t_bricks, 20, 4
    DRAW_STR str_t_items1, 22, 5
    DRAW_STR str_t_items2, 24, 7
    DRAW_STR str_t_ctrl, 27, 2

    jsr build_oam
    jsr ppu_wait_vblank_start
    jsr ppu_oam_dma
    jsr ppu_rendering_on
    rts
.endproc

; 破壊: A, X, Y (戻らない)
.proc state_title_loop
@frame:
    jsr common_init
    jsr build_oam

    ; PRESS START 点滅 (vram_queue経由で軽量更新)
    lda frame_counter
    and #$1F
    beq @blinkOn
    cmp #$14
    beq @blinkOff
    jmp @checkInput
@blinkOn:
    lda #0
    sta title_blink_idx
@onLoop:
    ldx title_blink_idx
    lda str_t_start,x
    beq @checkInput
    sta vram_queue_put_tile
    lda #>(BG_NT_ADDR + 16*32 + 10)
    sta vram_queue_put_hi
    txa
    clc
    adc #<(BG_NT_ADDR + 16*32 + 10)
    sta vram_queue_put_lo
    jsr vram_queue_put
    inc title_blink_idx
    jmp @onLoop
@blinkOff:
    lda #0
    sta title_blink_idx
@offLoop:
    ldx title_blink_idx
    lda str_t_blank,x
    beq @checkInput
    sta vram_queue_put_tile
    lda #>(BG_NT_ADDR + 16*32 + 10)
    sta vram_queue_put_hi
    txa
    clc
    adc #<(BG_NT_ADDR + 16*32 + 10)
    sta vram_queue_put_lo
    jsr vram_queue_put
    inc title_blink_idx
    jmp @offLoop

@checkInput:
    lda pad1_pressed
    and #(BTN_START | BTN_A)
    beq @done
    lda frame_counter
    jsr rng_init
    jsr state_game_enter
    jsr common_close
    jmp state_game_loop
@done:
    jsr common_close
    jmp @frame
.endproc
