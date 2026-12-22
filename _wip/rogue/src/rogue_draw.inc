.proc compute_visible
    ldx #69
@save:
    lda map_visible,x
    sta map_old_visible,x
    lda #0
    sta map_visible,x
    dex
    bpl @save
    ; BFS初期化
    lda player_x
    sta bfs_x
    sta calc_x
    lda player_y
    sta bfs_y
    sta calc_y
    lda #0
    sta bfs_dist
    sta bfs_head
    lda #1
    sta bfs_tail
    lda #<map_visible
    sta ptr0
    lda #>map_visible
    sta ptr0+1
    jsr bit_set
@bfs:
    lda bfs_head
    cmp bfs_tail
    bcc @bfsBody
    jmp @done
@bfsBody:
    ldx bfs_head
    lda bfs_x,x
    sta calc_x
    lda bfs_y,x
    sta calc_y
    lda bfs_dist,x
    sta bfs_dist_cur
    inc bfs_head
    cmp #5
    bcs @bfs
    ; 4方向
    lda #0
    sta bfs_dir
@dir:
    lda calc_x
    sta bfs_nx
    lda calc_y
    sta bfs_ny
    ldx bfs_dir
    lda dir_dx,x
    clc
    adc bfs_nx
    sta bfs_nx
    lda dir_dy,x
    clc
    adc bfs_ny
    sta bfs_ny
    ; 範囲内か
    lda bfs_nx
    cmp #MAP_W
    bcs @nextDir
    lda bfs_ny
    cmp #MAP_H
    bcs @nextDir
    ; 既に見えているか
    lda calc_x
    sta calc_tmp2
    lda bfs_nx
    sta calc_x
    lda bfs_ny
    sta calc_y
    lda #<map_visible
    sta ptr0
    lda #>map_visible
    sta ptr0+1
    jsr bit_test
    bne @restore
    jsr bit_set
    ; 探索済みに加え、新規可視なら差分描画へ積む
    lda #<map_explored
    sta ptr0
    lda #>map_explored
    sta ptr0+1
    jsr bit_set
    lda #<map_old_visible
    sta ptr0
    lda #>map_old_visible
    sta ptr0+1
    jsr bit_test
    bne @noQueue
    jsr queue_cell
@noQueue:
    ; 壁でなければBFSへ積む
    jsr tile_at
    cmp #TILE_WALL
    beq @restore
    ldx bfs_tail
    cpx #47
    bcs @restore
    lda bfs_nx
    sta bfs_x,x
    lda bfs_ny
    sta bfs_y,x
    lda bfs_dist_cur
    clc
    adc #1
    sta bfs_dist,x
    inc bfs_tail
@restore:
    ldx bfs_head
    dex
    lda bfs_x,x
    sta calc_x
    lda bfs_y,x
    sta calc_y
@nextDir:
    inc bfs_dir
    lda bfs_dir
    cmp #4
    bcs @nextCell
    jmp @dir
@nextCell:
    jmp @bfs
@done:
    ; 探索済みに加える
    ldx #69
@explore:
    lda map_explored,x
    ora map_visible,x
    sta map_explored,x
    dex
    bpl @explore
    rts
.endproc

.segment "RODATA"
dir_dx: .byte 0,0,$FF,1
dir_dy: .byte $FF,1,0,0
.segment "CODE"

; ------------------------------------------------------------
; cell_char - calc_x/calc_y の表示文字を A で返す。破壊: A, X, Y
; ------------------------------------------------------------
.proc cell_char
    lda #<map_explored
    sta ptr0
    lda #>map_explored
    sta ptr0+1
    jsr bit_test
    bne @explored
    lda #' '
    rts
@explored:
    lda #<map_visible
    sta ptr0
    lda #>map_visible
    sta ptr0+1
    jsr bit_test
    sta calc_tmp        ; 視界内か
    ; プレイヤー
    lda calc_x
    cmp player_x
    bne @notPlayer
    lda calc_y
    cmp player_y
    bne @notPlayer
    lda #'@'
    rts
@notPlayer:
    lda calc_tmp
    beq @terrainDim
    ; 敵
    ldx #0
@enLoop:
    lda en_active,x
    beq @enNext
    lda en_x,x
    cmp calc_x
    bne @enNext
    lda en_y,x
    cmp calc_y
    bne @enNext
    lda en_type,x
    tay
    lda en_char_tbl,y
    rts
