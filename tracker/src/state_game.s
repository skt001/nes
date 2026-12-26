; ============================================================
; state_game.s - トラッカー編集画面
; 鍵盤の上をカーソル移動し、Aで文字を下の列に置く、Bで削除。
; SELECTでチャンネル切り替え、STARTで再生/停止。
; 演奏中は左右キーでテンポを変更する。
; ============================================================

.include "constants.inc"
.include "ram.inc"

.import ppu_rendering_off, ppu_rendering_on, clear_nametable, ppu_write_attr_table
.import draw_string
.import common_init
.import build_oam, common_close
.import vram_queue_clear, vram_queue_put
.import period_lo, period_hi
.import sound_stop_bgm, sound_stop_sfx, sound_play_sfx
.import sfx_ch_desc, sfx_del_desc

.export state_game_enter
.export state_game_loop
.export state_game_redraw

.segment "RODATA"
str_title:  .byte "TRACKER", 0
str_ch:     .byte "CH:", 0
str_tempo:  .byte "TEMPO:", 0
str_frames: .byte "F/NOTE", 0
str_black:  .byte " # #  # # #  # #  # # # ", 0
str_white:  .byte "CcDdEFfGgAaBCcDdEFfGgAaB", 0
str_oct0:   .byte "C3", 0
str_oct1:   .byte "C5", 0
str_oct2:   .byte "C7", 0
str_hr:     .byte "----------------------------", 0
str_ctrl:   .byte "R <>", 0
str_legend: .byte "R:REST <:PREV >:NEXT", 0
str_pat1a:  .byte "1A", 0
str_pat1b:  .byte "1B", 0
str_pat2a:  .byte "2A", 0
str_pat2b:  .byte "2B", 0
str_help1:  .byte "LR:KEY   A:PUT   B:DEL", 0
str_help2:  .byte "SEL:CH   START:PLAY/STOP", 0
str_help3:  .byte "PLAY: LR=TEMPO  B=STOP", 0
str_ch1:    .byte "PULSE1", 0
str_ch2:    .byte "PULSE2", 0

; 画面の色分け(属性テーブル)。パレットは ppu.s の palette_data。
; 属性は2x2タイル単位なので、同じ2行ずつの組には同じ色が付く。
;   タイル行 0-1   題名(BG1、列0-11のみ。LAGはBG0白)
;   タイル行 2-3   チャンネル表示(ch_attr_tbl)
;   タイル行 4-11  鍵盤(BG1、列4-27) / オクターブ標示(BG0白、列1-2)
;   タイル行 12-13 操作列 R <>(BG1、列4-7) / 凡例(BG0白、列9-28)
;   タイル行 14-15 区切り線(BG0白)
;   タイル行 16-19 チャンネル1ラベル(1A/1B)と譜面(BG2 オレンジ)
;   タイル行 20-23 チャンネル2ラベル(2A/2B)と譜面(BG3 グリーン)
;   上記以外は白(BG0)

game_attr_table:
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行0-3 (添字0-2はチャンネル別。ch_attr_tbl)
    .byte $00,$55,$55,$55,$55,$55,$55,$00   ; 行4-7  鍵盤
    .byte $00,$55,$55,$55,$55,$55,$55,$00   ; 行8-11 鍵盤
    .byte $00,$05,$00,$00,$00,$00,$00,$00   ; 行12-15 操作列(上半分)・凡例(白)・区切り線(下半分)
    .byte $AA,$AA,$AA,$AA,$AA,$AA,$AA,$00   ; 行16-19 チャンネル1ラベル+譜面
    .byte $FF,$FF,$FF,$FF,$FF,$FF,$FF,$00   ; 行20-23 チャンネル2ラベル+譜面
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行24-27
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行28-31

; 属性テーブル先頭3byte(タイル列0-11・行0-3)。上半分は題名のBG1、
; 下半分(チャンネル表示 CH:PULSEn)は編集チャンネルの色。チャンネル別に3byteずつ。
ch_attr_tbl:
    .byte $A5,$A5,$A5   ; チャンネル1(BG2)
    .byte $F5,$F5,$F5   ; チャンネル2(BG3)

.segment "CODE"

; draw_at - ptr0文字列を A=row, Y=col に書く。破壊: A, X, Y
.proc draw_at
    sta trk_draw_row
    tya
    sta trk_draw_col
    lda trk_draw_row
    and #7
    asl a
    asl a
    asl a
    asl a
    asl a
    clc
    adc trk_draw_col
    tay
    lda trk_draw_row
    lsr a
    lsr a
    lsr a
    clc
    adc #>BG_NT_ADDR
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

