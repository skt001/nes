; ============================================================
; state_game.s - BLACKJACK ゲーム画面・進行ロジック
; ============================================================

.include "constants.inc"
.include "ram.inc"

.import noise_play
.import sound_play_bgm, sound_play_sfx
.import game_bgm_desc, win_bgm_desc, lose_bgm_desc
.import sfx_deal_desc, sfx_stand_desc, sfx_win_desc, sfx_lose_desc
.import sfx_push_desc, sfx_bj_desc
.import ppu_rendering_off, ppu_rendering_on, clear_nametable, ppu_write_attr_table
.import ppu_wait_vblank_start, ppu_oam_dma
.import draw_string, build_oam, common_init, common_close, rng_next, rng_init
.import state_title_enter, state_title_loop

.export state_game_enter, state_game_loop, state_game_redraw

.segment "RODATA"
str_dealer:      .byte "DEALER", 0
str_player:      .byte "PLAYER", 0
str_chips:       .byte "CHIPS", 0
str_goal:        .byte "GOAL 200", 0
str_help:        .byte "A:HIT  B:STAND  SEL:TITLE", 0
str_help_next:   .byte "A/B:NEXT   SEL:TITLE", 0
str_blackjack:   .byte "BLACKJACK!!", 0
str_rule:        .byte "========================", 0
str_ending_win:  .byte "YOU WIN THE TABLE", 0
str_ending_lose: .byte "THE TABLE WINS", 0
str_final_chips: .byte "FINAL CHIPS ", 0
str_press:       .byte "PRESS START", 0
str_end_ctrl:    .byte "SEL:TITLE", 0
str_win:         .byte "YOU WIN", 0
str_lose:        .byte "YOU LOSE", 0
str_push:        .byte "PUSH", 0
str_bust:        .byte "BUST", 0
rank_chars:      .byte "A23456789TJQK"
suit_chars:      .byte "SHDC"
card_cols:       .byte 4, 8, 12, 16, 20, 24, 24, 24, 24

; 勝利エンディングの属性テーブル (2x2境界整列)
ending_win_attr:
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行0-3
    .byte $00,$A0,$A0,$A0,$A0,$A0,$A0,$00   ; 行4-7  下=罫線(BG2)
    .byte $00,$F0,$F0,$F0,$F0,$F0,$F0,$00   ; 行8-11 下=見出し(BG3 ゴールド)
    .byte $00,$0A,$0A,$0A,$0A,$0A,$0A,$00   ; 行12-15 上=罫線(BG2)
    .byte $00,$00,$0F,$0F,$0F,$0F,$00,$00   ; 行16-19 上=FINAL CHIPS(BG3)
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行20-23
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行24-27
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行28-31

; 敗北エンディングの属性テーブル (2x2境界整列)
ending_lose_attr:
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行0-3
    .byte $00,$A0,$A0,$A0,$A0,$A0,$A0,$00   ; 行4-7  下=罫線(BG2)
    .byte $00,$50,$50,$50,$50,$50,$50,$00   ; 行8-11 下=見出し(BG1 赤)
    .byte $00,$0A,$0A,$0A,$0A,$0A,$0A,$00   ; 行12-15 上=罫線(BG2)
    .byte $00,$00,$0F,$0F,$0F,$0F,$00,$00   ; 行16-19 上=FINAL CHIPS(BG3)
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行20-23
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行24-27
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行28-31

.segment "CODE"

.macro DRAW_STR addr, row, col
    lda #<addr
    sta ptr0
    lda #>addr
    sta ptr0+1
    lda #>(BG_NT_ADDR + row*32 + col)
    ldy #<(BG_NT_ADDR + row*32 + col)
    jsr draw_string
.endmacro

; 破壊: A, X, Y
.proc draw_num2
    lda bj_card_row
    and #7
    asl a
    asl a
    asl a
    asl a
    asl a
    clc
    adc bj_card_col
    sta bj_addr_lo
    lda bj_card_row
    lsr a
    lsr a
    lsr a
    clc
    adc #>BG_NT_ADDR
    sta bj_addr_hi
    lda PPUSTATUS
    lda bj_addr_hi
    sta PPUADDR
    lda bj_addr_lo
    sta PPUADDR
    lda bj_num_value
    ldx #0
