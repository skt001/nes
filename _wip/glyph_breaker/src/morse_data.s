; ============================================================
; morse_data.s - サンプルモールスの譜面
;
; 譜面の書式はモールス専用で、BGM・効果音・DTMFの譜面とは別である
; (doc/MORSE_SPEC.txt)。記述子の形式は sound.s 参照。
; 終端はバイナリ値を直接埋める($00)。
;
; タイトル文字列は記述子の+0(.word)が指すRODATA上の0終端文字列で、
; 置き場所は任意である。表示用に使う場合は draw_string で画面へ書く。
; ============================================================

.export morse_sample_desc
.export morse_sample_name, morse_sample

.segment "RODATA"

; 英文そのまま。記述子の形式は sound.s 参照。
morse_sample_desc:
    .word morse_sample_name
    .word morse_sample

morse_sample_name:
    .byte "01.HELLO WORLD", 0

morse_sample:
    .byte "HELLO WORLD"
    .byte $00 ; 終端
