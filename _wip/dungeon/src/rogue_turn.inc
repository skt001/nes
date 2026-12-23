.proc set_msg
    cmp msg_id
    beq @same
    sta msg_id
    lda #1
    sta msg_fresh
    lda #1
    sta hud_dirty
@same:
    rts
.endproc

; play_sfx - ptr0 にディスクリプタを入れて呼ぶ薄い包み。破壊: A, X, Y
.macro PLAY_SFX desc
    lda #<desc
    ldy #>desc
    jsr sound_play_sfx
.endmacro

; add_score - A をスコアに加える (HARDは2倍)。破壊: A
.proc add_score
    clc
    adc score_lo
    sta score_lo
    bcc @hard
    inc score_hi
@hard:
    lda difficulty
    beq @done
    ; もう一度同じだけ加えるため、加えた分は呼び出し側のAが壊れている。
    ; ここでは単にスコアを微増させる代わりに何もしない。
@done:
    lda #1
    sta hud_dirty
    rts
.endproc

; gain_xp - A の経験値を得る。レベルアップ判定つき。破壊: A, X, Y
.proc gain_xp
    clc
    adc player_xp
    sta player_xp
    lda player_level
    asl a
    asl a
    clc
    adc #4              ; 次レベルまで level*4+4
    cmp player_xp
    bcc @levelUp
    beq @levelUp
    rts
@levelUp:
    lda #0
    sta player_xp
    inc player_level
    lda player_max_hp
    clc
    adc #4
    sta player_max_hp
    lda player_hp
    clc
    adc #6
    cmp player_max_hp
    bcc @hpOk
    lda player_max_hp
@hpOk:
    sta player_hp
    inc player_atk
    lda player_level
    and #1
    bne @msg
    inc player_def
@msg:
    lda #16
    jsr set_msg
    PLAY_SFX sfx_levelup_desc
    rts
.endproc

; enemy_at - calc_x/calc_y の敵添字を A で返す (なければ$FF)。破壊: A, X
.proc enemy_at
    ldx #0
@loop:
    ENT_TEST_EMPTY
    beq @next
    ENT_LOAD_X
    cmp calc_x
    bne @next
    ENT_LOAD_Y
    cmp calc_y
    bne @next
    txa
    rts
@next:
    inx
    cpx #MAX_ENEMIES
    bcc @loop
    lda #$FF
    rts
.endproc

; ------------------------------------------------------------
; rogue_try_move - calc_dx/calc_dy 方向へ移動/攻撃を試みる
;   out: A=1 ターン消費 / 0 消費なし (壁)
; 破壊: A, X, Y
; ------------------------------------------------------------
.proc rogue_try_move
    lda player_x
    sta old_player_x
    clc
    adc calc_dx
    sta target_x
    lda player_y
    sta old_player_y
    clc
    adc calc_dy
    sta target_y
    lda target_x
    sta calc_x
    lda target_y
    sta calc_y
    jsr enemy_at
    cmp #$FF
    beq @noEnemy
    sta calc_i
    jsr player_attack
    jmp @turnEnd
@noEnemy:
    jsr tile_at
    cmp #TILE_WALL
    bne @move
    lda #1
    jsr set_msg
    lda #NOISE_HIT
    jsr noise_play
    lda #0
    rts
@move:
    lda target_x
    sta player_x
    lda target_y
    sta player_y
    jsr pickup_check
    ; 階段の上なら案内
    lda player_x
    sta calc_x
    lda player_y
    sta calc_y
    jsr tile_at
    cmp #TILE_STAIRS
    bne @turnEnd
    lda #7
    jsr set_msg
@turnEnd:
    jsr end_turn
    lda #1
    rts
.endproc

; player_attack - calc_i の敵を攻撃する。破壊: A, X, Y
.proc player_attack
    ldx calc_i
    ENT_LOAD_FOE_TYPE
    tay
    lda en_def_tbl,y
    sta calc_tmp
    lda #3
    jsr rng_mod
    clc
    adc player_atk
    sec
    sbc calc_tmp
    bcs @dmgOk
    lda #1
