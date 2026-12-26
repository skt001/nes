; ============================================================
; sfx_data.s - BLACKJACK 効果音譜面 (Pulse2)
; ============================================================

.export sfx_deal_desc, sfx_stand_desc, sfx_win_desc, sfx_lose_desc
.export sfx_push_desc, sfx_bj_desc, sfx_start_desc
.export sfx_deal_name, sfx_stand_name, sfx_win_name, sfx_lose_name
.export sfx_push_name, sfx_bj_name, sfx_start_name
.export sfx_deal, sfx_stand, sfx_win, sfx_lose, sfx_push, sfx_bj, sfx_start

.segment "RODATA"

; カード配布・ヒット (短く軽快なスナップ)
sfx_deal:
    .byte "OH", $00

; スタンド (落ち着いた2音確認)
sfx_stand:
    .byte "CH", $00

; 勝利 (明るい上昇アルペジオ)
sfx_win:
    .byte "HLOQ", $00

; 敗北/バースト (短い下降音)
sfx_lose:
    .byte "EC@<", $00

; 引き分け (ニュートラルな同音2回)
sfx_push:
    .byte "C C", $00

; ナチュラルブラックジャック (華やかなジャックポットファンファーレ)
sfx_bj:
    .byte "H L O ", $02, "QQ", $03, " O ", $02, "QQQQ", $03, $00

; タイトル開始確認音
sfx_start:
    .byte "HLO", $00

; ---- 記述子(タイトル・テンポ・優先度・譜面。形式はsound.s参照) ----
; 優先度: 1=deal/stand, 2=win/lose/push/start, 3=blackjack

sfx_deal_name:
    .byte "01.DEAL", 0
sfx_deal_desc:
    .word sfx_deal_name
    .byte 2, 1
    .word sfx_deal

sfx_stand_name:
    .byte "02.STAND", 0
sfx_stand_desc:
    .word sfx_stand_name
    .byte 3, 1
    .word sfx_stand

sfx_win_name:
    .byte "03.WIN", 0
sfx_win_desc:
    .word sfx_win_name
    .byte 4, 2
    .word sfx_win

sfx_lose_name:
    .byte "04.LOSE", 0
sfx_lose_desc:
    .word sfx_lose_name
    .byte 4, 2
    .word sfx_lose

sfx_push_name:
    .byte "05.PUSH", 0
sfx_push_desc:
    .word sfx_push_name
    .byte 4, 2
    .word sfx_push

sfx_bj_name:
    .byte "06.BJ", 0
sfx_bj_desc:
    .word sfx_bj_name
    .byte 3, 3
    .word sfx_bj

sfx_start_name:
    .byte "07.START", 0
sfx_start_desc:
    .word sfx_start_name
    .byte 3, 2
    .word sfx_start
