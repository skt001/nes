; ============================================================
; bgm_data.s - TRACKER タイトルBGM譜面 (ASCIIコード=MIDIノート番号)
;   参考: '0'=48(C3), '2'=50(D3), '4'=52(E3), '5'=53(F3), '7'=55(G3),
;         '9'=57(A3), '<'=60(C4), '>'=62(D4), '@'=64(E4), 'A'=65(F4),
;         'C'=67(G4), 'E'=69(A4), 'G'=71(B4), 'H'=72(C5), 'J'=74(D5),
;         'L'=76(E5), 'M'=77(F5), 'O'=79(G5)
; ============================================================

.export title_bgm_desc
.export title_bgm_name, title_bgm_1ch, title_bgm_2ch

.segment "RODATA"

; ---- タイトル曲 (チップチューン風アルペジオ・シンセループ) ----
title_bgm_desc:
    .word title_bgm_name
    .byte 7                 ; 1chテンポ
    .word title_bgm_1ch
    .byte 7                 ; 2chテンポ
    .word title_bgm_2ch

title_bgm_name:
    .byte "01.SYNTHLOOP", 0

title_bgm_1ch:
    .byte "<@CH<@CH", "<@CH<@CH"
    .byte "9<EH9<EH", "9<EH9<EH"
    .byte "59<A59<A", "59<A59<A"
    .byte "7;>C7;>C", "7;>C7;>C"
    .byte "L O L H ", "G H L O "
    .byte "E H E C ", "@ C E H "
    .byte "M H A E ", "H A M H "
    .byte "O M J C ", "G   O   "
    .byte $0D

title_bgm_2ch:
    .byte "0 0 7 0 ", "0 0 7 0 "
    .byte "9 9 4 9 ", "9 9 4 9 "
    .byte "5 5 0 5 ", "5 5 0 5 "
    .byte "7 7 2 7 ", "7 7 2 7 "
    .byte "0 7 0 7 ", "0 7 0 7 "
    .byte "9 4 9 4 ", "9 4 9 4 "
    .byte "5 0 5 0 ", "5 0 5 0 "
    .byte "7 2 7 2 ", "7   2   "
    .byte $0D
