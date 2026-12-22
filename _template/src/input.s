; ============================================================
; input.s - 入力処理
; 標準コントローラ1を読み取り、現在の押下状態(pad1)と
; 今フレームで新たに押された分(pad1_pressed)を求める。
; ============================================================

.include "constants.inc"
.include "ram.inc"

.export read_controller

.segment "CODE"

; 破壊: A, X
.proc read_controller
    lda pad1
    sta pad1_prev

    lda #1
    sta JOYPAD1
    lda #0
    sta JOYPAD1          ; ストローブ(ラッチ)

    lda #0
    sta pad1

    ldx #8
@loop:
    lda JOYPAD1
    lsr a
    rol pad1             ; A,B,Select,Start,Up,Down,Left,Right の順
    dex
    bne @loop

    lda pad1
    eor pad1_prev
    and pad1
    sta pad1_pressed     ; 今フレームで新規に押されたビットのみ1
    rts
.endproc