; seq_ptr - 現在チャンネルの列先頭を ptr0 へ。破壊: A
.proc seq_ptr
    lda trk_ch
    beq @ch0
    lda #48
    jmp @add
@ch0:
    lda #0
@add:
    clc
    adc #<trk_seq
    sta ptr0
    lda #>trk_seq
    adc #0
    sta ptr0+1
    rts
.endproc

; cell_char - A=値 (32=休符) を表示文字へ。そのまま返す。破壊: なし
.proc cell_char
    rts
.endproc

.proc state_game_enter
    lda #STATE_GAME
    sta game_state
    jsr sound_stop_bgm      ; タイトル確認SFX(Pulse2)は切らずに鳴らし切る
    lda #0
    sta trk_ch
    sta trk_play
    sta trk_repeat_lr
    sta trk_preview
    sta trk_step
    lda #12
    sta trk_key
    lda #30
    sta trk_tempo
    lda #0
    sta trk_prev_step
    lda #0
    sta trk_repeat_a
    ldx #95
@seqInit:
    lda #32
    sta trk_seq,x
    dex
    bpl @seqInit
    jsr draw_all
    rts
.endproc

state_game_redraw:
.proc draw_all
    jsr ppu_rendering_off
    lda #>BG_NT_ADDR
    jsr clear_nametable
    jsr vram_queue_clear
    lda #<game_attr_table
    sta ptr0
    lda #>game_attr_table
    sta ptr0+1
    jsr ppu_write_attr_table
    DRAW_STR str_title,  0,  2
    DRAW_STR str_ch,     2,  2
    DRAW_STR str_tempo,  2, 14
    DRAW_STR str_frames, 2, 24
    DRAW_STR str_black,  4,  4
    DRAW_STR str_oct0,   5,  1
    DRAW_STR str_white,  5,  4
    DRAW_STR str_black,  7,  4
    DRAW_STR str_oct1,   8,  1
    DRAW_STR str_white,  8,  4
    DRAW_STR str_black, 10,  4
    DRAW_STR str_oct2,  11,  1
    DRAW_STR str_white, 11,  4
    DRAW_STR str_ctrl,  13,  4
    DRAW_STR str_legend,13,  9
    DRAW_STR str_hr,    15,  2
    DRAW_STR str_pat1a, 17,  1
    DRAW_STR str_pat1b, 19,  1
    DRAW_STR str_pat2a, 21,  1
    DRAW_STR str_pat2b, 23,  1
    DRAW_STR str_help1, 26,  5
    DRAW_STR str_help2, 27,  4
    DRAW_STR str_help3, 28,  5
    jsr draw_dynamic
    jsr ppu_rendering_on
    rts
.endproc

; ch_attr_base - 編集チャンネルの ch_attr_tbl 内の先頭位置を Y へ。破壊: A, Y
.proc ch_attr_base
    lda trk_ch
    asl a
    clc
    adc trk_ch
    tay
    rts
.endproc

; draw_ch_attr - 編集チャンネルの色の属性byte3つを直接書く (描画OFF中)。破壊: A, X, Y
.proc draw_ch_attr
    jsr ch_attr_base
    lda PPUSTATUS
    lda #>BG_ATTR_ADDR
    sta PPUADDR
    lda #<BG_ATTR_ADDR
    sta PPUADDR
    ldx #3
@loop:
    lda ch_attr_tbl,y
    sta PPUDATA
    iny
    dex
    bne @loop
    rts
.endproc

; queue_ch_attr - 編集チャンネルの色の属性byte3つをキューへ。破壊: A, X, Y
.proc queue_ch_attr
    jsr ch_attr_base
    lda #>BG_ATTR_ADDR
    sta vram_queue_put_hi
    lda #<BG_ATTR_ADDR
    sta vram_queue_put_lo
@loop:
    lda ch_attr_tbl,y
    sta vram_queue_put_tile
    jsr vram_queue_put      ; Yは壊さない
    iny
    inc vram_queue_put_lo
    lda vram_queue_put_lo
    cmp #<(BG_ATTR_ADDR + 3)
    bcc @loop
    rts
.endproc

; draw_dynamic - チャンネル名と色、テンポ、列、カーソルを書く (描画OFF中)。破壊: A, X, Y
.proc draw_dynamic
    jsr draw_ch_attr
    lda trk_ch
    cmp #1
    beq @ch2
    DRAW_STR str_ch1, 2, 5
    jmp @tempo
@ch2:
    DRAW_STR str_ch2, 2, 5
    jmp @tempo
