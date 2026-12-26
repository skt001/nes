; ============================================================
; draw.s - シャドウOAM構築
;   STATE_GAME のとき: パドル / ボール / パワーアップ / ヒットスパーク
;   その他の状態: 全非表示
; ============================================================

.include "constants.inc"
.include "ram.inc"

.export build_oam
.export oam_put_sprite
.export oam_put_sprite_attr

.segment "RODATA"

pwr_tile_tbl:
    .byte ' ', 'W', 'S', '$', 'L'

pwr_attr_tbl:
    .byte 0, 2, 0, 3, 2

.segment "CODE"

; ------------------------------------------------------------
; oam_put_sprite (属性0固定)
;   in:  A = x, X = OAM Y, Y = tile
;   破壊: A, Y
; ------------------------------------------------------------
.proc oam_put_sprite
    sty oam_put_tile
    sta oam_put_x
    lda #0
    sta oam_put_attr
    jmp oam_put_commit
.endproc

; ------------------------------------------------------------
; oam_put_sprite_attr
;   in:  A = x, X = OAM Y, Y = tile, oam_put_attr = attr
;   破壊: A, Y
; ------------------------------------------------------------
.proc oam_put_sprite_attr
    sty oam_put_tile
    sta oam_put_x
    jmp oam_put_commit
.endproc

; 共通書き込み処理 (oam_put_tile, oam_put_x, oam_put_attr, X=OAM Y)
; 破壊: A, Y
.proc oam_put_commit
    txa
    ldy oam_index
    sta OAM_BUF+0,y
    lda oam_put_tile
    sta OAM_BUF+1,y
    lda oam_put_attr
    sta OAM_BUF+2,y
    lda oam_put_x
    sta OAM_BUF+3,y

    lda oam_index
    clc
    adc #4
    sta oam_index
    rts
.endproc

; ------------------------------------------------------------
; build_oam - シャドウOAMを組み立てる
;   破壊: A, X, Y
; ------------------------------------------------------------
.proc build_oam
    lda #0
    sta oam_index

    ; 全64枚を画面外(Y=$F0)にする
    lda #$F0
    ldx #64
    ldy #0
@hideLoop:
    sta OAM_BUF+0,y
    lda #0
    sta OAM_BUF+1,y
    sta OAM_BUF+2,y
    sta OAM_BUF+3,y
    lda #$F0
    iny
    iny
    iny
    iny
    dex
    bne @hideLoop

    lda game_state
    cmp #STATE_GAME
    beq @drawGame
    jmp @done
@drawGame:
    ; パドル描画: '[' + '='*(paddle_tiles-2) + ']' (SPR0)
    lda paddle_x
    sta draw_pad_x
    lda paddle_tiles
    sta draw_pad_cnt

    lda #0
    sta oam_put_attr
    lda draw_pad_x
    ldx #PADDLE_OAM_Y
    ldy #'['
    jsr oam_put_sprite_attr

    lda draw_pad_x
    clc
    adc #8
    sta draw_pad_x
    lda draw_pad_cnt
    sec
    sbc #2
    sta draw_pad_cnt

@padMid:
    lda #0
    sta oam_put_attr
    lda draw_pad_x
    ldx #PADDLE_OAM_Y
    ldy #'='
    jsr oam_put_sprite_attr
    lda draw_pad_x
    clc
    adc #8
    sta draw_pad_x
    dec draw_pad_cnt
    bne @padMid

    lda #0
    sta oam_put_attr
    lda draw_pad_x
    ldx #PADDLE_OAM_Y
    ldy #']'
    jsr oam_put_sprite_attr

    ; ボール描画: 'o' (SPR1 白)
    lda #1
    sta oam_put_attr
    lda ball_y_hi
    sec
    sbc #1                  ; OAM Y は表示位置 - 1
    tax
    lda ball_x_hi
    ldy #BALL_TILE
    jsr oam_put_sprite_attr

    ; パワーアップ描画
    lda pwr_active
    beq @chkSpark
    tay
    lda pwr_attr_tbl,y
    sta oam_put_attr
    lda pwr_tile_tbl,y
    tay
    lda pwr_y
    sec
    sbc #1
    tax
    lda pwr_x
    jsr oam_put_sprite_attr

@chkSpark:
    lda spark_timer
    beq @done
    lda #3
    sta oam_put_attr
    lda spark_y
    sec
    sbc #1
    tax
    lda spark_x
    ldy #'*'
    jsr oam_put_sprite_attr

@done:
    rts
.endproc