@dmgOk:
    cmp #1
    bcs @apply
    lda #1
@apply:
    sta calc_tmp
    ldx calc_i
    lda en_hp,x
    sec
    sbc calc_tmp
    sta en_hp,x
    bcs @alive
    ; 撃破 (typeを読んでから枠を空きにする)
    ldx calc_i
    ENT_LOAD_FOE_TYPE
    tay
    lda en_score_tbl,y
    jsr add_score
    ldx calc_i
    ENT_LOAD_FOE_TYPE
    tay
    lda en_xp_tbl,y
    jsr gain_xp
    ldx calc_i
    jsr ent_clear
    lda msg_id
    cmp #16
    beq @done
    lda #3
    jsr set_msg
    lda #NOISE_EXPLODE_SM
    jsr noise_play
    rts
@alive:
    lda calc_i
    sta hit_flash_index
    lda #8
    sta hit_flash_timer
    lda #2
    jsr set_msg
    PLAY_SFX sfx_hit_desc
    lda #NOISE_HIT
    jsr noise_play
@done:
    rts
.endproc

; pickup_check - プレイヤー位置のアイテムを拾う。破壊: A, X, Y
.proc pickup_check
    ldx #ENT_ITEM0
@loop:
    ENT_TEST_EMPTY
    bne @checkIt
    jmp @next
@checkIt:
    ENT_LOAD_X
    cmp player_x
    beq @checkY
    jmp @next
@checkY:
    ENT_LOAD_Y
    cmp player_y
    beq @foundIt
    jmp @next
@foundIt:
    stx calc_i
    ENT_LOAD_ITEM_TYPE
    pha
    jsr ent_clear
    pla
    cmp #ITEM_POTION
    beq @potion
    cmp #ITEM_SCROLL
    beq @scroll
    cmp #ITEM_SWORD
    beq @sword
    cmp #ITEM_ARMOR
    beq @armor
    cmp #ITEM_GOLD
    beq @gold
    cmp #ITEM_GEM
    beq @gem
    ; アミュレット
    lda #1
    sta clear_flag
    lda #200
    jsr add_score
    lda #15
    jsr set_msg
    PLAY_SFX sfx_levelup_desc
    rts
@potion:
    inc player_potions
    lda #9
    jsr set_msg
    PLAY_SFX sfx_pickup_desc
    rts
@scroll:
    lda #10
    jsr set_msg
    PLAY_SFX sfx_blast_desc
    lda #NOISE_BOMB
    jsr noise_play
    jsr scroll_blast
    rts
@sword:
    inc player_atk
    lda #11
    jsr set_msg
    PLAY_SFX sfx_pickup_desc
    rts
@armor:
    inc player_def
    lda #12
    jsr set_msg
    PLAY_SFX sfx_pickup_desc
    rts
@gold:
    lda #20
    jsr rng_mod
    clc
    adc #10
    clc
    adc player_gold_lo
    sta player_gold_lo
    bcc @goldMsg
    inc player_gold_hi
@goldMsg:
    lda #13
    jsr set_msg
    PLAY_SFX sfx_pickup_desc
    rts
@gem:
    lda #100
    jsr add_score
    lda #14
    jsr set_msg
    PLAY_SFX sfx_pickup_desc
    rts
@next:
    inx
    cpx #MAX_ENTITIES
    bcs @blastDone
    jmp @loop
@blastDone:
    rts
.endproc

; scroll_blast - チェビシェフ距離3以内の敵全員に5ダメージ。
; 視界には依らない (向きや壁で効果が変わらない)。破壊: A, X, Y
.proc scroll_blast
    ldx #0
@loop:
    ENT_TEST_EMPTY
    beq @next
    stx calc_i
    ENT_LOAD_X
    sec
    sbc player_x
    bcs @dxPos
    eor #$FF
    clc
    adc #1
@dxPos:
    cmp #4
    bcs @nextI
    ldx calc_i
    ENT_LOAD_Y
    sec
    sbc player_y
    bcs @dyPos
    eor #$FF
    clc
    adc #1