@tempo:
    jsr tempo_digits
    lda PPUSTATUS
    lda #>(BG_NT_ADDR + 2*32 + 20)
    sta PPUADDR
    lda #<(BG_NT_ADDR + 2*32 + 20)
    sta PPUADDR
    lda trk_digit_h
    bne @hDigit
    lda #' '
    jmp @hWrite
@hDigit:
    clc
    adc #'0'
@hWrite:
    sta PPUDATA
    lda trk_digit_h
    bne @tDigit
    lda trk_digit_t
    bne @tDigit
    lda #' '
    jmp @tWrite
@tDigit:
    lda trk_digit_t
    clc
    adc #'0'
@tWrite:
    sta PPUDATA
    lda trk_digit_o
    clc
    adc #'0'
    sta PPUDATA
@seq:
    lda #0
    sta trk_draw_row
@rowLoop:
    lda trk_draw_row
    asl a
    asl a
    asl a
    sta trk_seq_tmp
    lda trk_draw_row
    asl a
    asl a
    asl a
    asl a
    clc
    adc trk_seq_tmp
    clc
    adc #<trk_seq
    sta ptr0
    lda #>trk_seq
    adc #0
    sta ptr0+1
    lda PPUSTATUS
    lda trk_draw_row
    asl a
    clc
    adc #17
    sta trk_seq_tmp
    and #7
    asl a
    asl a
    asl a
    asl a
    asl a
    clc
    adc #4
    sta trk_seq_tmp
    lda trk_draw_row
    asl a
    clc
    adc #17
    lsr a
    lsr a
    lsr a
    clc
    adc #>BG_NT_ADDR
    sta PPUADDR
    lda trk_seq_tmp
    sta PPUADDR
    ldy #0
@seqLoop:
    lda (ptr0),y
    sty trk_seq_y
    jsr cell_char
    sta PPUDATA
    ldy trk_seq_y
    iny
    cpy #24
    bcc @seqLoop
    inc trk_draw_row
    lda trk_draw_row
    cmp #4
    bcc @rowLoop
    rts
.endproc


; queue_tile - A=tile, X=row, Y=col をキューへ。破壊: A, X, Y
.proc queue_tile
    sta vram_queue_put_tile
    txa
    and #7
    asl a
    asl a
    asl a
    asl a
    asl a
    sta trk_draw_row
    tya
    clc
    adc trk_draw_row
    sta vram_queue_put_lo
    txa
    lsr a
    lsr a
    lsr a
    clc
    adc #>BG_NT_ADDR
    sta vram_queue_put_hi
    jsr vram_queue_put
    rts
.endproc


; tempo_digits - trk_tempoを3桁に分解。破壊: A, X
.proc tempo_digits
    lda trk_tempo
    ldx #0
@hundreds:
    cmp #100
    bcc @hDone
    sec
    sbc #100
    inx
    jmp @hundreds
@hDone:
    stx trk_digit_h
    ldx #0
@tens:
    cmp #10
    bcc @tDone
    sec
    sbc #10
    inx
    jmp @tens
@tDone:
    stx trk_digit_t
    sta trk_digit_o
    rts
.endproc


; step_pos - A=ステップから X=行 Y=列。破壊: A, X, Y
.proc step_pos
    cmp #24
    bcc @front
    sec
    sbc #24
    clc
    adc #4
    tay
    lda trk_ch
    asl a
    asl a
    clc
    adc #19
    tax
    rts
@front:
    clc
    adc #4
    tay
    lda trk_ch
    asl a
    asl a
    clc
    adc #17
    tax
    rts
.endproc

; refresh_queue - 変わったセルだけキューで更新。破壊: A, X, Y
.proc refresh_queue
    ldx #2
    ldy #10
    lda trk_ch
    clc
    adc #'1'
    jsr queue_tile
    ; 列の現在セル
    jsr seq_ptr
    ldy trk_prev_step
    lda (ptr0),y
    jsr cell_char
    sta trk_cell_tile
    lda trk_prev_step
    jsr step_pos
    lda trk_cell_tile
    jsr queue_tile
    jsr seq_ptr
    ldy trk_step
    lda (ptr0),y
    jsr cell_char
    sta trk_cell_tile
    lda trk_step
    jsr step_pos
    lda trk_cell_tile
    jsr queue_tile
    jsr tempo_digits
    lda trk_digit_h
    bne @hDigit
    lda #' '
    jmp @hQueue
@hDigit:
    clc
    adc #'0'
@hQueue:
    ldx #2
    ldy #20
    jsr queue_tile
    lda trk_digit_h
    bne @tDigit
    lda trk_digit_t
    bne @tDigit
    lda #' '
    jmp @tQueue
