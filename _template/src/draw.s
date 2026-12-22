; ============================================================
; draw.s - 描画処理
;
; build_oam: 毎フレーム、シャドウOAM($0200-$02FF)を組み立てる。
;   - まず全64枚を画面外(Y=$F0)にして隠す
;   - STATE_GAME のときだけサンプルスプライトを1枚置く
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
;        oam_index = OAM_BUF 内オフセット (slot*4)。書き込み後 +4 する。
;   属性は 0 固定。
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
    lda #0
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
    bne @notGame
    lda sample_x
    ldx sample_y
    ldy #SAMPLE_TILE
    jsr oam_put_sprite
    jmp @done
@notGame:
@done:
    rts
.endproc
