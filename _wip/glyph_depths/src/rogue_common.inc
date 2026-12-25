; ============================================================
; rogue.s - GLYPH DEPTHS 本体
; ダンジョン生成、視界、描画、ターン処理、戦闘、敵AIを持つ。
; 画面: 行0-1 HUD、行2-23 マップ(28x20、左余白2)、行24-25 メッセージ、
;       行26 ステータス、行29 操作説明。
; ============================================================

.include "constants.inc"
.include "ram.inc"

.import rng_next, rng_init
.import clear_nametable, draw_string, set_attr_game
.import vram_queue_put, vram_queue_clear
.import sound_play_sfx
.import sfx_hit_desc, sfx_hurt_desc, sfx_pickup_desc, sfx_potion_desc
.import sfx_stairs_desc, sfx_levelup_desc, sfx_death_desc, sfx_blast_desc
.import sfx_kill_desc, sfx_bump_desc
.import noise_play

.export rogue_new_game
.ifdef VIEW_3D
.export en_char_tbl, en_pal_tbl, it_char_tbl, bit_test
.export compute_visible, view_cell
.else
.export en_char_tbl, en_pal_tbl, bit_test
.endif
.export rogue_gen_floor
.export rogue_draw_screen
.ifdef VIEW_3D
.export rogue_draw_map
.endif
.export rogue_flush_hud
.export hud_prepare
.export rogue_try_move
.export rogue_wait_turn
.export rogue_use_potion
.export rogue_descend_check

.segment "RODATA"

; 敵: r=rat g=goblin s=skeleton o=orc T=troll D=dragon
en_char_tbl: .byte "rgsoTD"
en_pal_tbl:  .byte 1, 1, 2, 2, 3, 3   ; 種族ごとのスプライトパレット
en_hp_tbl:   .byte 4, 7, 10, 14, 22, 60
en_atk_tbl:  .byte 2, 3, 4, 5, 7, 9
en_def_tbl:  .byte 0, 0, 1, 1, 2, 3
en_xp_tbl:   .byte 1, 2, 3, 5, 8, 30
en_score_tbl:.byte 10, 20, 35, 50, 90, 200

it_char_tbl: .byte "!?/]$*&"

.segment "CODE"

; ent_set_x / ent_set_y / ent_set_item_type / ent_set_foe_type - 共通枠へ書く
; in: X=添字、A=値。他のフィールドは保つ。破壊: A
.proc ent_set_x
    and #ENT_COORD_MASK
    sta ent_tmp
    lda ent_x,x
    and #ENT_TYPE_MASK
    ora ent_tmp
    sta ent_x,x
    rts
.endproc

.proc ent_set_y
    and #ENT_COORD_MASK
    sta ent_tmp
    lda ent_y,x
    and #ENT_TYPE_MASK
    ora ent_tmp
    sta ent_y,x
    rts
.endproc

.proc ent_set_item_type
    asl a
    asl a
    asl a
    asl a
    asl a
    sta ent_tmp
    lda ent_x,x
    and #ENT_COORD_MASK
    ora ent_tmp
    sta ent_x,x
    lda ent_y,x
    ora #ENT_TYPE_MASK
    sta ent_y,x
    rts
.endproc

.proc ent_set_foe_type
    asl a
    asl a
    asl a
    asl a
    asl a
    sta ent_tmp
    lda ent_y,x
    and #ENT_COORD_MASK
    ora ent_tmp
    sta ent_y,x
    lda ent_x,x
    ora #ENT_TYPE_MASK
    sta ent_x,x
    rts
.endproc

; ent_clear - 枠を空きにする。in: X=添字。破壊: A
.proc ent_clear
    lda ent_x,x
    ora #ENT_TYPE_MASK
    sta ent_x,x
    lda ent_y,x
    ora #ENT_TYPE_MASK
    sta ent_y,x
    rts
.endproc

.segment "RODATA"

; 行オフセット (y*28)
row_off_lo:
    .byte 0,28,56,84,112,140,168,196,224,252
    .byte <280,<308,<336,<364,<392,<420,<448,<476,<504,<532
row_off_hi:
    .byte 0,0,0,0,0,0,0,0,0,0
    .byte >280,>308,>336,>364,>392,>420,>448,>476,>504,>532

bit_tbl: .byte 1,2,4,8,16,32,64,128

msg_tbl_lo:
    .byte <msg0,<msg1,<msg2,<msg3,<msg4,<msg5,<msg6,<msg7
    .byte <msg8,<msg9,<msg10,<msg11,<msg12,<msg13,<msg14,<msg15
    .byte <msg16,<msg17,<msg18,<msg19,<msg20,<msg21
