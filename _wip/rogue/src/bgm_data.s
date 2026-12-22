; ============================================================
; bgm_data.s - GLYPH DEPTHS BGM
; 記述子形式は sound.s 参照。$0D=ループ、空白=休符。
; 譜面はASCIIコード=MIDIノート番号(doc/SCORE_SPEC.txt)。
; 小文字は99以上になり金属的に刺さるため使わない。最高音は76(E5)。
; 主な対応: '-'=45(A2) '9'=57(A3) '<'=60(C4) '@'=64(E4)
;           'E'=69(A4) 'H'=72(C5) 'L'=76(E5)
; ダンジョン曲は階層で移調・減速する(state_rogue.s enter_game)。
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
; Am - F - G - Am アルペジオ
bgm_title_1ch:
    .byte "E < @ H @ < E   "   ; A4 C4 E4 C5 E4 C4 A4
    .byte "A E H L H E A   "   ; F4 A4 C5 E5 C5 A4 F4
    .byte "C G J G C G J   "   ; G4 B4 D5 B4 G4 B4 D5
    .byte "E < @ H @ < E   "
    .byte $0D
bgm_title_2ch:
    .byte $02, "99999999", $03   ; A3
    .byte $02, "55555555", $03   ; F3
    .byte $02, "77777777", $03   ; G3
    .byte $02, "99999999", $03
    .byte $0D

bgm_dungeon_desc:
    .word bgm_dungeon_name
    .byte 8
    .word bgm_dungeon_1ch
    .byte 8
    .word bgm_dungeon_2ch
bgm_dungeon_name: .byte "02.DEPTHS", 0
; 疎な短調。深くなるほど移調で低く、テンポも遅くなる
bgm_dungeon_1ch:
    .byte "E   <   @   C   "   ; A4 C4 E4 G4
    .byte "A   E   <   @   "   ; F4 A4 C4 E4
    .byte ">   @   C   E   "   ; D4 E4 G4 A4
    .byte "@   C   D   E   "   ; E4 G4 G#4 A4
    .byte $0D
bgm_dungeon_2ch:
    .byte $02, "9   9   9   9   ", $03   ; A3
    .byte $02, "5   5   5   5   ", $03   ; F3
    .byte $02, "2   2   2   2   ", $03   ; D3
    .byte $02, "4   4   4   4   ", $03   ; E3
    .byte $0D

bgm_boss_desc:
    .word bgm_boss_name
    .byte 5
    .word bgm_boss_1ch
    .byte 5
    .word bgm_boss_2ch
bgm_boss_name: .byte "03.DRAGON", 0
bgm_boss_1ch:
    .byte "EEEEHEEE"   ; A4連打+C5
    .byte "CCCCGCCC"   ; G4連打+B4
    .byte "AAAAEAAA"   ; F4連打+A4
    .byte "DDDD@DDD"   ; G#4連打+E4
    .byte $0D
bgm_boss_2ch:
    .byte $02, "9 9 9 9 ", $03
    .byte $02, "7 7 7 7 ", $03
    .byte $02, "5 5 5 5 ", $03
    .byte $02, "4 4 4 4 ", $03
    .byte $0D

bgm_end_desc:
    .word bgm_end_name
    .byte 12
    .word bgm_end_1ch
    .byte 12
    .word bgm_end_2ch
bgm_end_name: .byte "04.EPILOGUE", 0
bgm_end_1ch:
    .byte "E < @ H    @ <  "
    .byte "< @ E H    E @  "
    .byte "A < @ E    @ <  "
    .byte "C > @ C    > @  "
    .byte $0D
bgm_end_2ch:
    .byte $02, "99999999", $03
    .byte $02, "00000000", $03   ; C3
    .byte $02, "55555555", $03
    .byte $02, "77777777", $03
    .byte $0D
