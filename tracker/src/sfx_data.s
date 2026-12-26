; ============================================================
; sfx_data.s - TRACKER 効果音譜面 (Pulse2)
; ============================================================

.export sfx_start_desc, sfx_ch_desc, sfx_del_desc
.export sfx_start_name, sfx_ch_name, sfx_del_name
.export sfx_start, sfx_ch, sfx_del

.segment "RODATA"

; タイトル開始確認チャイム
sfx_start:
    .byte "HLOQ", $00

; チャンネル切替クリック
sfx_ch:
    .byte "HL", $00

; ノート削除ティック
sfx_del:
    .byte "@<", $00

; ---- 記述子(タイトル・テンポ・優先度・譜面。形式はsound.s参照) ----

sfx_start_name:
    .byte "01.START", 0
sfx_start_desc:
    .word sfx_start_name
    .byte 3, 2
    .word sfx_start

sfx_ch_name:
    .byte "02.CH", 0
sfx_ch_desc:
    .word sfx_ch_name
    .byte 2, 1
    .word sfx_ch

sfx_del_name:
    .byte "03.DEL", 0
sfx_del_desc:
    .word sfx_del_name
    .byte 2, 1
    .word sfx_del