@enNext:
    inx
    cpx #MAX_ENEMIES
    bcc @enLoop
    ; アイテム
    ldx #0
@itLoop:
    lda it_active,x
    beq @itNext
    lda it_x,x
    cmp calc_x
    bne @itNext
    lda it_y,x
    cmp calc_y
    bne @itNext
    lda it_type,x
    tay
    lda it_char_tbl,y
    rts
@itNext:
    inx
    cpx #MAX_ITEMS
    bcc @itLoop
    jsr tile_at
    cmp #TILE_WALL
    beq @wall
    cmp #TILE_STAIRS
    beq @stairs
    cmp #TILE_CORRIDOR
    beq @corridor
    lda #'.'
    rts
@wall:
    lda #'#'
    rts
@stairs:
    lda #'>'
    rts
@corridor:
    lda #','
    rts
@terrainDim:
    jsr tile_at
    cmp #TILE_WALL
    beq @wallDim
    cmp #TILE_STAIRS
    beq @stairs
    lda #':'
    rts
@wallDim:
    lda #'%'
    rts
.endproc

; queue_cell - calc_x/calc_y のセルをVRAMキューへ積む。破壊: A, X, Y
.proc queue_cell
    jsr cell_char
    sta calc_tmp
    ; PPUアドレス = $2000 + (MAP_Y0+y)*32 + MAP_X0+x
    lda calc_y
    clc
    adc #MAP_Y0
    sta calc_tmp2
    lda calc_tmp2
    lsr a
    lsr a
    lsr a
    clc
    adc #>BG_NT_ADDR
    sta target_y        ; hi
    lda calc_tmp2
    asl a
    asl a
    asl a
    asl a
    asl a
    clc
    adc #MAP_X0
    adc calc_x
    sta target_x        ; lo
    lda calc_tmp
    sta vram_queue_put_tile
    lda target_y
    sta vram_queue_put_hi
    lda target_x
    sta vram_queue_put_lo
    jsr vram_queue_put
    bne @done
    lda #1
    sta full_redraw
@done:
    rts
.endproc

; ------------------------------------------------------------
; queue_diff - 視界が変わったセルと、旧/新プレイヤー位置を積む
; 破壊: A, X, Y
; ------------------------------------------------------------
.proc queue_diff
    lda #0
    sta calc_y
@row:
    lda #0
    sta calc_x
@col:
    lda #<map_visible
    sta ptr0
    lda #>map_visible
    sta ptr0+1
    jsr bit_test
    beq @next
    lda #<map_old_visible
    sta ptr0
    lda #>map_old_visible
    sta ptr0+1
    jsr bit_test
    bne @next
    jsr queue_cell
@next:
    inc calc_x
    lda calc_x
    cmp #MAP_W
    bcc @col
    inc calc_y
    lda calc_y
    cmp #MAP_H
    bcc @row
    ; 旧・新プレイヤー位置と、その周囲の敵の出入りは呼び出し側でも積む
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

; queue_enemies - 見えている敵の位置を積む。破壊: A, X, Y
.proc queue_enemies
    ldx #0
@loop:
    lda en_active,x
    beq @next
    stx calc_i
    lda en_x,x
    sta calc_x
    lda en_y,x
    sta calc_y
    jsr queue_cell
    ldx calc_i
@next:
    inx
    cpx #MAX_ENEMIES
    bcc @loop
    rts
.endproc

; ------------------------------------------------------------
; rogue_draw_screen - 画面全体を描く (描画OFFで呼ぶこと)
; 破壊: A, X, Y
; ------------------------------------------------------------
.proc rogue_draw_screen
    lda #>BG_NT_ADDR
    jsr clear_nametable
    jsr vram_queue_clear
    lda #0
    sta calc_y
@row:
    ; 行の先頭アドレス
    lda calc_y
    clc
    adc #MAP_Y0
    sta calc_tmp2
    lda calc_tmp2
    lsr a
    lsr a
    lsr a
    clc
    adc #>BG_NT_ADDR
    sta target_y
    lda PPUSTATUS
    lda target_y
    sta PPUADDR
    lda calc_tmp2
    asl a
    asl a
    asl a
    asl a
    asl a
    clc
    adc #MAP_X0
    sta PPUADDR
    lda #0
    sta calc_x