@div:
    cmp #10
    bcc @done
    sec
    sbc #10
    inx
    jmp @div
@done:
    sta bj_addr_hi
    txa
    clc
    adc #'0'
    sta PPUDATA
    lda bj_addr_hi
    clc
    adc #'0'
    sta PPUDATA
    rts
.endproc

; 破壊: A, X, Y
.proc draw_num3
    lda bj_card_row
    and #7
    asl a
    asl a
    asl a
    asl a
    asl a
    clc
    adc bj_card_col
    sta bj_addr_lo
    lda bj_card_row
    lsr a
    lsr a
    lsr a
    clc
    adc #>BG_NT_ADDR
    sta bj_addr_hi
    lda PPUSTATUS
    lda bj_addr_hi
    sta PPUADDR
    lda bj_addr_lo
    sta PPUADDR
    lda bj_num_value
    ldx #0
@div100:
    cmp #100
    bcc @hundreds
    sec
    sbc #100
    inx
    jmp @div100
@hundreds:
    sta bj_num_value
    txa
    clc
    adc #'0'
    sta PPUDATA
    lda bj_num_value
    ldx #0
@div10:
    cmp #10
    bcc @tens
    sec
    sbc #10
    inx
    jmp @div10
@tens:
    sta bj_addr_hi
    txa
    clc
    adc #'0'
    sta PPUDATA
    lda bj_addr_hi
    clc
    adc #'0'
    sta PPUDATA
    rts
.endproc

; 破壊: A, X, Y
.proc set_card_attr
    ; カードは4x6タイル・4列境界整列(col=4,8,12,16,20,24)
    ;   伏せ札: BG2(シアン=$AA)
    ;   赤スート(H/D): BG1(コーラルレッド=$55)
    ;   黒スート(S/C): BG0(白=$00)
    lda bj_hidden
    bne @hiddenAttr
    lda bj_card
    and #3
    cmp #1
    beq @red
    cmp #2
    beq @red
    lda #$00
    jmp @store
@hiddenAttr:
    lda #$AA
    jmp @store
@red:
    lda #$55
@store:
    sta bj_attr_value
    lda bj_card_row
    lsr a
    lsr a
    asl a
    asl a
    asl a
    sta bj_attr_index
    lda bj_card_col
    lsr a
    lsr a
    clc
    adc bj_attr_index
    tax
    lda bj_attr_value
    sta bj_attr,x
    sta bj_attr+8,x
    rts
.endproc

; 破壊: A, X, Y
.proc draw_card
    jsr set_card_attr
    ldx #0
@rows:
    stx bj_draw_row
    lda bj_card_row
    clc
    adc bj_draw_row
    sta bj_addr_hi
    and #7
    asl a
    asl a
    asl a
    asl a
    asl a
    clc
    adc bj_card_col
    sta bj_addr_lo
    lda bj_addr_hi
    lsr a
    lsr a
    lsr a
    clc
    adc #>BG_NT_ADDR
    sta bj_addr_hi
    lda PPUSTATUS
    lda bj_addr_hi
    sta PPUADDR
    lda bj_addr_lo
    sta PPUADDR
    ldx bj_draw_row
    cpx #0
    beq @border
    cpx #5
    beq @border
    lda #'|'
    sta PPUDATA
    cpx #1
    beq @face
    cpx #4
    beq @face
    lda #' '
    sta PPUDATA
    sta PPUDATA
    jmp @side
@face:
    lda bj_hidden
    bne @hidden
    lda bj_card
    lsr a
    lsr a
    tay
    lda rank_chars,y
    sta PPUDATA
    lda bj_card
    and #3
    tay
    lda suit_chars,y
    sta PPUDATA
    jmp @side
@hidden:
    lda #'?'
    sta PPUDATA
    sta PPUDATA
@side:
    lda #'|'
    sta PPUDATA
    jmp @next
