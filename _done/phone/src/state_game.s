; ============================================================
; state_game.s - 電話画面
; 十字キーでキーパッドのカーソルを動かし、AでDTMFを鳴らして
; 番号欄へ追加、Bで1桁消去、STARTで発信、SELECTでタイトルへ。
; 発信中は呼出音(400Hzを20Hzで振幅変調、1秒ON/2秒OFF x3) ->
; ガチャ(ノイズ短音) -> 話中音(400Hz、0.5秒ON/0.5秒OFF x4)。
; BGMは電話画面では止める。
; ============================================================

.include "constants.inc"
.include "ram.inc"

.import ppu_rendering_off, ppu_rendering_on, clear_nametable
.import ppu_wait_vblank_start, ppu_oam_dma
.import draw_string
.import build_oam
.import sound_stop_bgm, sound_stop_sfx, sound_play_dtmf, sound_stop_dtmf
.import noise_play
.import common_init, common_close
.import state_title_enter, state_title_loop
.import vram_queue_put, vram_queue_clear

.export state_game_enter
.export state_game_loop
.export state_game_redraw

; 400Hz: timer = 1789773/(16*400)-1 = 279 ($0117)
TONE400_LO = $17
TONE400_HI = $01
TONE_CTRL = SND_DUTY_50 | SND_FLAG_HALT | SND_FLAG_CVOL

.segment "RODATA"

str_phone:    .byte "PHONE", 0
str_keys1:    .byte "[1] [2] [3]", 0
str_keys2:    .byte "[4] [5] [6]", 0
str_keys3:    .byte "[7] [8] [9]", 0
str_keys4:    .byte "[*] [0] [#]", 0
str_help1:    .byte "A DIAL  B ERASE", 0
str_help2:    .byte "START CALL  SEL TITLE", 0
str_dial:     .byte "DIAL        ", 0
str_calling:  .byte "CALLING...  ", 0
str_conn:     .byte "CONNECTED   ", 0
str_busy:     .byte "BUSY        ", 0
str_name:     .byte "PHONE", 0
key_tbl:      .byte "123456789*0#"
ring_vol_tbl: .byte 15, 0, 7

.segment "CODE"

; ptr0の文字列を A=行, Y=列 へ描く(描画OFF前提)
.proc draw_at
    sta vram_queue_calc_row
    sty vram_queue_calc_col
    lda vram_queue_calc_row
    lsr a
    lsr a
    lsr a
    clc
    adc #>BG_NT_ADDR
    pha
    lda vram_queue_calc_row
    and #7
    asl a
    asl a
    asl a
    asl a
    asl a
    clc
    adc vram_queue_calc_col
    tay
    pla
    jsr draw_string
    rts
.endproc

.macro DRAW_STR str, row, col
    lda #<str
    sta ptr0
    lda #>str
    sta ptr0+1
    lda #row
    ldy #col
    jsr draw_at
.endmacro

.proc state_game_redraw
    lda #>BG_NT_ADDR
    jsr clear_nametable
    DRAW_STR str_phone, 2, 14
    DRAW_STR str_keys1, 10, 10
    DRAW_STR str_keys2, 13, 10
    DRAW_STR str_keys3, 16, 10
    DRAW_STR str_keys4, 19, 10
    DRAW_STR str_help1, 28, 2
    DRAW_STR str_help2, 29, 2
    rts
.endproc

.proc state_game_enter
    lda #STATE_GAME
    sta game_state
    jsr sound_stop_bgm
    jsr sound_stop_sfx
    jsr sound_stop_dtmf
    lda #0
    sta phone_len
    sta phone_col
    sta phone_row
    sta call_phase
    lda #<str_name
    sta dtmf_desc
    lda #>str_name
    sta dtmf_desc+1
    lda #<dtmf_buf
    sta dtmf_desc+2
    lda #>dtmf_buf
    sta dtmf_desc+3
    lda #0
    sta dtmf_buf+1

    jsr ppu_rendering_off
    jsr vram_queue_clear
    jsr state_game_redraw
    jsr update_cursor
    jsr build_oam
    jsr ppu_wait_vblank_start
    jsr ppu_oam_dma
    jsr ppu_rendering_on
    jsr draw_number
    lda #<str_dial
    sta ptr0
    lda #>str_dial
    sta ptr0+1
    jsr draw_status
    rts
.endproc

.proc update_cursor
    lda phone_col
    asl a
    asl a
    asl a
    asl a
    asl a
    clc
    adc #72
    sta sample_x
    lda phone_row
    asl a
    asl a
    asl a
    sta sample_y
    lda phone_row
    asl a
    asl a
    asl a
    asl a
    clc
    adc sample_y
    clc
    adc #79
    sta sample_y
    rts
.endproc

; A=タイル, X=列, Y=行 をVRAMキューへ積む
.proc queue_tile_at
    sta vram_queue_put_tile
    stx vram_queue_calc_col
    sty vram_queue_calc_row
    tya
    lsr a
    lsr a
    lsr a
    clc
    adc #>BG_NT_ADDR
    sta vram_queue_put_hi
    lda vram_queue_calc_row
    and #7
    asl a
    asl a
    asl a
    asl a
    asl a
    clc
    adc vram_queue_calc_col
    sta vram_queue_put_lo
    jsr vram_queue_put
    rts
.endproc

; 番号欄(行5、列10から11桁)。空きは '_'
.proc draw_number
    ldx #0
