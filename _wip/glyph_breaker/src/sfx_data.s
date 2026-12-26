; ============================================================
; sfx_data.s - GLYPH BREAKER 効果音譜面
; 優先度が大きいほど強い。再生中の優先度未満の要求は無視される。
; ============================================================

.export sfx_wall_desc, sfx_paddle_desc, sfx_chip_desc
.export sfx_brick_desc, sfx_power_desc, sfx_miss_desc, sfx_clear_desc

.segment "RODATA"

; 壁バウンス (優先度1)
sfx_wall_desc:
    .word sfx_wall_name
    .byte 2
    .byte 1
    .word sfx_wall

sfx_wall_name:
    .byte "WALL", 0

sfx_wall:
    .byte "86"
    .byte $00

; パドルヒット (優先度2)
sfx_paddle_desc:
    .word sfx_paddle_name
    .byte 2
    .byte 2
    .word sfx_paddle

sfx_paddle_name:
    .byte "PADDLE", 0

sfx_paddle:
    .byte "CEH"
    .byte $00

; 耐久ブロック ヒビ割れ (優先度2)
sfx_chip_desc:
    .word sfx_chip_name
    .byte 2
    .byte 2
    .word sfx_chip

sfx_chip_name:
    .byte "CHIP", 0

sfx_chip:
    .byte "J7"
    .byte $00

; ブロック破壊 (優先度3)
sfx_brick_desc:
    .word sfx_brick_name
    .byte 2
    .byte 3
    .word sfx_brick

sfx_brick_name:
    .byte "BRICK", 0

sfx_brick:
    .byte "HLOT"
    .byte $00

; パワーアップ取得 (優先度4)
sfx_power_desc:
    .word sfx_power_name
    .byte 3
    .byte 4
    .word sfx_power

sfx_power_name:
    .byte "POWER", 0

sfx_power:
    .byte "CHLOT"
    .byte $00

; ミス (優先度5)
sfx_miss_desc:
    .word sfx_miss_name
    .byte 4
    .byte 5
    .word sfx_miss

sfx_miss_name:
    .byte "MISS", 0

sfx_miss:
    .byte "CA<:74"
    .byte $00

; ステージクリア (優先度6)
sfx_clear_desc:
    .word sfx_clear_name
    .byte 4
    .byte 6
    .word sfx_clear

sfx_clear_name:
    .byte "CLEAR", 0

sfx_clear:
    .byte "HLO"
    .byte $02
    .byte "TTTT"
    .byte $03
    .byte $00
