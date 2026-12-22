; ============================================================
; draw.s - 描画処理
;
; build_oam: 毎フレーム、シャドウOAM($0200-$02FF)を組み立てる。
;   - まず全64枚を画面外(Y=$F0)にして隠す
;   - STATE_GAME のときだけ鍵盤カーソルとステップカーソルを置く
;     (鍵盤カーソルは SPR_PAL_ACTIVE。ステップカーソルは編集中は
;      チャンネルの色、再生中は SPR_PAL_ACTIVE)
;   - それ以外の状態では、何も置かない(文字のみ表示)
; ============================================================

.include "constants.inc"
.include "ram.inc"


.export build_oam
.export oam_put_sprite

.segment "CODE"

; ------------------------------------------------------------
; oam_put_sprite
;   数字座標のスプライトを1枚書く。
;   in:  A = x座標(ピクセル), X = y座標(OAM Y。そのまま書く),
;        Y = タイル番号
;        oam_put_attr = 属性(スプライトパレット番号 SPR_PAL_*)
;        oam_index = OAM_BUF 内オフセット (slot*4)。書き込み後 +4 する。
;   破壊: A, Y
; ------------------------------------------------------------
.proc oam_put_sprite
    sty oam_put_tile         ; タイル番号を退避
    sta oam_put_x            ; x座標を退避(HI側の書き込みでAが壊れるため)

    txa                      ; Y座標としてそのまま書く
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

    ; 全64枚を画面外(Y=$F0)にする。タイル・属性・Xは0でよい。
    lda #$F0
    ldx #64
    ldy oam_index
@hideLoop:
    sta OAM_BUF+0,y
    lda #0
    sta OAM_BUF+1,y
    sta OAM_BUF+2,y
    sta OAM_BUF+3,y
    lda #$F0
    tya
    clc
    adc #4
    tay
    dex
    bne @hideLoop

    lda game_state
    cmp #STATE_GAME
    beq @game
    jmp @notGame
@game:
    ; 鍵盤カーソル
    lda trk_key
    cmp #72
    bcs @ctrlCursor
    cmp #48
    bcs @row2
    cmp #24
    bcs @row1
    clc
    adc #4
    sta oam_put_x
    ldx #(6*8-1)
    jmp @keyCursor
@row1:
    sec
    sbc #24
    clc
    adc #4
    sta oam_put_x
    ldx #(9*8-1)
    jmp @keyCursor
@row2:
    sec
    sbc #48
    clc
    adc #4
    sta oam_put_x
    ldx #(12*8-1)
    jmp @keyCursor
@ctrlCursor:
    sec
    sbc #72
    beq @ctrl0
    cmp #1
    beq @ctrl1
    lda #7
    sta oam_put_x
    jmp @ctrlDone
@ctrl0:
    lda #4
    sta oam_put_x
    jmp @ctrlDone
@ctrl1:
    lda #6
    sta oam_put_x
@ctrlDone:
    ldx #(14*8-1)
@keyCursor:
    lda #SPR_PAL_ACTIVE
    sta oam_put_attr
    lda oam_put_x
    asl a
    asl a
    asl a
    ldy #'^'
    jsr oam_put_sprite
    ; ステップカーソル (編集行の下)
    lda trk_step
    cmp #24
    bcs @back
    jmp @front
@back:
    sec
    sbc #24
    clc
    adc #4
    asl a
    asl a
    asl a
    sta oam_put_x
    lda trk_ch
    asl a
    asl a
    clc
    adc #20
    jmp @rowDone
@front:
    clc
    adc #4
    asl a
    asl a
    asl a
    sta oam_put_x
    lda trk_ch
    asl a
    asl a
    clc
    adc #18
@rowDone:
    asl a
    asl a
    asl a
    sec
    sbc #1
    tax
    lda trk_play
    beq @stepEdit
    lda #SPR_PAL_ACTIVE      ; 再生中は現在位置を操作中と同じ色にする
    jmp @stepAttr
@stepEdit:
    lda trk_ch               ; 編集中はチャンネルの色(チャンネル番号=SPR_PAL_CH1/CH2)
@stepAttr:
    sta oam_put_attr
    lda oam_put_x
    ldy #'^'
    jsr oam_put_sprite
    jmp @done
@notGame:
@done:
    rts
.endproc
