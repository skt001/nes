; ============================================================
; num.s - 数値から文字コード列への変換。不要ならこのファイルを消す。
; 値を受け取り、ASCII文字コード列('0'-'9'、'A'-'F')を専用バッファ
; num_bufへ0終端で書く。ゼロ埋め固定で、桁数は手続きごとに固定。
;   num_hex2 : 8bit値を16進2桁へ
;   num_hex4 : 16bit値を16進4桁へ
;   num_dec3 : 8bit値を10進3桁へ
;   num_dec5 : 16bit値を10進5桁へ
; 変換だけを行い、表示先には触らない。num_bufは1件分の結果しか
; 持たないため、結果を保持したい場合は次の変換の前に写すこと。
; ============================================================

.include "constants.inc"
.include "ram.inc"

.export num_hex2, num_hex4, num_dec3, num_dec5

.segment "RODATA"

; 10進変換の位の値(万・千・百・十)。一の位は余りそのもの。
dec_place_lo:
    .byte <10000, <1000, <100, <10

dec_place_hi:
    .byte >10000, >1000, >100, >10

.segment "CODE"

; ------------------------------------------------------------
; num_hex2 - 8bit値を16進2桁の文字コード列へ変換する
;   in:  A = 値
;   out: num_buf = 2文字 + 0終端
; 破壊: A, X
; ------------------------------------------------------------
.proc num_hex2
    sta num_value_lo
    ldx #0
    lsr a
    lsr a
    lsr a
    lsr a
    jsr num_hex_nibble
    lda num_value_lo
    and #$0F
    jsr num_hex_nibble
    lda #0
    sta num_buf,x
    rts
.endproc

; ------------------------------------------------------------
; num_hex4 - 16bit値を16進4桁の文字コード列へ変換する
;   in:  A = 値の下位byte, Y = 値の上位byte
;   out: num_buf = 4文字 + 0終端
; 破壊: A, X, Y
; ------------------------------------------------------------
.proc num_hex4
    sta num_value_lo
    sty num_value_hi
    ldx #0
    tya
    lsr a
    lsr a
    lsr a
    lsr a
    jsr num_hex_nibble
    lda num_value_hi
    and #$0F
    jsr num_hex_nibble
    lda num_value_lo
    lsr a
    lsr a
    lsr a
    lsr a
    jsr num_hex_nibble
    lda num_value_lo
    and #$0F
    jsr num_hex_nibble
    lda #0
    sta num_buf,x
    rts
.endproc

; ------------------------------------------------------------
; num_hex_nibble - 4bit値を1文字へ変換してnum_bufへ書く
;   in:  A = 0-15, X = num_buf内の書き込み位置
;   out: X = 次の書き込み位置
; 破壊: A, X
; ------------------------------------------------------------
.proc num_hex_nibble
    clc
    adc #'0'
    cmp #'9'+1
    bcc @digit
    adc #6                  ; ':'の次は'A'まで7つ先。cmpで立った
                            ; キャリーと合わせて+7になる
@digit:
    sta num_buf,x
    inx
    rts
.endproc

; ------------------------------------------------------------
; num_dec3 - 8bit値を10進3桁の文字コード列へ変換する
;   in:  A = 値
;   out: num_buf = 3文字 + 0終端
; 破壊: A, X, Y
; ------------------------------------------------------------
.proc num_dec3
    sta num_value_lo
    lda #0
    sta num_value_hi
    ldx #2                  ; 位の表の百の位から
    ldy #0
    jmp num_dec_core
.endproc

; ------------------------------------------------------------
; num_dec5 - 16bit値を10進5桁の文字コード列へ変換する
;   in:  A = 値の下位byte, Y = 値の上位byte
;   out: num_buf = 5文字 + 0終端
; 破壊: A, X, Y
; ------------------------------------------------------------
.proc num_dec5
    sta num_value_lo
    sty num_value_hi
    ldx #0                  ; 位の表の万の位から
    ldy #0
    jmp num_dec_core
.endproc

; ------------------------------------------------------------
; num_dec_core - 位の値の引き算で10進の各桁を求める
; 桁数が固定で少なく、各桁の引き算は最大9回のため、除算や
; BCD変換を持ち込むより、位の表を引く形が素直である。
;   in:  num_value_lo/hi = 値, X = 位の表の開始位置,
;        Y = num_buf内の書き込み位置
;   out: num_bufへ残りの桁 + 0終端
; 破壊: A, X, Y
; ------------------------------------------------------------
.proc num_dec_core
@place:
    lda #0
    sta num_digit
@subtract:
    lda num_value_hi
    cmp dec_place_hi,x
    bcc @next_digit
    bne @do_subtract
    lda num_value_lo
    cmp dec_place_lo,x
    bcc @next_digit
@do_subtract:
    sec
    lda num_value_lo
    sbc dec_place_lo,x
    sta num_value_lo
    lda num_value_hi
    sbc dec_place_hi,x
    sta num_value_hi
    inc num_digit
    jmp @subtract
@next_digit:
    lda num_digit
    clc
    adc #'0'
    sta num_buf,y
    iny
    inx
    cpx #4
    bne @place
    lda num_value_lo        ; 一の位は余りそのもの
    clc
    adc #'0'
    sta num_buf,y
    iny
    lda #0
    sta num_buf,y
    rts
.endproc
