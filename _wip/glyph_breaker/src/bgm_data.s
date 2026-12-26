; ============================================================
; bgm_data.s - GLYPH BREAKER BGM譜面
;   1ch: メロディ (Pulse1)
;   2ch: ベース/アルペジオ (Pulse2)
;   ASCIIコード = MIDIノート番号 (60='<'=C4, 72='H'=C5, 48='0'=C3)
; ============================================================

.export game_bgm_desc, title_bgm_desc
.export game_bgm_name, game_bgm_1ch, game_bgm_2ch
.export title_bgm_name, title_bgm_1ch, title_bgm_2ch

.segment "RODATA"

; ゲーム中BGM (軽快な16分風アルペジオ・アップビート)
game_bgm_desc:
    .word game_bgm_name
    .byte 9                 ; 1chテンポ
    .word game_bgm_1ch
    .byte 9                 ; 2chテンポ
    .word game_bgm_2ch

game_bgm_name:
    .byte "01.GLYPH", 0

game_bgm_1ch:
    ; C major -> A minor -> F major -> G major (明るくてノリの良いメロディ)
    .byte "H O L O H O L J "
    .byte "Q O E O Q L J H "
    .byte "M Q M O L J H J "
    .byte "O J G J O   L   "
    .byte $0D

game_bgm_2ch:
    ; バウンシーなオクターブベース
    .byte "0<7<0<7<0<7<0<7<"
    .byte "9E4E9E4E9E4E9E4E"
    .byte "5A0A5A0A5A0A5A0A"
    .byte "7C;C7C;C7C;C7   "
    .byte $0D

; タイトルBGM (少しゆったりしたアーケード風)
title_bgm_desc:
    .word title_bgm_name
    .byte 12
    .word title_bgm_1ch
    .byte 12
    .word title_bgm_2ch

title_bgm_name:
    .byte "02.TITLE", 0

title_bgm_1ch:
    .byte "C E G H G E C   "
    .byte "E G H J H G E   "
    .byte "A H J L J H A   "
    .byte "G J L O   L J H "
    .byte $0D

title_bgm_2ch:
    .byte "0 7 < 7 0 7 < 7 "
    .byte "9 4 E 4 9 4 E 4 "
    .byte "5 0 A 0 5 0 A 0 "
    .byte "7 ; C ; 7 ; C   "
    .byte $0D
