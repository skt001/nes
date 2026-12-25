; ============================================================
; sfx_data.s - サンプル効果音の譜面とテンポ
;
; 譜面の書式は BGM と同じ(データ規約は constants.inc)。
; テンポと優先度は記述子(sfx_beep_desc)に置く。
; 制御記号はバイナリ値を直接埋める($00=終端, $02=STX, $03=ETX)。
;
; タイトル文字列は記述子の+0(.word)が指すRODATA上の0終端文字列で、
; 置き場所は任意である。表示用に使う場合は draw_string で画面へ書く。
; ============================================================

.export sfx_beep_desc
.export sfx_beep_name, sfx_beep

.segment "RODATA"

; beep。記述子の形式は sound.s 参照。
sfx_beep_desc:
    .word sfx_beep_name
    .byte 4                 ; テンポ
    .byte 1                 ; 優先度
    .word sfx_beep

sfx_beep_name:
    .byte "01.BEEP", 0

sfx_beep:
    .byte $02 ; STX
    .byte "LLLL"
    .byte $03 ; ETX
    .byte $00 ; 終端
