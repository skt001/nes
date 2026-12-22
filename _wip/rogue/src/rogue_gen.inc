.proc rogue_new_game
    lda #1
    sta depth
    sta player_level
    lda #20
    sta player_hp
    sta player_max_hp
    lda #4
    sta player_atk
    lda #1
    sta player_def
    lda #2
    sta player_potions
    lda #0
    sta player_xp
    sta player_gold_lo
    sta player_gold_hi
    sta score_lo
    sta score_hi
    sta turn_lo
    sta turn_hi
    sta game_over_flag
    sta clear_flag
    sta msg_id
    jsr rogue_gen_floor
    rts
.endproc

; ------------------------------------------------------------
; rogue_gen_floor - 現在の depth のフロアを生成する
; 破壊: A, X, Y
; ------------------------------------------------------------
.proc rogue_gen_floor
    lda #$FF
    sta smart_index
    sta hit_flash_index
    lda #0
    sta hit_flash_timer
    lda #REPOP_INTERVAL
    sta repop_timer
    ; 全面を壁に
    ldx #0
    lda #TILE_WALL
@fill:
    sta map_tiles,x
    sta map_tiles+256,x
    inx
    bne @fill
    ldx #47
@fill2:
    sta map_tiles+512,x
    dex
    bpl @fill2
    ; 探索・視界ビットを消す
    ldx #69
    lda #0
@clr:
    sta map_explored,x
    sta map_visible,x
    sta map_old_visible,x
    dex
    bpl @clr
    lda #0
    sta room_count
    ; 部屋を置く (40回試行)
    lda #40
    sta calc_k
@tryRoom:
    lda #5
    jsr rng_mod
    clc
    adc #4
    sta calc_tmp        ; w 4..8
    lda #3
    jsr rng_mod
    clc
    adc #3
    sta calc_tmp2       ; h 3..5
    lda #20
    jsr rng_mod
    clc
    adc #1
    sta calc_x          ; x 1..20
    lda #14
    jsr rng_mod
    clc
    adc #1
    sta calc_y          ; y 1..14
    jsr room_fits
    beq @nextTry
    jsr room_add
    lda room_count
    cmp #MAX_ROOMS
    beq @roomsDone
@nextTry:
    dec calc_k
    bne @tryRoom
@roomsDone:
    ; 部屋が少なすぎたら中央に1つ作る
    lda room_count
    cmp #2
    bcs @connect
    lda #10
    sta calc_x
    lda #8
    sta calc_y
    lda #8
    sta calc_tmp
    lda #5
    sta calc_tmp2
    jsr room_add
@connect:
    ; 部屋中心を順につなぐ
    ldx #1
@conn:
    cpx room_count
    bcs @connDone
    stx calc_i
    lda room_cx-1,x
    sta calc_x
    lda room_cy-1,x
    sta calc_y
    lda room_cx,x
    sta target_x
    lda room_cy,x
    sta target_y
    jsr carve_corridor
    ldx calc_i
    inx
    jmp @conn
@connDone:
    ; 最後と最初もつないで環にする
    ldx room_count
    dex
    lda room_cx,x
    sta calc_x
    lda room_cy,x
    sta calc_y
    lda room_cx
    sta target_x
    lda room_cy
    sta target_y
    jsr carve_corridor
    ; プレイヤーは最初の部屋の中心
    lda room_cx
    sta player_x
    sta old_player_x
    lda room_cy
    sta player_y
    sta old_player_y
    ; 階段/アミュレットは最後の部屋の中心
    ldx room_count
    dex
    lda room_cx,x
    sta stairs_x
    sta amulet_x
    lda room_cy,x
    sta stairs_y
    sta amulet_y
    lda depth
    cmp #5
    bcs @amuletFloor
    lda stairs_x
    sta calc_x
    lda stairs_y
    sta calc_y
    lda #TILE_STAIRS
    jsr set_tile
@amuletFloor:
    jsr spawn_all
    jsr compute_visible
    lda #1
    sta hud_dirty
    sta full_redraw
    rts
.endproc

