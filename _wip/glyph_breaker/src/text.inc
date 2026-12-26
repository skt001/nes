; ============================================================
; text.inc - 文字列描画マクロ
; DRAW_STR label, row, col: 行・列を指定して0終端文字列を描く。
; アドレスはコンパイル時式で求める。draw_string(text.s)を呼ぶため、
; 前提(描画OFFかvblank中)と破壊(A, Y)はdraw_stringと同じ。
; ptr0は共有スクラッチなので、マクロが使うたびに書き直す。
; ============================================================

.macro DRAW_STR label, row, col
    lda #<label
    sta ptr0
    lda #>label
    sta ptr0+1
    lda #>(BG_NT_ADDR + (row)*32 + (col))
    ldy #<(BG_NT_ADDR + (row)*32 + (col))
    jsr draw_string
.endmacro
