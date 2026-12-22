; ============================================================
; sfx_data.s - STAR VECTOR 効果音譜面 (Pulse2)
; ============================================================

.export sfx_shot_desc, sfx_hit_desc, sfx_power_desc, sfx_bomb_desc
.export sfx_warn_desc, sfx_clear_desc, sfx_hurt_desc
.export sfx_shot_name, sfx_hit_name, sfx_power_name, sfx_bomb_name
.export sfx_warn_name, sfx_clear_name, sfx_hurt_name
.export sfx_shot, sfx_hit, sfx_power, sfx_bomb, sfx_warn, sfx_clear, sfx_hurt

.segment "RODATA"

; ショット (短く軽快なレーザー)
sfx_shot:
    .byte "XPH", $00

; 命中 tick
sfx_hit:
    .byte "LJ", $00

; パワーアップ (上昇アルペジオ)
sfx_power:
    .byte "HJLMOQ", $00

; ボム発動 (重厚な下降スイープ)
sfx_bomb:
    .byte "OMKJIGEC@=<9", $00

; ボス警告 (サイレン)
sfx_warn:
    .byte "OL OL OL OL", $00

; ステージクリア (ファンファーレ)
sfx_clear:
    .byte "H H H L ", $02, "OOOO", $03, $00

; 被弾アラーム
sfx_hurt:
    .byte "QNLJHECA", $00

; ---- 記述子(タイトル・テンポ・優先度・譜面。形式はsound.s参照) ----
; 優先度: 1=shot, 2=hit, 3=power/bomb/warn/hurt/clear

sfx_shot_name:
    .byte "01.SHOT", 0
sfx_shot_desc:
    .word sfx_shot_name
    .byte 2, 1
    .word sfx_shot

sfx_hit_name:
    .byte "01.HIT", 0
sfx_hit_desc:
    .word sfx_hit_name
    .byte 2, 2
    .word sfx_hit

sfx_power_name:
    .byte "01.POWER", 0
sfx_power_desc:
    .word sfx_power_name
    .byte 3, 3
    .word sfx_power

sfx_bomb_name:
    .byte "01.BOMB", 0
sfx_bomb_desc:
    .word sfx_bomb_name
    .byte 3, 3
    .word sfx_bomb

sfx_warn_name:
    .byte "01.WARN", 0
sfx_warn_desc:
    .word sfx_warn_name
    .byte 5, 3
    .word sfx_warn

sfx_clear_name:
    .byte "01.CLEAR", 0
sfx_clear_desc:
    .word sfx_clear_name
    .byte 5, 3
    .word sfx_clear

sfx_hurt_name:
    .byte "01.HURT", 0
sfx_hurt_desc:
    .word sfx_hurt_name
    .byte 3, 3
    .word sfx_hurt
