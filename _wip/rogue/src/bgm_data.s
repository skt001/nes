; ============================================================
; bgm_data.s - GLYPH DEPTHS BGM
; 記述子形式は sound.s 参照。$0D=ループ、空白=休符。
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
bgm_title_1ch:
    .byte "A E A c e c A E "
    .byte "F A F d f d F A "
    .byte "G B G d g d G B "
    .byte "A E A c e c A   "
    .byte $0D
bgm_title_2ch:
    .byte $02, "AAAAAAAA", $03
    .byte $02, "FFFFFFFF", $03
    .byte $02, "GGGGGGGG", $03
    .byte $02, "AAAAAAAA", $03
    .byte $0D

bgm_dungeon_desc:
    .word bgm_dungeon_name
    .byte 8
    .word bgm_dungeon_1ch
    .byte 8
    .word bgm_dungeon_2ch
bgm_dungeon_name: .byte "02.DEPTHS", 0
bgm_dungeon_1ch:
    .byte "A  C E  A  G E  "
    .byte "F  A c  F  E C  "
    .byte "D  F A  D  C A  "
    .byte "E  G B  e  B G  "
    .byte $0D
bgm_dungeon_2ch:
    .byte $02, "A A A A ", $03
    .byte $02, "F F F F ", $03
    .byte $02, "D D D D ", $03
    .byte $02, "E E E E ", $03
    .byte $0D

bgm_boss_desc:
    .word bgm_boss_name
    .byte 5
    .word bgm_boss_1ch
    .byte 5
    .word bgm_boss_2ch
bgm_boss_name: .byte "03.DRAGON", 0
bgm_boss_1ch:
    .byte "AAAAcAAA"
    .byte "GGGGbGGG"
    .byte "FFFFaFFF"
    .byte "EEEEGEEE"
    .byte $0D
bgm_boss_2ch:
    .byte $02, "A A A A ", $03
    .byte $02, "G G G G ", $03
    .byte $02, "F F F F ", $03
    .byte $02, "E E E E ", $03
    .byte $0D

bgm_end_desc:
    .word bgm_end_name
    .byte 12
    .word bgm_end_1ch
    .byte 12
    .word bgm_end_2ch
bgm_end_name: .byte "04.EPILOGUE", 0
bgm_end_1ch:
    .byte "C E G c    G E  "
    .byte "A c e a    e c  "
    .byte "F A c f    c A  "
    .byte "G B d g    d B  "
    .byte $0D
bgm_end_2ch:
    .byte $02, "CCCCCCCC", $03
    .byte $02, "AAAAAAAA", $03
    .byte $02, "FFFFFFFF", $03
    .byte $02, "GGGGGGGG", $03
    .byte $0D
