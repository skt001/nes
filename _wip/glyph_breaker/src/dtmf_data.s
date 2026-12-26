; ============================================================
; dtmf_data.s - サンプルDTMFの譜面
;
; 譜面の書式はDTMF専用で、BGM・効果音の譜面とは別である
; (doc/DTMF_SPEC.txt)。記述子の形式は sound.s 参照。
; 終端はバイナリ値を直接埋める($00)。
;
; タイトル文字列は記述子の+0(.word)が指すRODATA上の0終端文字列で、
; 置き場所は任意である。表示用に使う場合は draw_string で画面へ書く。
; ============================================================

.export dtmf_sample_desc
.export dtmf_sample_name, dtmf_sample

.segment "RODATA"

; 全16キー。記述子の形式は sound.s 参照。
dtmf_sample_desc:
    .word dtmf_sample_name
    .word dtmf_sample

dtmf_sample_name:
    .byte "01.ALL KEYS", 0

dtmf_sample:
    .byte "123A456B789C*0#D"
    .byte $00 ; 終端