@tDigit:
    lda trk_digit_t
    clc
    adc #'0'
@tQueue:
    ldx #2
    ldy #21
    jsr queue_tile
    lda trk_digit_o
    clc
    adc #'0'
    ldx #2
    ldy #22
    jsr queue_tile
    lda trk_step
    sta trk_prev_step
@tempoDone:
    rts
.endproc

; play_note - 現在チャンネルで trk_key の音を鳴らす。破壊: A, X
.proc play_note
    lda trk_key
    clc
    adc #48
    tax
    lda trk_ch
    bne @ch2
    lda #SND_CTRL_BGM1
    sta SND1_CTRL
    lda period_lo,x
    sta SND1_LO
    lda period_hi,x
    sta SND1_HI
    rts
@ch2:
    jsr sound_stop_sfx
    lda #SND_CTRL_BGM2
    sta SND2_CTRL
    lda period_lo,x
    sta SND2_LO
    lda period_hi,x
    sta SND2_HI
    rts
.endproc

; play_step - X=ステップの全チャンネルを鳴らす。破壊: A, X, Y
.proc play_step
    lda trk_seq,x
    cmp #33
    bcc @mute1
    tay
    lda #SND_CTRL_BGM1
    sta SND1_CTRL
    lda period_lo,y
    sta SND1_LO
    lda period_hi,y
    sta SND1_HI
    jmp @ch2
@mute1:
    lda #SND1_CTRL_MUTE
    sta SND1_CTRL
@ch2:
    lda trk_seq+48,x
    cmp #33
    bcc @mute2
    tay
    lda #SND_CTRL_BGM2
    sta SND2_CTRL
    lda period_lo,y
    sta SND2_LO
    lda period_hi,y
    sta SND2_HI
    jmp @done
@mute2:
    lda #SND2_CTRL_MUTE
    sta SND2_CTRL
@done:
    rts
.endproc

.proc state_game_loop
@loop:
    jsr common_init
    jsr build_oam
    lda pad1
    and #BTN_A
    bne @aHeld
    lda trk_preview
    beq @aHeld
    lda #0
    sta trk_preview
    lda trk_play
    bne @aHeld
    lda #SND1_CTRL_MUTE
    sta SND1_CTRL
    lda #SND2_CTRL_MUTE
    sta SND2_CTRL
@aHeld:
    lda trk_play
    beq @input
    dec trk_tick
    bne @input
    lda trk_tempo
    sta trk_tick
    ldx trk_step
    jsr play_step
    inc trk_step
    lda trk_step
    cmp #48
    bcc @stepOk1
    lda #0
@stepOk1:
    sta trk_step
    jsr refresh_queue
@input:
    lda pad1_pressed
    and #BTN_SELECT
    beq @notSelect
    inc trk_ch
    lda trk_ch
    cmp #2
    bcc @chOk
    lda #0
    sta trk_ch
@chOk:
    lda trk_play
    bne @chNoSfx
    lda #<sfx_ch_desc
    ldy #>sfx_ch_desc
    jsr sound_play_sfx
@chNoSfx:
    jsr refresh_queue
    jsr queue_ch_attr
    jmp @close
@notSelect:
    lda pad1_pressed
    and #BTN_START
    beq @notStart
    lda #0
    sta trk_step
    sta trk_prev_step
    lda trk_play
    eor #1
    sta trk_play
    bne @playOn
    lda #SND1_CTRL_MUTE
    sta SND1_CTRL
    lda #SND2_CTRL_MUTE
    sta SND2_CTRL
    jmp @playSetTick
@playOn:
    jsr sound_stop_sfx
@playSetTick:
    lda #1
    sta trk_tick
    jmp @close
@notStart:
    lda trk_play
    beq @editInput
    lda pad1_pressed
    and #BTN_B
    bne @playStop
    jmp @playTempo
@playStop:
    lda #0
    sta trk_play
    lda #SND1_CTRL_MUTE
    sta SND1_CTRL
    lda #SND2_CTRL_MUTE
    sta SND2_CTRL
    jmp @close
@editInput:
    lda pad1
    and #(BTN_LEFT|BTN_RIGHT)
    bne @lrHeld
    lda #0
    sta trk_repeat_lr
    jmp @lrCheck
@lrHeld:
    lda pad1_pressed
    and #(BTN_LEFT|BTN_RIGHT)
    bne @lrPressed
    dec trk_repeat_lr
    bne @lrCheck
    lda #8
    sta trk_repeat_lr
    lda pad1
    and #BTN_LEFT
    bne @moveLeft
    jmp @moveRight
