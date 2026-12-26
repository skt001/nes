; ============================================================
; bgm_data.s - BLACKJACK BGM譜面 (ASCIIコード=MIDIノート番号)
;   参考: '0'=48(C3), '2'=50(D3), '4'=52(E3), '5'=53(F3), '7'=55(G3),
;         '9'=57(A3), '<'=60(C4), '>'=62(D4), '@'=64(E4), 'A'=65(F4),
;         'C'=67(G4), 'E'=69(A4), 'G'=71(B4), 'H'=72(C5), 'J'=74(D5),
;         'L'=76(E5), 'M'=77(F5), 'O'=79(G5)
; ============================================================

.export title_bgm_desc, game_bgm_desc, win_bgm_desc, lose_bgm_desc
.export title_bgm_name, game_bgm_name, win_bgm_name, lose_bgm_name
.export title_bgm_1ch, title_bgm_2ch, game_bgm_1ch, game_bgm_2ch
.export win_bgm_1ch, win_bgm_2ch, lose_bgm_1ch, lose_bgm_2ch

.segment "RODATA"

; ---- TITLE BGM (ラウンジ風カジノジャズ: Cmaj7 - Am7 - Dm7 - G7) ----
title_bgm_1ch:
    .byte "L   O L G   @ C "   ; E5 G5 E5 B4 E4 G4
    .byte "H   E C @   C E "   ; C5 A4 G4 E4 G4 A4
    .byte "J   M J A   > A "   ; D5 F5 D5 F4 D4 F4
    .byte "G   C > C   G O "   ; B4 G4 D4 G4 B4 G5
    .byte "L H G @ C @ G H "   ; Cmaj7 bounce
    .byte "H E C @ C E H E "   ; Am7 bounce
    .byte "J A > A J M O M "   ; Dm7 lift
    .byte "O M J C >   G   "   ; G7 turnaround
    .byte $0D

title_bgm_2ch:
    .byte $02, "00007777", $03, $02, "00007777", $03   ; C3 - G3
    .byte $02, "99994444", $03, $02, "99994444", $03   ; A3 - E3
    .byte $02, "22229999", $03, $02, "22229999", $03   ; D3 - A3
    .byte $02, "77772222", $03, $02, "77772222", $03   ; G3 - D3
    .byte "0 7 0 7 ", "0 7 0 7 "
    .byte "9 4 9 4 ", "9 4 9 4 "
    .byte "2 9 2 9 ", "2 9 2 9 "
    .byte "7 2 7 2 ", "7   7   "
    .byte $0D

; ---- GAME BGM (軽快なテーブルBGM: 邪魔にならないスイング感) ----
game_bgm_1ch:
    .byte "@ C H   G @ C   "
    .byte "C E H   E C @   "
    .byte "A > J   A > C   "
    .byte "G > C   @ C >   "
    .byte "L   H   @   C   "
    .byte "E   H   C   @   "
    .byte "J   A   >   A   "
    .byte "C   G   H   ", $20, "   "
    .byte $0D

game_bgm_2ch:
    .byte "0   7   0   7   "
    .byte "9   4   9   4   "
    .byte "2   9   2   9   "
    .byte "7   2   7   2   "
    .byte "0 4 7 4 0 4 7 4 "
    .byte "9 0 4 0 9 0 4 0 "
    .byte "2 5 9 5 2 5 9 5 "
    .byte "7 ; 2 ; 7   0   "
    .byte $0D

; ---- WIN ENDING ジングル (終端 $00) ----
win_bgm_1ch:
    .byte "H L O H ", $02, "QQQQ", $03, " ", "O Q ", $02, "QQQQQQ", $03, $00

win_bgm_2ch:
    .byte "< @ C < ", $02, "HHHH", $03, " ", "C H ", $02, "HHHHHH", $03, $00

; ---- LOSE ENDING ジングル (終端 $00) ----
lose_bgm_1ch:
    .byte "E C @ > <   ", ";   ", $02, "999999", $03, $00

lose_bgm_2ch:
    .byte "9 7 4 2 0   ", "8   ", $02, "444444", $03, $00

; ---- 記述子 (形式はsound.s参照) ----

title_bgm_name:
    .byte "01.LOUNGE", 0
title_bgm_desc:
    .word title_bgm_name
    .byte 10
    .word title_bgm_1ch
    .byte 10
    .word title_bgm_2ch

game_bgm_name:
    .byte "02.TABLE", 0
game_bgm_desc:
    .word game_bgm_name
    .byte 9
    .word game_bgm_1ch
    .byte 9
    .word game_bgm_2ch

win_bgm_name:
    .byte "03.WIN", 0
win_bgm_desc:
    .word win_bgm_name
    .byte 7
    .word win_bgm_1ch
    .byte 7
    .word win_bgm_2ch

lose_bgm_name:
    .byte "04.LOSE", 0
lose_bgm_desc:
    .word lose_bgm_name
    .byte 11
    .word lose_bgm_1ch
    .byte 11
    .word lose_bgm_2ch