@border:
    lda #'+'
    sta PPUDATA
    lda #'-'
    sta PPUDATA
    sta PPUDATA
    lda #'+'
    sta PPUDATA
@next:
    ldx bj_draw_row
    inx
    cpx #6
    beq @done
    jmp @rows
@done:
    rts
.endproc

; 破壊: A, X, Y
.proc hand_value
    lda #0
    sta bj_value
    sta bj_aces
    ldy #0
@loop:
    cpy bj_hand_count
    beq @aces
    lda (ptr0),y
    lsr a
    lsr a
    clc
    adc #1
    cmp #1
    beq @ace
    cmp #11
    bcc @add
    lda #10
    jmp @add
@ace:
    inc bj_aces
    lda #11
@add:
    clc
    adc bj_value
    sta bj_value
    iny
    jmp @loop
@aces:
    lda bj_value
    cmp #22
    bcc @done
    lda bj_aces
    beq @done
    dec bj_aces
    lda bj_value
    sec
    sbc #10
    sta bj_value
    jmp @aces
@done:
    rts
.endproc

; 破壊: A, X, Y
.proc calc_values
    lda #<bj_p_hand
    sta ptr0
    lda #>bj_p_hand
    sta ptr0+1
    lda bj_p_count
    sta bj_hand_count
    jsr hand_value
    lda bj_value
    sta bj_p_value
    lda #<bj_d_hand
    sta ptr0
    lda #>bj_d_hand
    sta ptr0+1
    lda bj_d_count
    sta bj_hand_count
    jsr hand_value
    lda bj_value
    sta bj_d_value
    rts
.endproc

; 破壊: A, X, Y
.proc deal_card
    ldx bj_deck_pos
    lda bj_deck,x
    sta bj_card
    inc bj_deck_pos
    lda bj_deal_who
    bne @dealer
    ldx bj_p_count
    lda bj_card
    sta bj_p_hand,x
    inc bj_p_count
    rts
@dealer:
    ldx bj_d_count
    lda bj_card
    sta bj_d_hand,x
    inc bj_d_count
    rts
.endproc

; 破壊: A, X, Y
.proc build_deck
    ldx #0
@init:
    txa
    sta bj_deck,x
    inx
    cpx #52
    bne @init
    ldx #51
@shuffle:
    stx bj_shuffle_i
@retry:
    jsr rng_next
    ldx bj_shuffle_i
    cpx #32
    bcs @mask63
    cpx #16
    bcs @mask31
    cpx #8
    bcs @mask15
    cpx #4
    bcs @mask7
    cpx #2
    bcs @mask3
    and #1
    jmp @check
@mask63:
    and #63
    jmp @check
@mask31:
    and #31
    jmp @check
@mask15:
    and #15
    jmp @check
@mask7:
    and #7
    jmp @check
@mask3:
    and #3
@check:
    cmp bj_shuffle_i
    bcc @accept
    beq @accept
    jmp @retry
@accept:
    sta bj_shuffle_j
@swap:
    ldx bj_shuffle_i
    ldy bj_shuffle_j
    lda bj_deck,x
    sta bj_shuffle_card
    lda bj_deck,y
    sta bj_deck,x
    lda bj_shuffle_card
    sta bj_deck,y
    ldx bj_shuffle_i
    dex
    bne @shuffle
    lda #0
    sta bj_deck_pos
    rts
.endproc

; 破壊: A, X, Y
.proc new_round
    lda bj_deck_pos
    cmp #35
    bcc @deal
    jsr build_deck
@deal:
    lda #0
    sta bj_p_count
    sta bj_d_count
    sta bj_phase
    sta bj_result
    lda #0
    sta bj_deal_who
    jsr deal_card
    lda #1
    sta bj_deal_who
    jsr deal_card
    lda #0
    sta bj_deal_who
    jsr deal_card
    lda #1
    sta bj_deal_who
    jsr deal_card
    lda #NOISE_HIT
    jsr noise_play
    lda #<sfx_deal_desc
    ldy #>sfx_deal_desc
    jsr sound_play_sfx
    jsr calc_values
    lda #0
    sta bj_p_natural
    sta bj_d_natural
    lda bj_p_value
    cmp #21
    bne @chkDealer
    lda #1
    sta bj_p_natural
