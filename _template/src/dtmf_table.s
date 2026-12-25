; ============================================================
; dtmf_table.s - DTMFのキー配置と、各周波数群のPulseタイマ値の表
; tools/gen_dtmf_table.py により自動生成。手編集しないこと。
; タイマ値は255以下のため、上位bitは常に0である。
; ============================================================

.export dtmf_key_char, dtmf_row_timer, dtmf_col_timer

.segment "RODATA"

; キーの文字。添字は 行*4+列。
dtmf_key_char:
    .byte "123A456B789C*0#D"

; 行(低群 697 / 770 / 852 / 941 Hz)のタイマ値
dtmf_row_timer:
    .byte $9F, $90, $82, $76

; 列(高群 1209 / 1336 / 1477 / 1633 Hz)のタイマ値
dtmf_col_timer:
    .byte $5C, $53, $4B, $44
