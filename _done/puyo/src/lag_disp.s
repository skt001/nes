; ============================================================
; lag_disp.s - 処理落ちカウントの16進表示
; 背景ネームテーブルの (LAG_ROW, LAG_COL) から "LAG " + 16進2桁を書く。
; nmi.s から、正常入場したフレームでのみ呼ぶ。
; ============================================================

.include "constants.inc"
.include "ram.inc"

.export lag_disp_update

.segment "RODATA"
hex_digits:
    .byte "0123456789ABCDEF"

str_lag_label:
    .byte "LAG ", 0

.segment "CODE"

; ------------------------------------------------------------
; lag_disp_update - lag_count を "LAG "+16進2桁で書く
; vblank中に呼ぶこと。
; 破壊: A, X, Y
; ------------------------------------------------------------
.proc lag_disp_update
    lda PPUSTATUS
    lda #>BG_NT_ADDR
    sta PPUADDR
    lda #(LAG_ROW*32 + LAG_COL)
    sta PPUADDR

    ldy #0
@label:
    lda str_lag_label,y
    beq @labelDone
    sta PPUDATA
    iny
    bne @label
@labelDone:

    lda lag_count
    lsr a
    lsr a
    lsr a
    lsr a
    tax
    lda hex_digits,x
    sta PPUDATA
    lda lag_count
    and #$0F
    tax
    lda hex_digits,x
    sta PPUDATA
    rts
.endproc