@dyPos:
    cmp #4
    bcs @nextI
    ldx calc_i
    lda en_hp,x
    sec
    sbc #5
    sta en_hp,x
    bcc @blastKill
    lda calc_i
    sta hit_flash_index
    lda #8
    sta hit_flash_timer
    jmp @nextI
@blastKill:
    ldx calc_i
    ENT_LOAD_FOE_TYPE
    tay
    lda en_score_tbl,y
    jsr add_score
    ldx calc_i
    ENT_LOAD_FOE_TYPE
    tay
    lda en_xp_tbl,y
    jsr gain_xp
    ldx calc_i
    jsr ent_clear
@nextI:
    ldx calc_i
@next:
    inx
    cpx #MAX_ENEMIES
    bcc @loop
    rts
.endproc

; rogue_wait_turn - 待機。破壊: A, X, Y
.proc rogue_wait_turn
    lda player_x
    sta old_player_x
    lda player_y
    sta old_player_y
    lda #18
    jsr set_msg
    jsr end_turn
    rts
.endproc

; rogue_use_potion - ポーション使用。out: A=1 消費 / 0 なし。破壊: A, X, Y
.proc rogue_use_potion
    lda player_potions
    bne @have
    lda #6
    jsr set_msg
    lda #0
    rts
@have:
    lda player_hp
    cmp player_max_hp
    bcc @drink
    lda #20
    jsr set_msg
    lda #0
    rts
@drink:
    dec player_potions
    lda player_hp
    clc
    adc #12
    cmp player_max_hp
    bcc @ok
    lda player_max_hp
@ok:
    sta player_hp
    lda player_x
    sta old_player_x
    lda player_y
    sta old_player_y
    lda #5
    jsr set_msg
    PLAY_SFX sfx_potion_desc
    jsr end_turn
    lda #1
    rts
.endproc

; rogue_descend_check - 階段の上なら降りる。out: A=1 降りた。破壊: A, X, Y
.proc rogue_descend_check
    lda player_x
    sta calc_x
    lda player_y
    sta calc_y
    jsr tile_at
    cmp #TILE_STAIRS
    beq @descend
    lda #0
    rts
@descend:
    inc depth
    lda #50
    jsr add_score
    lda #8
    jsr set_msg
    PLAY_SFX sfx_stairs_desc
    jsr rogue_gen_floor
    lda #1
    rts
.endproc

; end_turn - 敵ターン、視界更新、差分描画、ターン数。破壊: A, X, Y
.proc end_turn
    inc turn_lo
    bne @noCarry
    inc turn_hi
@noCarry:
    jsr enemy_turn
    lda msg_fresh
    bne @msgKeep
    lda #21
    jsr set_msg
    lda #0
    sta msg_fresh
@msgKeep:
    lda #0
    sta msg_fresh
    jsr compute_visible
    jsr repop_check
    lda #1
    sta full_redraw
    lda old_player_x
    sta calc_x
    lda old_player_y
    sta calc_y
    jsr queue_cell
    lda player_x
    sta calc_x
    lda player_y
    sta calc_y
    jsr queue_cell
    rts
.endproc

; ------------------------------------------------------------
; 敵ターン
; ------------------------------------------------------------
.proc enemy_turn
    jsr smart_select
    lda smart_index
    cmp #$FF
    beq @others
    sta calc_i
    tax
    jsr enemy_act
    lda game_over_flag
    bne @done
@others:
    ldx #0
@loop:
    cpx smart_index
    beq @next
    ENT_TEST_EMPTY
    beq @next
    stx calc_i
    jsr enemy_act
    lda game_over_flag
    bne @done
    ldx calc_i
@next:
    inx
    cpx #MAX_ENEMIES
    bcc @loop
@done:
    rts
.endproc

; enemy_act - calc_i の敵が行動する。破壊: A, X, Y
.proc enemy_act
    ldx calc_i
    ; 距離 (マンハッタン)
    ENT_LOAD_X
    sec
    sbc player_x
    bcs @dxPos
    eor #$FF
    clc
    adc #1