; room_fits - calc_x/y, calc_tmp=w, calc_tmp2=h が既存部屋と重ならないか
;   out: A=1 可 / 0 不可。破壊: A, X, Y
.proc room_fits
    ; 右端・下端がマップ内か
    lda calc_x
    clc
    adc calc_tmp
    cmp #MAP_W
    bcs @no
    lda calc_y
    clc
    adc calc_tmp2
    cmp #MAP_H
    bcs @no
    ldx #0
@loop:
    cpx room_count
    bcs @yes
    ; x方向の重なり (余白1)
    lda calc_x
    clc
    adc calc_tmp
    cmp room_x,x
    bcc @next
    beq @next
    lda room_x,x
    clc
    adc room_w,x
    cmp calc_x
    bcc @next
    beq @next
    ; y方向の重なり
    lda calc_y
    clc
    adc calc_tmp2
    cmp room_y,x
    bcc @next
    beq @next
    lda room_y,x
    clc
    adc room_h,x
    cmp calc_y
    bcc @next
    beq @next
    jmp @no
@next:
    inx
    jmp @loop
@yes:
    lda #1
    rts
@no:
    lda #0
    rts
.endproc

; room_add - calc_x/y, calc_tmp=w, calc_tmp2=h の部屋を登録し掘る。破壊: A, X, Y
.proc room_add
    ldx room_count
    lda calc_x
    sta room_x,x
    lda calc_y
    sta room_y,x
    lda calc_tmp
    sta room_w,x
    lda calc_tmp2
    sta room_h,x
    lda calc_tmp
    lsr a
    clc
    adc calc_x
    sta room_cx,x
    lda calc_tmp2
    lsr a
    clc
    adc calc_y
    sta room_cy,x
    inc room_count
    ; 掘る
    lda calc_y
    sta calc_j
@row:
    ldx room_count
    dex
    lda room_x,x
    sta calc_i
@col:
    lda calc_i
    sta calc_x
    lda calc_j
    sta calc_y
    lda #TILE_FLOOR
    jsr set_tile
    inc calc_i
    lda calc_i
    ldx room_count
    dex
    sec
    sbc room_x,x
    cmp room_w,x
    bcc @col
    inc calc_j
    lda calc_j
    ldx room_count
    dex
    sec
    sbc room_y,x
    cmp room_h,x
    bcc @row
    rts
.endproc

; carve_corridor - (calc_x,calc_y) から (target_x,target_y) へL字に掘る。破壊: A, X, Y
.proc carve_corridor
@xLoop:
    jsr carve_one
    lda calc_x
    cmp target_x
    beq @yLoop
    bcc @xInc
    dec calc_x
    jmp @xLoop
@xInc:
    inc calc_x
    jmp @xLoop
@yLoop:
    jsr carve_one
    lda calc_y
    cmp target_y
    beq @done
    bcc @yInc
    dec calc_y
    jmp @yLoop
@yInc:
    inc calc_y
    jmp @yLoop
@done:
    rts
.endproc

; carve_one - calc_x/calc_y が壁なら通路にする。破壊: A, Y
.proc carve_one
    jsr tile_at
    cmp #TILE_WALL
    bne @done
    lda #TILE_CORRIDOR
    jsr set_tile
@done:
    rts
.endproc

; ------------------------------------------------------------
; place_floor - 床/通路のランダム位置を calc_x/calc_y に返す
;   プレイヤーから距離4以上。out: A=1 成功 / 0 失敗。破壊: A, X, Y
; ------------------------------------------------------------
.proc place_floor
    lda #60
    sta calc_k
@try:
    lda #MAP_W
    jsr rng_mod
    sta calc_x
    lda #MAP_H
    jsr rng_mod
    sta calc_y
    jsr tile_at
    cmp #TILE_WALL
    beq @next
    cmp #TILE_STAIRS
    beq @next
    ; 距離チェック
    lda calc_x
    sec
    sbc player_x
    bcs @dxPos
    eor #$FF
    clc
    adc #1
@dxPos:
    sta calc_tmp
    lda calc_y
    sec
    sbc player_y
    bcs @dyPos
    eor #$FF
    clc
    adc #1
@dyPos:
    clc
    adc calc_tmp
    cmp #4
    bcs @ok
@next:
    dec calc_k
    bne @try
    lda #0
    rts
@ok:
    lda #1
    rts
.endproc

