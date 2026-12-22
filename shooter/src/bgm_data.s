; ============================================================
; bgm_data.s - STAR VECTOR BGM譜面 (ASCIIコード=MIDIノート番号)
;   参考: '0'=48(C3), '4'=52(E3), '7'=55(G3), '9'=57(A3),
;         '<'=60(C4), '@'=64(E4), 'C'=67(G4), 'E'=69(A4), 'H'=72(C5),
;         'L'=76(E5), 'O'=79(G5)
; ============================================================

.export bgm_title_desc, bgm_stage_desc, bgm_boss_desc, bgm_go_desc
.export bgm_title_name, bgm_stage_name, bgm_boss_name, bgm_go_name
.export bgm_title_1ch, bgm_title_2ch, bgm_stage_1ch, bgm_stage_2ch
.export bgm_boss_1ch, bgm_boss_2ch, bgm_go_1ch, bgm_go_2ch

.segment "RODATA"

; ---- TITLE BGM (ミステリアス＆キャッチーな宇宙イントロ) ----
bgm_title_1ch:
    .byte "E H L H E C @ C "
    .byte "F I M I F D A D "
    .byte "E H L H O M L H "
    .byte "G K N K G E C B "
    .byte $0D

bgm_title_2ch:
    .byte $02, "99999999", $03, $02, "99999999", $03
    .byte $02, "::::::::", $03, $02, ";;;;;;;;", $03
    .byte $02, "99999999", $03, $02, "<<<<>>>>", $03
    .byte $02, "77777777", $03, $02, "88888888", $03
    .byte $0D

; ---- STAGE BGM (疾走感のある縦STGテーマ) ----
bgm_stage_1ch:
    .byte "EH HE C@E H L H "
    .byte "FI IF D@F M I F "
    .byte "GJ JG EAG N K G "
    .byte "HK KH FEH L K I "
    .byte "L O L H E H L H "
    .byte "M P M I F I M I "
    .byte "N Q N K G K N K "
    .byte "O M L H G E C E "
    .byte $0D

bgm_stage_2ch:
    .byte "9E9E9E9E", "9E9E9E9E"
    .byte ":F:F:F:F", ":F:F:F:F"
    .byte ";G;G;G;G", ";G;G;G;G"
    .byte "<H<H<H<H", "8E8E8E8E"
    .byte "9E9E9E9E", "9E9E9E9E"
    .byte ":F:F:F:F", ":F:F:F:F"
    .byte ";G;G;G;G", ";G;G;G;G"
    .byte "<H<H<H<H", "8E8E8E8E"
    .byte $0D

; ---- BOSS BGM (緊迫感のある高速アルペジオ) ----
bgm_boss_1ch:
    .byte "E E H E I E H E "
    .byte "F F I F J F I F "
    .byte "E E H E L E H E "
    .byte "G G J G I G F E "
    .byte "O N M L K J I H "
    .byte "E F G H I J K L "
    .byte $0D

bgm_boss_2ch:
    .byte "99E99E99", "99E99E99"
    .byte "::F::F::", "::F::F::"
    .byte "99E99E99", ";;G;;G;;"
    .byte "88E88E88", "88E88E88"
    .byte "9999::::", ";;;;<<<<"
    .byte "99E99E99", "88E88E88"
    .byte $0D

; ---- GAME OVER ジングル (終端 $00) ----
bgm_go_1ch:
    .byte "L J H F E  D  ", $02, "CCC", $03, $00

bgm_go_2ch:
    .byte "E C @ < 9  8  ", $02, "777", $03, $00

; ---- 記述子(タイトル・テンポ・譜面。形式はsound.s参照) ----

bgm_title_name:
    .byte "01.TITLE", 0
bgm_title_desc:
    .word bgm_title_name
    .byte 10
    .word bgm_title_1ch
    .byte 10
    .word bgm_title_2ch

bgm_stage_name:
    .byte "02.STAGE", 0
bgm_stage_desc:
    .word bgm_stage_name
    .byte 7
    .word bgm_stage_1ch
    .byte 7
    .word bgm_stage_2ch

bgm_boss_name:
    .byte "03.BOSS", 0
bgm_boss_desc:
    .word bgm_boss_name
    .byte 5
    .word bgm_boss_1ch
    .byte 5
    .word bgm_boss_2ch

bgm_go_name:
    .byte "04.GAMEOVER", 0
bgm_go_desc:
    .word bgm_go_name
    .byte 12
    .word bgm_go_1ch
    .byte 12
    .word bgm_go_2ch