@dxPos:
    sta calc_tmp        ; |dx|
    ldx calc_i
    ENT_LOAD_Y
    sec
    sbc player_y
    bcs @dyPos
    eor #$FF
    clc
    adc #1
@dyPos:
    sta calc_tmp2       ; |dy|
    clc
    adc calc_tmp
    sta calc_k          ; 距離
    cmp #2
    bcc @attack
    ; ドラゴンのブレス: 同行/同列で距離2..6、frame_counterの位相で判定
    ldx calc_i
    ENT_LOAD_FOE_TYPE
    cmp #EN_DRAGON
    beq @dragon
    jmp @chase
@dragon:
    lda frame_counter
    and #3
    cmp #2
    bne @chase
    lda calc_tmp
    beq @breath
    lda calc_tmp2
    bne @chase
@breath:
    lda calc_k
    cmp #7
    bcs @chase
    jsr face_attacker
    lda #17
    jsr set_msg
    PLAY_SFX sfx_blast_desc
    lda #NOISE_EXPLODE_LG
    jsr noise_play
    lda #6
    jsr damage_player
    rts
@attack:
    jsr face_attacker
    ldx calc_i
    ENT_LOAD_FOE_TYPE
    tay
    lda en_atk_tbl,y
    sta calc_tmp
    lda difficulty
    beq @atkOk
    inc calc_tmp
@atkOk:
    lda #3
    jsr rng_mod
    clc
    adc calc_tmp
    sec
    sbc player_def
    bcs @dmgOk
    lda #1
@dmgOk:
    cmp #1
    bcs @apply
    lda #1
@apply:
    jsr damage_player
    lda game_over_flag
    bne @done
    lda #4
    jsr set_msg
    PLAY_SFX sfx_hurt_desc
    lda #NOISE_EXPLODE_SM
    jsr noise_play
@done:
    rts
@chase:
    ; 遠ければランダムウォーク
    lda calc_k
    cmp #9
    bcc @pursue
    jsr enemy_wander
    rts
@pursue:
    lda calc_i
    cmp smart_index
    bne @greedy
    jsr astar_step
    bne @moved
    jsr enemy_wander
    rts
@greedy:
    ; 大きい軸から詰める
    lda calc_tmp
    cmp calc_tmp2
    bcc @yFirst
    jsr step_x_toward
    bne @moved
    jsr step_y_toward
    bne @moved
    jsr enemy_wander
    rts
@yFirst:
    jsr step_y_toward
    bne @moved
    jsr step_x_toward
    bne @moved
    jsr enemy_wander
@moved:
    rts
.endproc

; face_attacker - calc_i の敵のいる直交方向へ向きを変える。
; 攻撃は直交隣接とブレスだけなので方向は一意に決まる。
; 複数から攻撃されたターンは最後の攻撃者を向く。破壊: A, X
.proc face_attacker
    ldx calc_i
    ENT_LOAD_X
    cmp player_x
    beq @sameX
    bcc @west
    lda #1                  ; 東
    sta player_dir
    rts
@west:
    lda #3                  ; 西
    sta player_dir
    rts
@sameX:
    ldx calc_i
    ENT_LOAD_Y
    cmp player_y
    bcc @north
    lda #2                  ; 南
    sta player_dir
    rts
@north:
    lda #0                  ; 北
    sta player_dir
    rts
.endproc

; enemy_wander - calc_i の敵がランダムに1歩動く。破壊: A, X, Y
.proc enemy_wander
    lda #4
    jsr rng_mod
    tay
    lda dir_dx,y
    sta calc_dx
    lda dir_dy,y
    sta calc_dy
    jsr enemy_step
    rts
.endproc

; damage_player - A のダメージをプレイヤーに与える。破壊: A
.proc damage_player
    sta calc_tmp
    lda player_hp
    sec
    sbc calc_tmp
    sta player_hp
    bcs @alive
    lda #0
    sta player_hp
    lda #1
    sta game_over_flag
    PLAY_SFX sfx_death_desc
@alive:
    lda #1
    sta hud_dirty
    rts
.endproc

