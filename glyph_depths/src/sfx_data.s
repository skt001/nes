; ============================================================
; sfx_data.s - GLYPH DEPTHS 効果音
; 記述子形式は sound.s 参照。$00=終端。
; ============================================================

.export sfx_hit_desc, sfx_hurt_desc, sfx_pickup_desc, sfx_potion_desc
.export sfx_stairs_desc, sfx_levelup_desc, sfx_death_desc, sfx_blast_desc
.export sfx_kill_desc, sfx_bump_desc, sfx_cursor_desc

.segment "RODATA"

.macro SFX desc, name, tempo, prio, score
desc:
    .word name
    .byte tempo
    .byte prio
    .word score
.endmacro

SFX sfx_hit_desc, sfx_hit_name, 2, 1, sfx_hit
sfx_hit_name: .byte "01.HIT", 0
sfx_hit: .byte $02, "EC@<", $03, $00

SFX sfx_hurt_desc, sfx_hurt_name, 2, 2, sfx_hurt
sfx_hurt_name: .byte "02.HURT", 0
sfx_hurt: .byte $02, "@<;9", $03, $00

SFX sfx_pickup_desc, sfx_pickup_name, 3, 1, sfx_pickup
sfx_pickup_name: .byte "03.PICKUP", 0
sfx_pickup: .byte "<@E", $00

SFX sfx_potion_desc, sfx_potion_name, 4, 2, sfx_potion
sfx_potion_name: .byte "04.POTION", 0
sfx_potion: .byte "<@EH", $00

SFX sfx_stairs_desc, sfx_stairs_name, 4, 2, sfx_stairs
sfx_stairs_name: .byte "05.STAIRS", 0
sfx_stairs: .byte "H@<9", $00

SFX sfx_levelup_desc, sfx_levelup_name, 4, 3, sfx_levelup
sfx_levelup_name: .byte "06.LEVELUP", 0
sfx_levelup: .byte "<@EH L", $00

SFX sfx_death_desc, sfx_death_name, 6, 3, sfx_death
sfx_death_name: .byte "07.DEATH", 0
sfx_death: .byte $02, "E@<;9", $03, $00

SFX sfx_blast_desc, sfx_blast_name, 2, 3, sfx_blast
sfx_blast_name: .byte "08.BLAST", 0
sfx_blast: .byte $02, "LJHGE@<9", $03, $00

SFX sfx_kill_desc, sfx_kill_name, 3, 2, sfx_kill
sfx_kill_name: .byte "09.KILL", 0
sfx_kill: .byte $02, "HE@<9", $03, "E", $00

SFX sfx_bump_desc, sfx_bump_name, 3, 1, sfx_bump
sfx_bump_name: .byte "10.BUMP", 0
sfx_bump: .byte $02, ";;", $03, $00

SFX sfx_cursor_desc, sfx_cursor_name, 2, 1, sfx_cursor
sfx_cursor_name: .byte "11.CURSOR", 0
sfx_cursor: .byte "LH", $00