@col:
    jsr cell_char
    sta PPUDATA
    inc calc_x
    lda calc_x
    cmp #MAP_W
    bcc @col
    inc calc_y
    lda calc_y
    cmp #MAP_H
    bcc @row
    ; 操作説明
    lda #<str_controls
    sta ptr0
    lda #>str_controls
    sta ptr0+1
    lda #>(BG_NT_ADDR + 29*32 + 0)
    ldy #<(BG_NT_ADDR + 29*32 + 0)
    jsr draw_string
    lda #0
    sta full_redraw
    lda #1
    sta hud_dirty
    jsr hud_prepare
    jsr rogue_flush_hud
    rts
.endproc

; ------------------------------------------------------------
; HUD描画 (描画OFF、またはNMIのvblank中で呼ぶ)
; hud_* だけを使うのでCPU側の calc_* を壊さない。
; ------------------------------------------------------------
.proc hud_addr
    ; in: A=row, Y=col
    sta hud_digit
    lda PPUSTATUS
    lda hud_digit
    lsr a
    lsr a
    lsr a
    clc
    adc #>BG_NT_ADDR
    sta PPUADDR
    lda hud_digit
    asl a
    asl a
    asl a
    asl a
    asl a
    sta hud_digit
    tya
    clc
    adc hud_digit
    sta PPUADDR
    rts
.endproc

; hud_str - ptr0 の文字列を書く。破壊: A, Y
.proc hud_str
    ldy #0
@loop:
    lda (ptr0),y
    beq @done
    sta PPUDATA
    iny
    bne @loop
@done:
    rts
.endproc

; hud_dec2 - A を2桁で書く。破壊: A, X
.proc hud_dec2
    ldx #0
@ten:
    cmp #10
    bcc @ones
    sec
    sbc #10
    inx
    jmp @ten
@ones:
    sta hud_digit
    txa
    clc
    adc #'0'
    sta PPUDATA
    lda hud_digit
    clc
    adc #'0'
    sta PPUDATA
    rts
.endproc

; hud_dec3 - A を3桁で書く。破壊: A, X
.proc hud_dec3
    ldx #0
@hun:
    cmp #100
    bcc @rest
    sec
    sbc #100
    inx
    jmp @hun
@rest:
    sta hud_digit
    txa
    clc
    adc #'0'
    sta PPUDATA
    lda hud_digit
    jsr hud_dec2
    rts
.endproc

; hud_hex2 - A を16進2桁で書く。破壊: A, X
.proc hud_hex2
    sta hud_digit
    lsr a
    lsr a
    lsr a
    lsr a
    jsr @nib
    lda hud_digit
    and #$0F
@nib:
    cmp #10
    bcc @digit
    clc
    adc #('A'-10)
    sta PPUDATA
    rts
@digit:
    clc
    adc #'0'
    sta PPUDATA
    rts
.endproc

; hud_score - hud_value_lo/hi を5桁で書く。破壊: A, X, Y
.proc hud_score
    ; 10000,1000,100,10 の順に引く
    ldy #0
@digitLoop:
    ldx #0
@sub:
    lda hud_value_lo
    sec
    sbc score_place_lo,y
    sta hud_digit
    lda hud_value_hi
    sbc score_place_hi,y
    bcc @next
    sta hud_value_hi
    lda hud_digit
    sta hud_value_lo
    inx
    jmp @sub
@next:
    txa
    clc
    adc #'0'
    sta PPUDATA
    iny
    cpy #4
    bcc @digitLoop
    lda hud_value_lo
    clc
    adc #'0'
    sta PPUDATA
    rts
.endproc

.segment "RODATA"
score_place_lo: .byte <10000,<1000,<100,<10
score_place_hi: .byte >10000,>1000,>100,>10
str_hud_hp:    .byte "HP ",0
str_hud_slash: .byte "/",0
str_hud_lv:    .byte " LV ",0
str_hud_depth: .byte " DP ",0
str_hud_atk:   .byte "ATK ",0
str_hud_def:   .byte " DEF ",0
str_hud_pot:   .byte " POT ",0
str_hud_gold:  .byte " GOLD ",0
str_hud_score: .byte "SCORE ",0
str_hud_turn:  .byte " TURN ",0
str_hud_seed:  .byte "SEED ",0
str_blank28:   .byte "            ",0
.segment "CODE"


