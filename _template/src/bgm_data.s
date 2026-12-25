; ============================================================
; bgm_data.s - サンプルBGMの楽譜とテンポ
;
; 1ch / 2ch は別譜面・別テンポ。テンポは記述子(sample_bgm_desc)に置く。
; 制御記号はバイナリ値を直接埋める
;   $00 = 終端 / $0D = ループ / $02 = STX(接続開始) / $03 = ETX(接続終了)
; 休符は半角スペース($20)。音は $21-$7E で、コード値がそのままノート番号。
;
; タイトル文字列は記述子の+0(.word)が指すRODATA上の0終端文字列で、
; 置き場所は任意である。表示用に使う場合は draw_string で画面へ書く。
; ============================================================

.export sample_bgm_desc
.export sample_bgm_name, sample_bgm_1ch, sample_bgm_2ch

.segment "RODATA"

; sample。記述子の形式は sound.s 参照。
sample_bgm_desc:
    .word sample_bgm_name
    .byte 8                 ; 1chテンポ
    .word sample_bgm_1ch
    .byte 8                 ; 2chテンポ
    .word sample_bgm_2ch

sample_bgm_name:
    .byte "01.SAMPLE", 0

sample_bgm_1ch:
    .byte "CEGCEGCE"
    .byte "FEFEFEGA"
    .byte $0D ; CR (先頭へ戻る)

sample_bgm_2ch:
    .byte $02 ; STX
    .byte "CCCCCCCC"
    .byte $03 ; ETX
    .byte $02 ; STX
    .byte "GGGGGGGG"
    .byte $03 ; ETX
    .byte $02 ; STX
    .byte "CCCCCCCC"
    .byte $03 ; ETX
    .byte $02 ; STX
    .byte "DDDDDDDD"
    .byte $03 ; ETX
    .byte $0D ; CR (先頭へ戻る)
