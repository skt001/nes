; ============================================================
; draw.s - 描画処理
;
; build_oam: 毎フレーム、シャドウOAM($0200-$02FF)を組み立てる。
;   - まず全64枚を画面外(Y=$F0)にして隠す
;   - スプライトは置かない
;   - それ以外の状態では、何も置かない(文字のみ表示)
; ============================================================

.include "constants.inc"
.include "ram.inc"


.export build_oam

.segment "CODE"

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

@done:
    rts
.endproc