@loop:
    cpx phone_len
    bcs @blank
    lda phone_number,x
    jmp @put
@blank:
    lda #'_'
@put:
    pha
    txa
    clc
    adc #10
    tax
    pla
    ldy #5
    jsr queue_tile_at
    lda vram_queue_calc_col
    sec
    sbc #9
    tax
    cpx #11
    bne @loop
    rts
.endproc

; ptr0の12文字を状態表示(行7、列10)へ書く
.proc draw_status
    ldy #0
@loop:
    lda (ptr0),y
    beq @done
    pha
    tya
    clc
    adc #10
    tax
    pla
    ldy #7
    jsr queue_tile_at
    lda vram_queue_calc_col
    sec
    sbc #9
    tay
    cpy #12
    bne @loop
@done:
    rts
.endproc

.macro SET_STATUS str
    lda #<str
    sta ptr0
    lda #>str
    sta ptr0+1
    jsr draw_status
.endmacro

.proc tone400_start
    lda #TONE400_LO
    sta SND1_LO
    lda #TONE400_HI
    sta SND1_HI
    rts
.endproc

.proc tone_mute
    lda #TONE_CTRL
    sta SND1_CTRL
    rts
.endproc

.proc call_start
    jsr sound_stop_bgm
    jsr sound_stop_sfx
    jsr sound_stop_dtmf
    lda #3
    sta call_count
    lda #1
    sta call_phase
    lda #60
    sta call_timer
    jsr tone400_start
    SET_STATUS str_calling
    rts
.endproc

.proc call_end
    jsr tone_mute
    lda #0
    sta call_phase
    SET_STATUS str_dial
    rts
.endproc

.proc call_update
    lda call_phase
    bne @go
    rts
@go:
    cmp #1
    bne @notRingOn
    lda call_timer
@mod:
    cmp #3
    bcc @vol
    sec
    sbc #3
    jmp @mod
@vol:
    tax
    lda ring_vol_tbl,x
    ora #TONE_CTRL
    sta SND1_CTRL
    jmp @tick
@notRingOn:
    cmp #4
    bne @tick
    lda #(TONE_CTRL | 12)
    sta SND1_CTRL
@tick:
    dec call_timer
    beq @phaseEnd
    rts
@phaseEnd:
    lda call_phase
    cmp #1
    beq @ringOff
    cmp #2
    beq @ringNext
    cmp #3
    beq @busyOn
    cmp #4
    beq @busyOff
    dec call_count
    beq @finish
    jmp @busyOnSet
@ringOff:
    jsr tone_mute
    lda #2
    sta call_phase
    lda #120
    sta call_timer
    rts
@ringNext:
    dec call_count
    beq @gacha
    lda #1
    sta call_phase
    lda #60
    sta call_timer
    jsr tone400_start
    rts
@gacha:
    lda #NOISE_HIT
    jsr noise_play
    lda #3
    sta call_phase
    lda #15
    sta call_timer
    SET_STATUS str_conn
    rts
@busyOn:
    lda #4
    sta call_count
@busyOnSet:
    lda #4
    sta call_phase
    lda #30
    sta call_timer
    jsr tone400_start
    SET_STATUS str_busy
    rts
@busyOff:
    jsr tone_mute
    lda #5
    sta call_phase
    lda #30
    sta call_timer
    rts
@finish:
    jsr call_end
@done:
    rts
.endproc

.proc state_game_loop
@frame:
    jsr common_init

    lda pad1_pressed
    and #BTN_SELECT
    beq @chkCall
    jsr tone_mute
    jsr state_title_enter
    jsr common_close
    jmp state_title_loop

@chkCall:
    lda call_phase
    bne @inCall
    jmp @dial
@inCall:
    lda pad1_pressed
    and #(BTN_B | BTN_START)
    beq @calling
    jsr call_end
    jmp @draw
@calling:
    jsr call_update
    jmp @draw

@dial:
    lda pad1_pressed
    and #BTN_UP
    beq @chkDown
    lda phone_row
    beq @chkDown
    dec phone_row
@chkDown:
    lda pad1_pressed
    and #BTN_DOWN
    beq @chkLeft
    lda phone_row
    cmp #3
    beq @chkLeft
    inc phone_row
@chkLeft:
    lda pad1_pressed
    and #BTN_LEFT
    beq @chkRight
    lda phone_col
    beq @chkRight
    dec phone_col
@chkRight:
    lda pad1_pressed
    and #BTN_RIGHT
    beq @chkA
    lda phone_col
    cmp #2
    beq @chkA
    inc phone_col
@chkA:
    lda pad1_pressed
    and #BTN_A
    beq @chkB
    lda phone_row
    asl a
    clc
    adc phone_row
    clc
    adc phone_col
    tax
    lda key_tbl,x
    sta dtmf_buf
    ldx phone_len
    cpx #11
    bcs @play
    sta phone_number,x
    inc phone_len
    jsr draw_number
@play:
    lda #<dtmf_desc
    ldy #>dtmf_desc
    jsr sound_play_dtmf
@chkB:
    lda pad1_pressed
    and #BTN_B
    beq @chkStart
    lda phone_len
    beq @chkStart
    dec phone_len
    jsr draw_number
@chkStart:
    lda pad1_pressed
    and #BTN_START
    beq @draw
    lda phone_len
    bne @doCall
    jmp @draw
@doCall:
    jsr call_start
@draw:
    jsr update_cursor
    jsr build_oam
    jsr common_close
    jmp @frame
.endproc