; hud_prepare - HUDの数値をCPU側で文字列化しておく (NMIではコピーだけ)
; hud_num_buf 配置: hp3 maxhp3 lv2 depth2 atk2 def2 pot2 gold3 score5 turn5 seed4
; 各文字列は0終端。破壊: A, X, Y
.proc hud_prepare
    lda player_hp
    ldy #0
    jsr @dec3
    lda player_max_hp
    ldy #4
    jsr @dec3
    lda player_level
    ldy #8
    jsr @dec2
    lda depth
    ldy #11
    jsr @dec2
    lda player_atk
    ldy #14
    jsr @dec2
    lda player_def
    ldy #17
    jsr @dec2
    lda player_potions
    ldy #20
    jsr @dec2
    lda player_gold_lo
    ldy #23
    jsr @dec3
    lda score_lo
    sta hud_value_lo
    lda score_hi
    sta hud_value_hi
    ldy #27
    jsr @dec5
    lda turn_lo
    sta hud_value_lo
    lda turn_hi
    sta hud_value_hi
    ldy #33
    jsr @dec5
    lda seed_hi
    ldy #39
    jsr @hex2
    lda seed_lo
    ldy #41
    jsr @hex2
    lda #0
    sta hud_num_buf+43
    rts
@dec3:
    ldx #0
@hun:
    cmp #100
    bcc @hunDone
    sec
    sbc #100
    inx
    jmp @hun
@hunDone:
    sta hud_digit
    txa
    clc
    adc #'0'
    sta hud_num_buf,y
    iny
    lda hud_digit
    jmp @dec2body
@dec2:
    ldx #0
@ten:
    cmp #10
    bcc @tenDone
    sec
    sbc #10
    inx
    jmp @ten
@tenDone:
    sta hud_digit
    txa
    clc
    adc #'0'
    sta hud_num_buf,y
    iny
    lda hud_digit
    clc
    adc #'0'
    sta hud_num_buf,y
    iny
    lda #0
    sta hud_num_buf,y
    rts
@dec2body:
    ldx #0
@ten2:
    cmp #10
    bcc @ten2Done
    sec
    sbc #10
    inx
    jmp @ten2
@ten2Done:
    sta hud_digit
    txa
    clc
    adc #'0'
    sta hud_num_buf,y
    iny
    lda hud_digit
    clc
    adc #'0'
    sta hud_num_buf,y
    iny
    lda #0
    sta hud_num_buf,y
    rts
@dec5:
    sty hud_digit
    ldy #0
@d5loop:
    ldx #0
@d5sub:
    lda hud_value_lo
    sec
    sbc score_place_lo,y
    sta calc_tmp
    lda hud_value_hi
    sbc score_place_hi,y
    bcc @d5next
    sta hud_value_hi
    lda calc_tmp
    sta hud_value_lo
    inx
    jmp @d5sub
@d5next:
    txa
    clc
    adc #'0'
    sty calc_tmp2
    ldy hud_digit
    sta hud_num_buf,y
    inc hud_digit
    ldy calc_tmp2
    iny
    cpy #4
    bcc @d5loop
    lda hud_value_lo
    clc
    adc #'0'
    ldy hud_digit
    sta hud_num_buf,y
    iny
    lda #0
    sta hud_num_buf,y
    rts
@hex2:
    sta hud_digit
    lsr a
    lsr a
    lsr a
    lsr a
    jsr @nib
    iny
    lda hud_digit
    and #$0F
    jsr @nib
    rts
@nib:
    cmp #10
    bcc @dig
    clc
    adc #('A'-10)
    sta hud_num_buf,y
    rts
@dig:
    clc
    adc #'0'
    sta hud_num_buf,y
    rts
.endproc

; rogue_flush_hud - hud_dirty のときHUDとメッセージを書く。破壊: A, X, Y
.proc rogue_flush_hud
    lda hud_busy
    bne @busy
    lda hud_dirty
    bne @go
@busy:
    rts
@go:
    cmp #2
    beq @toPartB
    cmp #3
    beq @toPartC
    cmp #4
    beq @toPartD
    cmp #5
    bne @partA
    jmp @partE
@toPartD:
    jmp @partD
@toPartC:
    jmp @partC
@toPartB:
    jmp @partB
