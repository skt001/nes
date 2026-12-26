; ============================================================
; bgm_data.s - GLYPH DEPTHS BGM
; 記述子形式は sound.s 参照。$0D=ループ、空白=休符。
; 譜面はASCIIコード=MIDIノート番号(doc/SCORE_SPEC.txt)。
; 主な対応: '0'=48(C3) '2'=50(D3) '4'=52(E3) '5'=53(F3) '7'=55(G3)
;           '9'=57(A3) '<'=60(C4) '>'=62(D4) '@'=64(E4) 'A'=65(F4)
;           'C'=67(G4) 'D'=68(G#4) 'E'=69(A4) 'G'=71(B4) 'H'=72(C5)
;           'J'=74(D5) 'L'=76(E5) 'M'=77(F5) 'O'=79(G5)
; ダンジョン曲は階層で移調(-3*depth+3)・減速する(state_rogue.s enter_game)。
; 最低音は '0'(48) 以上を保ち、B4F(-9)でも 39 >= SND_NOTE_MIN(33)。
; ============================================================

.export bgm_title_desc, bgm_dungeon_desc, bgm_boss_desc, bgm_end_desc

.segment "RODATA"

bgm_title_desc:
    .word bgm_title_name
    .byte 10
    .word bgm_title_1ch
    .byte 10
    .word bgm_title_2ch
bgm_title_name: .byte "01.TITLE", 0
; 8小節ファンタジー調イントロ: Am - F - G - Am - F - Dm - E7 - Am
bgm_title_1ch:
    .byte "E < @ H @ < E   "
    .byte "A E H L H E A   "
    .byte "C G J G C G J   "
    .byte "E < @ H L H E   "
    .byte "M H A E H A E   "
    .byte "J A > A J > A   "
    .byte "L D G @ D @ D   "
    .byte "E   H   E   ", $20, "   "
    .byte $0D
bgm_title_2ch:
    .byte $02, "99999999", $03, "9 E 9 E "
    .byte $02, "55555555", $03, "5 < 5 < "
    .byte $02, "77777777", $03, "7 > 7 > "
    .byte $02, "99999999", $03, "9 < @ < "
    .byte $02, "55555555", $03, "5 9 < 9 "
    .byte $02, "22222222", $03, "2 5 9 5 "
    .byte $02, "44444444", $03, "4 8 ; 8 "
    .byte $02, "99999999", $03, "9   9   "
    .byte $0D

bgm_dungeon_desc:
    .word bgm_dungeon_name
    .byte 9
    .word bgm_dungeon_1ch
    .byte 9
    .word bgm_dungeon_2ch
bgm_dungeon_name: .byte "02.DEPTHS", 0
; 不穏な短調メロディ+低音パルス。階層が深くなるほど低く・遅くなる
bgm_dungeon_1ch:
    .byte "E   < @ H   @   "
    .byte "A   E < @   <   "
    .byte ">   A > C   >   "
    .byte "@   D @ E   ", $20, "   "
    .byte "H   E C @   <   "
    .byte "A   < > E   >   "
    .byte "C   > < @   >   "
    .byte "D   @ ; 9   ", $20, "   "
    .byte $0D
bgm_dungeon_2ch:
    .byte "9   E   9   E   "
    .byte "5   <   5   <   "
    .byte "2   9   2   9   "
    .byte "4   ;   4   ;   "
    .byte "9 0 9 0 9 0 9 0 "
    .byte "5 9 5 9 5 9 5 9 "
    .byte "2 5 2 5 2 5 2 5 "
    .byte "4 8 4 8 9   ", $20, "   "
    .byte $0D

bgm_boss_desc:
    .word bgm_boss_name
    .byte 5
    .word bgm_boss_1ch
    .byte 5
    .word bgm_boss_2ch
bgm_boss_name: .byte "03.DRAGON", 0
bgm_boss_1ch:
    .byte "E E H E L E H E "
    .byte "C C G C J C G C "
    .byte "A A E A H A E A "
    .byte "D D @ D G D @ D "
    .byte "O L H E L H E < "
    .byte "M J A > J A > 9 "
    .byte "L J G D J G D @ "
    .byte "E H L O L H E   "
    .byte $0D
bgm_boss_2ch:
    .byte "99E99E99", "99E99E99"
    .byte "77C77C77", "77C77C77"
    .byte "55A55A55", "55A55A55"
    .byte "44D44D44", "44D44D44"
    .byte "9999<<<<", "9999<<<<"
    .byte "22225555", "22225555"
    .byte "44448888", "44448888"
    .byte "99E99E99", "99E99   "
    .byte $0D

bgm_end_desc:
    .word bgm_end_name
    .byte 11
    .word bgm_end_1ch
    .byte 11
    .word bgm_end_2ch
bgm_end_name: .byte "04.EPILOGUE", 0
bgm_end_1ch:
    .byte "E < @ H    @ <  "
    .byte "< @ E H    E @  "
    .byte "A < @ E    @ <  "
    .byte "C > @ C    > @  "
    .byte "H   E C @   C E "
    .byte "M   H A E   H A "
    .byte "J   G > C   > G "
    .byte "L   H   E   ", $20, "   "
    .byte $0D
bgm_end_2ch:
    .byte $02, "99999999", $03, "9 4 9 4 "
    .byte $02, "00000000", $03, "0 4 7 4 "
    .byte $02, "55555555", $03, "5 9 < 9 "
    .byte $02, "77777777", $03, "7 ; > ; "
    .byte $02, "99999999", $03, "9 0 4 0 "
    .byte $02, "55555555", $03, "5 9 < 9 "
    .byte $02, "77777777", $03, "7 2 5 2 "
    .byte $02, "99999999", $03, "9   9   "
    .byte $0D
