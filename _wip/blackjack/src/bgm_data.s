; ============================================================
; bgm_data.s - タイトルBGMの楽譜とテンポ
;
; 1ch / 2ch は別譜面・別テンポ。テンポは記述子(title_bgm_desc)に置く。
; 制御記号はバイナリ値を直接埋める
;   $00 = 終端 / $0D = ループ / $02 = STX(接続開始) / $03 = ETX(接続終了)
; 休符は半角スペース($20)。音は $21-$7E で、コード値がそのままノート番号。
;
; 各曲の先頭に0終端のタイトル文字列を置く。表示用に使う場合は、
; この文字列を draw_string で画面へ書く。
; ============================================================

.export title_bgm_desc
.export title_bgm_name, title_bgm_1ch, title_bgm_2ch

.segment "RODATA"

; タイトル曲。記述子の形式は sound.s 参照。
title_bgm_desc:
    .word title_bgm_name
    .byte 8                 ; 1chテンポ
    .word title_bgm_1ch
    .byte 8                 ; 2chテンポ
    .word title_bgm_2ch

title_bgm_name:
    .byte "01.TITLE", 0

title_bgm_1ch:
    .byte "CEGCEGCE"
    .byte "FEFEFEGA"
    .byte $0D ; CR (先頭へ戻る)

title_bgm_2ch:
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