@partA:
    lda #1
    sta hud_busy
    ; 行0: HP/LV/DEPTH (LAG表示は行0右端なので26列まで)
    lda #0
    ldy #1
    jsr hud_addr
    lda #<str_hud_hp
    sta ptr0
    lda #>str_hud_hp
    sta ptr0+1
    jsr hud_str
    lda #<(hud_num_buf+0)
    sta ptr0
    lda #>(hud_num_buf+0)
    sta ptr0+1
    jsr hud_str
    lda #<str_hud_slash
    sta ptr0
    lda #>str_hud_slash
    sta ptr0+1
    jsr hud_str
    lda #<(hud_num_buf+4)
    sta ptr0
    lda #>(hud_num_buf+4)
    sta ptr0+1
    jsr hud_str
    lda #<str_hud_lv
    sta ptr0
    lda #>str_hud_lv
    sta ptr0+1
    jsr hud_str
    lda #<(hud_num_buf+8)
    sta ptr0
    lda #>(hud_num_buf+8)
    sta ptr0+1
    jsr hud_str
    lda #<str_hud_depth
    sta ptr0
    lda #>str_hud_depth
    sta ptr0+1
    jsr hud_str
    lda #<(hud_num_buf+11)
    sta ptr0
    lda #>(hud_num_buf+11)
    sta ptr0+1
    jsr hud_str
    lda #2
    sta hud_dirty
    lda #0
    sta hud_busy
    rts
@partB:
    lda #0
    sta hud_dirty
    lda #1
    sta hud_busy
    ; 行1: ATK/DEF/POT/GOLD
    lda #1
    ldy #1
    jsr hud_addr
    lda #<str_hud_atk
    sta ptr0
    lda #>str_hud_atk
    sta ptr0+1
    jsr hud_str
    lda #<(hud_num_buf+14)
    sta ptr0
    lda #>(hud_num_buf+14)
    sta ptr0+1
    jsr hud_str
    lda #<str_hud_def
    sta ptr0
    lda #>str_hud_def
    sta ptr0+1
    jsr hud_str
    lda #<(hud_num_buf+17)
    sta ptr0
    lda #>(hud_num_buf+17)
    sta ptr0+1
    jsr hud_str
    lda #<str_hud_pot
    sta ptr0
    lda #>str_hud_pot
    sta ptr0+1
    jsr hud_str
    lda #<(hud_num_buf+20)
    sta ptr0
    lda #>(hud_num_buf+20)
    sta ptr0+1
    jsr hud_str
    lda #<str_hud_gold
    sta ptr0
    lda #>str_hud_gold
    sta ptr0+1
    jsr hud_str
    lda #<(hud_num_buf+23)
    sta ptr0
    lda #>(hud_num_buf+23)
    sta ptr0+1
    jsr hud_str
    lda #3
    sta hud_dirty
    lda #0
    sta hud_busy
    rts
@partC:
    lda #0
    sta hud_dirty
    lda #1
    sta hud_busy
    ; 行24: メッセージ
    lda #24
    ldy #1
    jsr hud_addr
    ldx msg_id
    lda msg_tbl_lo,x
    sta ptr0
    lda msg_tbl_hi,x
    sta ptr0+1
    jsr hud_str
    lda #<str_blank28
    sta ptr0
    lda #>str_blank28
    sta ptr0+1
    jsr hud_str
    lda #4
    sta hud_dirty
    lda #0
    sta hud_busy
    rts
@partD:
    lda #0
    sta hud_dirty
    lda #1
    sta hud_busy
    ; 行26: SCORE/TURN/SEED
    lda #26
    ldy #1
    jsr hud_addr
    lda #<str_hud_score
    sta ptr0
    lda #>str_hud_score
    sta ptr0+1
    jsr hud_str
    lda #<(hud_num_buf+27)
    sta ptr0
    lda #>(hud_num_buf+27)
    sta ptr0+1
    jsr hud_str
    lda #<str_hud_turn
    sta ptr0
    lda #>str_hud_turn
    sta ptr0+1
    jsr hud_str
    lda #<(hud_num_buf+33)
    sta ptr0
    lda #>(hud_num_buf+33)
    sta ptr0+1
    jsr hud_str
    lda #5
    sta hud_dirty
    lda #0
    sta hud_busy
    rts
@partE:
    lda #0
    sta hud_dirty
    lda #1
    sta hud_busy
    lda #27
    ldy #1
    jsr hud_addr
    lda #<str_hud_seed
    sta ptr0
    lda #>str_hud_seed
    sta ptr0+1
    jsr hud_str
    lda #<(hud_num_buf+39)
    sta ptr0
    lda #>(hud_num_buf+39)
    sta ptr0+1
    jsr hud_str
    lda #0
    sta hud_busy
    rts
.endproc

; ------------------------------------------------------------
; ターン処理
; ------------------------------------------------------------

; set_msg - A のメッセージIDを設定しHUD更新を予約。同じなら何もしない。破壊: A