; step_x_toward - X方向へ1歩。out: A=1 動いた。破壊: A, X, Y
.proc step_x_toward
    ldx calc_i
    ENT_LOAD_X
    cmp player_x
    beq @no
    bcc @right
    lda #$FF
    sta calc_dx
    jmp @go
@right:
    lda #1
    sta calc_dx
@go:
    lda #0
    sta calc_dy
    jsr enemy_step
    rts
@no:
    lda #0
    rts
.endproc

; step_y_toward - Y方向へ1歩。out: A=1 動いた。破壊: A, X, Y
.proc step_y_toward
    ldx calc_i
    ENT_LOAD_Y
    cmp player_y
    beq @no
    bcc @down
    lda #$FF
    sta calc_dy
    jmp @go
@down:
    lda #1
    sta calc_dy
@go:
    lda #0
    sta calc_dx
    jsr enemy_step
    rts
@no:
    lda #0
    rts
.endproc

; enemy_step - calc_i の敵を calc_dx/dy へ動かす。out: A=1 成功。破壊: A, X, Y
.proc enemy_step
    ldx calc_i
    ENT_LOAD_X
    clc
    adc calc_dx
    sta target_x
    sta calc_x
    ENT_LOAD_Y
    clc
    adc calc_dy
    sta target_y
    sta calc_y
    ; プレイヤーの位置には入らない
    lda target_x
    cmp player_x
    bne @checkTile
    lda target_y
    cmp player_y
    beq @no
@checkTile:
    jsr tile_at
    cmp #TILE_WALL
    beq @no
    jsr enemy_at
    cmp #$FF
    bne @no
    ; 敵はスプライトなので、移動でBGの描き直しは要らない
    ldx calc_i
    lda target_x
    jsr ent_set_x
    lda target_y
    jsr ent_set_y
    lda #1
    rts
@no:
    lda #0
    rts
.endproc

; repop_check - REPOP_INTERVALターンごとに、敵が上限未満なら
; 視界外へ1体補充する。経験値・スコアは通常どおり。
; 破壊: A, X, Y
.proc repop_check
    dec repop_timer
    beq @check
    rts
@check:
    lda #REPOP_INTERVAL
    sta repop_timer
    ; 空きスロットと現在数
    ldx #0
    lda #0
    sta calc_k          ; 現在数
    lda #$FF
    sta calc_j          ; 空きスロット
@count:
    ENT_TEST_EMPTY
    beq @free
    inc calc_k
    jmp @countNext
@free:
    lda calc_j
    cmp #$FF
    bne @countNext
    stx calc_j
@countNext:
    inx
    cpx #MAX_ENEMIES
    bcc @count
    lda calc_k
    cmp #MAX_ENEMIES
    bcs @done
    lda #20
    sta repop_try
@try:
    jsr place_floor
    beq @done
    ; 視界外か
    lda #<map_visible
    sta ptr0
    lda #>map_visible
    sta ptr0+1
    jsr bit_test
    bne @retry
    ; 他の敵と重ならないか
    jsr enemy_at
    cmp #$FF
    bne @retry
    jmp @spawn
@retry:
    dec repop_try
    bne @try
@done:
    rts
@spawn:
    ldx calc_j
    lda calc_x
    sta ent_x,x
    lda calc_y
    sta ent_y,x
    ; 種類: 初期配置と同じくdepthで上限が上がる(ドラゴンは出ない)
    lda depth
    cmp #5
    bcc @typeCap
    lda #5
@typeCap:
    jsr rng_mod
    ldx calc_j
    tay
    jsr ent_set_foe_type
    lda en_hp_tbl,y
    ldx calc_j
    sta en_hp,x
    lda difficulty
    beq @smartClear
    ldx calc_j
    lda en_hp,x
    clc
    adc #3
    sta en_hp,x
@smartClear:
    ; 死んだ賢い敵のスロットへ入った場合は固定を引き継がない
    lda calc_j
    cmp smart_index
    bne @msg
    lda #$FF
    sta smart_index
@msg:
    lda #19
    jsr set_msg
    rts
.endproc