msg_tbl_hi:
    .byte >msg0,>msg1,>msg2,>msg3,>msg4,>msg5,>msg6,>msg7
    .byte >msg8,>msg9,>msg10,>msg11,>msg12,>msg13,>msg14,>msg15
    .byte >msg16,>msg17,>msg18,>msg19,>msg20,>msg21

msg0:  .byte "THE GLYPH DEPTHS AWAIT.",0
msg1:  .byte "A WALL BLOCKS YOUR WAY.",0
msg2:  .byte "YOU HIT THE FOE!",0
msg3:  .byte "THE FOE FALLS!",0
msg4:  .byte "THE FOE HITS YOU!",0
msg5:  .byte "YOU DRINK A POTION.",0
msg6:  .byte "NO POTIONS LEFT!",0
msg7:  .byte "STAIRS. PRESS A TO DESCEND.",0
msg8:  .byte "YOU DESCEND DEEPER...",0
msg9:  .byte "PICKED UP A POTION.",0
msg10: .byte "A SCROLL OF BLASTING!",0
msg11: .byte "A BETTER SWORD! ATK UP.",0
msg12: .byte "BETTER ARMOR! DEF UP.",0
msg13: .byte "GOLD!",0
msg14: .byte "A GEM! SCORE UP.",0
msg15: .byte "THE AMULET OF GLYPHS!",0
msg16: .byte "LEVEL UP!",0
msg17: .byte "DRAGON BREATH!",0
msg18: .byte "YOU WAIT.",0
msg19: .byte "SOMETHING STIRS...",0
msg20: .byte "HP IS FULL.",0
msg21: .byte 0

str_controls:
.ifdef VIEW_3D
    .byte "UP/DN MOVE L/R TURN A WAIT B POT",0
.else
    .byte "DPAD MOVE A WAIT/STAIR B POTION",0
.endif

.segment "CODE"

; ------------------------------------------------------------
; rng_mod - 0..A-1 の乱数を返す
;   in: A = 法 (1以上)  out: A = 乱数
; 破壊: A, Y
; ------------------------------------------------------------
.proc rng_mod
    sta rng_mod_tmp
    jsr rng_next
@loop:
    cmp rng_mod_tmp
    bcc @done
    sec
    sbc rng_mod_tmp
    jmp @loop
@done:
    rts
.endproc

; ------------------------------------------------------------
; map_ptr_set - calc_x/calc_y のタイルへのポインタを map_ptr に作る
; 破壊: A, Y
; ------------------------------------------------------------
.proc map_ptr_set
    ldy calc_y
    lda row_off_lo,y
    clc
    adc calc_x
    sta map_ptr
    lda row_off_hi,y
    adc #>map_tiles
    sta map_ptr+1
    lda map_ptr
    clc
    adc #<map_tiles
    sta map_ptr
    bcc @done
    inc map_ptr+1
@done:
    rts
.endproc

; tile_at - calc_x/calc_y のタイルを A で返す。破壊: A, Y
.proc tile_at
    jsr map_ptr_set
    ldy #0
    lda (map_ptr),y
    and #TILE_MASK
    rts
.endproc

; set_tile - calc_x/calc_y に A のタイルを書く。破壊: A, Y
.proc set_tile
    sta calc_tmp
    jsr map_ptr_set
    lda calc_tmp
    ldy #0
    sta (map_ptr),y
    rts
.endproc

; ------------------------------------------------------------
; bit_index - calc_x/calc_y のビット位置を求める
;   out: calc_i = バイト添字, calc_j = ビットマスク
; 破壊: A, Y
; ------------------------------------------------------------
.proc bit_index
    ldy calc_y
    lda row_off_lo,y
    clc
    adc calc_x
    sta bit_byte
    lda row_off_hi,y
    adc #0
    sta calc_tmp
    ; calc_tmp:bit_byte を8で割る
    lsr calc_tmp
    ror bit_byte
    lsr calc_tmp
    ror bit_byte
    lsr calc_tmp
    ror bit_byte
    ; ビット = (y*28+x) & 7 = (y*4+x) & 7
    lda calc_y
    asl a
    asl a
    clc
    adc calc_x
    and #7
    tay
    lda bit_tbl,y
    sta bit_mask
    rts
.endproc

; bit_test - ptr0 のビット配列で calc_x/calc_y を調べる。out: A=0/非0。破壊: A, X, Y
.proc bit_test
    jsr bit_index
    ldy bit_byte
    lda (ptr0),y
    and bit_mask
    rts
.endproc

; bit_set - ptr0 のビット配列で calc_x/calc_y を立てる。破壊: A, X, Y
.proc bit_set
    jsr bit_index
    ldy bit_byte
    lda (ptr0),y
    ora bit_mask
    sta (ptr0),y
    rts
.endproc

; ------------------------------------------------------------
; rogue_new_game - 新規ゲームの初期化 (シードは呼び出し側で rng_init 済み)
; 破壊: A, X, Y
; ------------------------------------------------------------