@chkDealer:
    lda bj_d_value
    cmp #21
    bne @chkPhase
    lda #1
    sta bj_d_natural
@chkPhase:
    lda bj_d_natural
    beq @chkPlayer
    jsr finish_round
    jmp @done
@chkPlayer:
    lda bj_p_natural
    beq @done
    lda #4
    sta bj_phase
    lda #NOISE_BOMB
    jsr noise_play
    lda #<sfx_bj_desc
    ldy #>sfx_bj_desc
    jsr sound_play_sfx
@done:
    rts
.endproc

; 破壊: A, X, Y
.proc finish_round
    jsr calc_values
    lda bj_p_natural
    beq @chkDealerNat
    lda bj_d_natural
    bne @push
    jmp @win
@chkDealerNat:
    lda bj_d_natural
    bne @lose
    lda bj_p_value
    cmp #22
    bcs @lose
    lda bj_d_value
    cmp #22
    bcs @win
    lda bj_p_value
    cmp bj_d_value
    beq @push
    bcs @win
@lose:
    lda #2
    sta bj_result
    lda bj_chips
    sec
    sbc #10
    sta bj_chips
    jmp @done
@win:
    lda #1
    sta bj_result
    lda bj_p_count
    cmp #2
    bne @win10
    lda bj_p_value
    cmp #21
    bne @win10
    lda bj_chips
    clc
    adc #20
    sta bj_chips
    jmp @done
@win10:
    lda bj_chips
    clc
    adc #10
    sta bj_chips
    jmp @done
@push:
    lda #3
    sta bj_result
@done:
    lda bj_result
    cmp #1
    beq @winSound
    cmp #2
    beq @loseSound
    lda #<sfx_push_desc
    ldy #>sfx_push_desc
    jsr sound_play_sfx
    jmp @phaseChk
@winSound:
    lda #NOISE_EXPLODE_SM
    jsr noise_play
    lda #<sfx_win_desc
    ldy #>sfx_win_desc
    jsr sound_play_sfx
    jmp @phaseChk
@loseSound:
    lda #NOISE_EXPLODE_LG
    jsr noise_play
    lda #<sfx_lose_desc
    ldy #>sfx_lose_desc
    jsr sound_play_sfx
@phaseChk:
    lda bj_chips
    cmp #200
    bcs @clear
    lda bj_chips
    beq @over
    lda #1
    sta bj_phase
    rts
@clear:
    lda #2
    sta bj_phase
    lda #<win_bgm_desc
    ldy #>win_bgm_desc
    jsr sound_play_bgm
    rts
@over:
    lda #3
    sta bj_phase
    lda #<lose_bgm_desc
    ldy #>lose_bgm_desc
    jsr sound_play_bgm
    rts
.endproc

; 破壊: A, X, Y
.proc state_game_redraw
    jsr calc_values
    lda #>BG_NT_ADDR
    jsr clear_nametable
    lda bj_phase
    cmp #2
    beq @endingWin
    cmp #3
    beq @endingLose
    jmp @normal
@endingWin:
    lda #<ending_win_attr
    sta ptr0
    lda #>ending_win_attr
    sta ptr0+1
    jsr ppu_write_attr_table
    DRAW_STR str_rule,        6,  4
    DRAW_STR str_ending_win, 10,  7
    DRAW_STR str_rule,       12,  4
    DRAW_STR str_final_chips,16,  8
    lda bj_chips
    sta bj_num_value
    lda #20
    sta bj_card_col
    lda #16
    sta bj_card_row
    jsr draw_num3
    DRAW_STR str_press,      20, 10
    DRAW_STR str_end_ctrl,   24, 11
    rts