@lrPressed:
    lda #16
    sta trk_repeat_lr
@lrCheck:
    lda pad1_pressed
    and #BTN_LEFT
    beq @notLeft
@moveLeft:
    lda trk_key
    bne @notClose0
    lda #74
    sta trk_key
    jsr refresh_queue
    jmp @close
@notClose0:
    dec trk_key
    jsr refresh_queue
    jmp @close
@notLeft:
    lda pad1_pressed
    and #BTN_RIGHT
    beq @notRight
@moveRight:
    lda trk_key
    cmp #74
    bcc @keyOk
    lda #0
    sta trk_key
    jsr refresh_queue
    jmp @close
@keyOk:
    inc trk_key
    jsr refresh_queue
    jmp @close
@notRight:
    lda pad1
    and #BTN_A
    bne @aHeld2
    lda #0
    sta trk_repeat_a
    jmp @aCheck
@aHeld2:
    lda pad1_pressed
    and #BTN_A
    bne @aPressed2
    dec trk_repeat_a
    bne @aCheck
    lda #8
    sta trk_repeat_a
    jmp @aDo
@aPressed2:
    lda #16
    sta trk_repeat_a
@aCheck:
    lda pad1_pressed
    and #BTN_A
    beq @notA
@aDo:
    lda trk_key
    cmp #72
    beq @restPut
    cmp #73
    beq @stepBack
    cmp #74
    beq @stepFwd
    jsr seq_ptr
    ldy trk_step
    lda trk_key
    clc
    adc #48
    sta (ptr0),y
    lda #1
    sta trk_preview
    jsr play_note
    jmp @putDone
@restPut:
    jsr seq_ptr
    ldy trk_step
    lda #32
    sta (ptr0),y
    jmp @putDone
@stepBack:
    lda trk_step
    beq @closeJmp3
    dec trk_step
    jsr refresh_queue
    jmp @close
@stepFwd:
    lda trk_step
    cmp #47
    bcs @closeJmp3
    inc trk_step
    jsr refresh_queue
    jmp @close
@closeJmp3:
    jmp @close
@putDone:
    lda trk_step
    cmp #47
    bcs @putStay
    inc trk_step
@putStay:
    jsr refresh_queue
    jmp @close
@notA:
    lda pad1
    and #BTN_B
    bne @bHeld
    lda #0
    sta trk_repeat_b
    jmp @bCheck
@bHeld:
    lda pad1_pressed
    and #BTN_B
    bne @bPressed
    dec trk_repeat_b
    bne @bCheck
    lda #8
    sta trk_repeat_b
    jmp @bDo
@bPressed:
    lda #16
    sta trk_repeat_b
@bCheck:
    lda pad1_pressed
    and #BTN_B
    bne @bDo
    jmp @close
@bDo:
    jsr seq_ptr
    ldy trk_step
    lda (ptr0),y
    cmp #33
    bcs @clearCell
    ; 値が無ければバックスペース: 1つ戻って消す
    lda trk_step
    beq @closeJmp2
    dec trk_step
    ldy trk_step
@clearCell:
    lda #32
    sta (ptr0),y
    lda #<sfx_del_desc
    ldy #>sfx_del_desc
    jsr sound_play_sfx
    jsr refresh_queue
    jmp @close
@closeJmp2:
    jmp @close
@playTempo:
    lda pad1
    and #(BTN_LEFT|BTN_RIGHT)
    bne @tHeld
    lda #0
    sta trk_repeat_lr
    jmp @tCheck
@tHeld:
    lda pad1_pressed
    and #(BTN_LEFT|BTN_RIGHT)
    bne @tPressed
    dec trk_repeat_lr
    bne @tCheck
    lda #8
    sta trk_repeat_lr
    lda pad1
    and #BTN_LEFT
    bne @tempoLeft
    jmp @tempoRight
@tPressed:
    lda #16
    sta trk_repeat_lr
@tCheck:
    lda pad1_pressed
    and #BTN_LEFT
    beq @notTempoL
@tempoLeft:
    lda trk_tempo
    cmp #255
    bcs @closeJmp
    inc trk_tempo
    jmp @tempoChanged
@notTempoL:
    lda pad1_pressed
    and #BTN_RIGHT
    beq @closeJmp
@tempoRight:
    lda trk_tempo
    cmp #2
    bcc @closeJmp
    dec trk_tempo
@tempoChanged:
    jsr refresh_queue
    jmp @close
@closeJmp:
    jmp @close
@close:
    jsr common_close
    jmp @loop
.endproc