; spawn_all - 敵とアイテムを配置する。破壊: A, X, Y
.proc spawn_all
    ldx #MAX_ENEMIES-1
    lda #0
@clrEn:
    sta en_active,x
    dex
    bpl @clrEn
    ldx #MAX_ITEMS-1
@clrIt:
    sta it_active,x
    dex
    bpl @clrIt
    lda #$FF
    sta boss_index
    ; 敵数 = 3 + depth (最大7。不足分はリポップで補充される)
    lda depth
    clc
    adc #3
    cmp #MAX_ENEMIES+1
    bcc @enCount
    lda #MAX_ENEMIES
@enCount:
    sta calc_i
    ldx #0
@enLoop:
    cpx calc_i
    bcs @enDone
    stx calc_j
    jsr place_floor
    beq @enNext
    ldx calc_j
    lda #1
    sta en_active,x
    lda calc_x
    sta en_x,x
    lda calc_y
    sta en_y,x
    ; 種類: depthで上限が上がる
    lda depth
    cmp #5
    bcc @typeCap
    lda #5
@typeCap:
    jsr rng_mod
    ldx calc_j
    sta en_type,x
    tay
    lda en_hp_tbl,y
    ldx calc_j
    sta en_hp,x
    lda #0
    sta en_timer,x
    ; HARDはHP+3
    lda difficulty
    beq @enNext
    ldx calc_j
    lda en_hp,x
    clc
    adc #3
    sta en_hp,x
@enNext:
    ldx calc_j
    inx
    jmp @enLoop
@enDone:
    ; 5階はドラゴンをアミュレットの番人に
    lda depth
    cmp #5
    bcc @items
    ldx #0
@findSlot:
    lda en_active,x
    beq @dragon
    inx
    cpx #MAX_ENEMIES
    bcc @findSlot
    ldx #0
@dragon:
    stx boss_index
    lda #1
    sta en_active,x
    lda #EN_DRAGON
    sta en_type,x
    lda amulet_x
    sta en_x,x
    lda amulet_y
    sta en_y,x
    lda en_hp_tbl+EN_DRAGON
    sta en_hp,x
    lda #0
    sta en_timer,x
    ; アミュレットはドラゴンの足元ではなく隣に置く
    ldx #0
@amuletSlot:
    lda it_active,x
    beq @amuletPut
    inx
    cpx #MAX_ITEMS
    bcc @amuletSlot
    jmp @items
@amuletPut:
    lda #1
    sta it_active,x
    lda #ITEM_AMULET
    sta it_type,x
    lda amulet_x
    sta it_x,x
    lda amulet_y
    clc
    adc #1
    sta it_y,x
@items:
    ; アイテム数 = 4 + depth
    lda depth
    clc
    adc #4
    cmp #MAX_ITEMS+1
    bcc @itCount
    lda #MAX_ITEMS
@itCount:
    sta calc_i
    ldx #0
@itLoop:
    cpx calc_i
    bcs @done
    stx calc_j
    lda it_active,x
    bne @itNext
    jsr place_floor
    beq @itNext
    ldx calc_j
    lda #1
    sta it_active,x
    lda calc_x
    sta it_x,x
    lda calc_y
    sta it_y,x
    lda #10
    jsr rng_mod
    ldx calc_j
    cmp #3
    bcc @potion
    cmp #5
    bcc @scroll
    cmp #6
    bcc @sword
    cmp #7
    bcc @armor
    cmp #9
    bcc @gold
    lda #ITEM_GEM
    jmp @setType
@potion:
    lda #ITEM_POTION
    jmp @setType
@scroll:
    lda #ITEM_SCROLL
    jmp @setType
@sword:
    lda #ITEM_SWORD
    jmp @setType
@armor:
    lda #ITEM_ARMOR
    jmp @setType
@gold:
    lda #ITEM_GOLD
@setType:
    sta it_type,x
@itNext:
    ldx calc_j
    inx
    jmp @itLoop
@done:
    rts
.endproc

; ------------------------------------------------------------
; compute_visible - プレイヤーから距離7までBFSで視界を求める
; 旧視界は map_old_visible に退避し、探索済みに加える。破壊: A, X, Y
; ------------------------------------------------------------