@endingLose:
    lda #<ending_lose_attr
    sta ptr0
    lda #>ending_lose_attr
    sta ptr0+1
    jsr ppu_write_attr_table
    DRAW_STR str_rule,        6,  4
    DRAW_STR str_ending_lose,10,  9
    DRAW_STR str_rule,       12,  4
    DRAW_STR str_final_chips,16,  8
    lda bj_chips
    sta bj_num_value
    lda #20
    sta bj_card_col
    lda #16
    sta bj_card_row
    jsr draw_num3
    DRAW_STR str_press,      20, 10
    DRAW_STR str_end_ctrl,   24, 11
    rts
@normal:
    ; 属性テーブル初期化 (固定UIの色帯を2x2タイル境界に設定)
    ldx #0
    lda #0
@attrClear:
    sta bj_attr,x
    inx
    cpx #64
    bne @attrClear
    ; 行2-3 列0-11: DEALER + 合計 (BG2 シアン = $A0)
    lda #$A0
    sta bj_attr+0
    sta bj_attr+1
    sta bj_attr+2
    ; 行18-19 列0-11: PLAYER + 合計 (BG2 シアン = $A0)
    sta bj_attr+32
    sta bj_attr+33
    sta bj_attr+34
    ; 行12-13 列4-27: CHIPS / GOAL (BG3 ゴールド = $0F)
    lda #$0F
    ldx #1
@midTop:
    sta bj_attr+24,x
    inx
    cpx #7
    bne @midTop

    DRAW_STR str_dealer, 2,  2
    DRAW_STR str_player, 18, 2
    DRAW_STR str_chips,  12, 4
    DRAW_STR str_goal,   12, 20

    lda bj_phase
    beq @helpPlay
    DRAW_STR str_help_next, 28, 6
    jmp @helpDone
@helpPlay:
    DRAW_STR str_help, 28, 3
@helpDone:
    lda bj_chips
    sta bj_num_value
    lda #10
    sta bj_card_col
    lda #12
    sta bj_card_row
    jsr draw_num3
    lda bj_p_value
    sta bj_num_value
    lda #9
    sta bj_card_col
    lda #18
    sta bj_card_row
    jsr draw_num2

    lda bj_phase
    cmp #4
    beq @showBj
    cmp #0
    bne @result
    jmp @cards
@showBj:
    ; 行14-15 列4-27: BLACKJACK!! (BG3 ゴールド = $F0)
    ldx #1
@bjAttr:
    lda bj_attr+24,x
    ora #$F0
    sta bj_attr+24,x
    inx
    cpx #7
    bne @bjAttr
    DRAW_STR str_blackjack, 14, 10
    jmp @cards
@result:
    lda bj_d_value
    sta bj_num_value
    lda #9
    sta bj_card_col
    lda #2
    sta bj_card_row
    jsr draw_num2
    lda bj_result
    cmp #1
    beq @win
    cmp #2
    beq @lose
    ; PUSH: BG2 シアン ($A0)
    lda #$A0
    jsr set_mid_banner_attr
    DRAW_STR str_push, 14, 14
    jmp @cards
@win:
    ; YOU WIN: BG3 ゴールド ($F0)
    lda #$F0
    jsr set_mid_banner_attr
    DRAW_STR str_win, 14, 12
    jmp @cards
@lose:
    ; YOU LOSE / BUST: BG1 赤 ($50)
    lda #$50
    jsr set_mid_banner_attr
    lda bj_p_value
    cmp #22
    bcs @bust
    DRAW_STR str_lose, 14, 12
    jmp @cards
@bust:
    DRAW_STR str_bust, 14, 14
    jmp @cards
@cards:
    ldx #0
@dLoop:
    cpx bj_d_count
    beq @pCards
    stx bj_loop
    lda bj_d_hand,x
    sta bj_card
    lda card_cols,x
    sta bj_card_col
    lda #4
    sta bj_card_row
    lda #0
    sta bj_hidden
    lda bj_phase
    beq @hiddenChk
    cmp #4
    beq @hiddenChk
    jmp @dDraw
@hiddenChk:
    lda bj_loop
    cmp #1
    bne @dDraw
    lda #1
    sta bj_hidden
@dDraw:
    jsr draw_card
    ldx bj_loop
    inx
    jmp @dLoop
@pCards:
    ldx #0
@pLoop:
    cpx bj_p_count
    beq @attrWrite
    stx bj_loop
    lda bj_p_hand,x
    sta bj_card
    lda card_cols,x
    sta bj_card_col
    lda #20
    sta bj_card_row
    lda #0
    sta bj_hidden
    jsr draw_card
    ldx bj_loop
    inx
    jmp @pLoop
@attrWrite:
    lda #<bj_attr
    sta ptr0
    lda #>bj_attr
    sta ptr0+1
    jsr ppu_write_attr_table
    rts
.endproc

; 行14-15 列4-27 の属性下位象限(bit7-4)を A の値で塗る。破壊: A, X
.proc set_mid_banner_attr
    sta bj_attr_value
    ldx #1
@loop:
    lda bj_attr+24,x
    and #$0F
    ora bj_attr_value
    sta bj_attr+24,x
    inx
    cpx #7
    bne @loop
    rts
.endproc

; 破壊: A, X, Y
.proc redraw_screen
    jsr ppu_rendering_off
    jsr state_game_redraw
    jsr build_oam
    jsr ppu_wait_vblank_start
    jsr ppu_oam_dma
    jsr ppu_rendering_on
    rts
.endproc

; 破壊: A, X, Y
.proc state_game_enter
    lda #STATE_GAME
    sta game_state
    lda frame_counter
    jsr rng_init
    lda #100
    sta bj_chips
    lda #52
    sta bj_deck_pos
    lda #<game_bgm_desc
    ldy #>game_bgm_desc
    jsr sound_play_bgm
    jsr new_round
    jsr redraw_screen
    rts
.endproc

; 破壊: A, X, Y
.proc state_game_loop
@frame:
    jsr common_init
    lda pad1_pressed
    and #BTN_SELECT
    beq @chkStart
    jsr state_title_enter
    jsr common_close
    jmp state_title_loop
@chkStart:
    lda bj_phase
    cmp #4
    bne @chkPhase
    lda pad1_pressed
    and #(BTN_A | BTN_B | BTN_START)
    bne @bjGo
    jmp @close
@bjGo:
    jmp @dealer
@chkPhase:
    lda bj_phase
    beq @play
    cmp #2
    bcc @nextChk
    cmp #4
    bcs @nextChk
    lda pad1_pressed
    and #BTN_START
    jmp @nextChk2
@nextChk:
    lda pad1_pressed
    and #(BTN_A | BTN_B | BTN_START)
@nextChk2:
    bne @nextGo
    jmp @close
@nextGo:
    lda bj_phase
    cmp #2
    bcc @next
    lda #100
    sta bj_chips
    lda #52
    sta bj_deck_pos
    lda #<game_bgm_desc
    ldy #>game_bgm_desc
    jsr sound_play_bgm
@next:
    jsr new_round
    jsr redraw_screen
    jmp @close
@play:
    lda pad1_pressed
    and #BTN_A
    beq @chkB
    lda bj_p_count
    cmp #9
    bcs @close
    lda #0
    sta bj_deal_who
    jsr deal_card
    lda #NOISE_HIT
    jsr noise_play
    lda #<sfx_deal_desc
    ldy #>sfx_deal_desc
    jsr sound_play_sfx
    jsr calc_values
    lda bj_p_value
    cmp #21
    beq @dealer
    cmp #22
    bcc @redraw
    jsr finish_round
    jmp @redraw
@chkB:
    lda pad1_pressed
    and #BTN_B
    beq @close
    lda #<sfx_stand_desc
    ldy #>sfx_stand_desc
    jsr sound_play_sfx
@dealer:
    jsr calc_values
    lda bj_d_value
    cmp #17
    bcs @finish
    lda bj_d_count
    cmp #9
    bcs @finish
    lda #1
    sta bj_deal_who
    jsr deal_card
    jmp @dealer
@finish:
    jsr finish_round
@redraw:
    jsr redraw_screen
@close:
    jsr build_oam
    jsr common_close
    jmp @frame
.endproc
