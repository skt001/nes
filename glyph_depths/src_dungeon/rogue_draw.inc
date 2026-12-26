; compute_visible - 3D視界を求める
; 視界は描画と同じ2マス先までの視錐台で、セル中心への線分が
; 壁セルの内部を通るセルは見えない (vis_table の遮蔽物)。
; スプライト表示、階段の床面、オートマップ、敵の起床、リポップの
; 視界外判定は、すべてこの map_visible を使う。
.proc compute_visible
    ldx #69
@save:
    lda map_visible,x
    sta map_old_visible,x
    lda #0
    sta map_visible,x
    dex
    bpl @save
    ldx #0
@entry:
    lda vis_table,x
    cmp #$FF
    beq @done
    sta seg_x0
    inx
    lda vis_table,x
    sta seg_x1
    inx
    lda vis_table,x
    sta fr_tile
    inx
    lda #0
    sta view_w
@block:
    lda fr_tile
    beq @check
    lda vis_table,x
    sta view_d
    inx
    lda vis_table,x
    sta view_s
    inx
    stx seg_y0
    dec fr_tile
    jsr view_is_wall
    ldx seg_y0
    beq @block
    lda #1
    sta view_w
    jmp @block
@check:
    stx seg_y0
    lda view_w
    bne @next
    lda seg_x0
    sta view_d
    lda seg_x1
    sta view_s
    jsr view_cell
    lda calc_x
    cmp #MAP_W
    bcs @next
    lda calc_y
    cmp #MAP_H
    bcs @next
    lda #<map_visible
    sta ptr0
    lda #>map_visible
    sta ptr0+1
    jsr bit_set
    lda #<map_explored
    sta ptr0
    lda #>map_explored
    sta ptr0+1
    jsr bit_set
@next:
    ldx seg_y0
    jmp @entry
@done:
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
    ; プレイヤーと敵はスプライトで描く。BGは地形とアイテムだけ
    lda calc_tmp
    beq @terrainDim
    ; アイテム
    ldx #ENT_ITEM0
@itLoop:
    ENT_TEST_EMPTY
    beq @itNext
    ENT_LOAD_X
    cmp calc_x
    bne @itNext
    ENT_LOAD_Y
    cmp calc_y
    bne @itNext
    ENT_LOAD_ITEM_TYPE
    tay
    lda it_char_tbl,y
    rts
@itNext:
    inx
    cpx #MAX_ENTITIES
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

; ------------------------------------------------------------
; rogue_draw_screen - 画面全体を描く (描画OFFで呼ぶこと)
; 破壊: A, X, Y
; ------------------------------------------------------------

; ------------------------------------------------------------
; 3D表示 (一人称)。天井は空白、床は '.'、壁は '#' の1種類。
; プレイヤーはセル中心、壁セルは固体ブロック。
; 投影 u = 16 + 7X/Z、v = 13 - 7Y/Z、画面 x=2..29、y=2..23。
; 奥行き2マス先まで、画面に投影される壁面を全て、遠い面から
; 近い面へ描く。近景が遠景を上書きするので遮蔽条件は置かない。
; face_table は tools/gen_view_faces.py で生成する。
; 形式: .byte d, s, (y, x0, x1)*, $FF を面ごとに繰り返し、最後に $FF
; ------------------------------------------------------------
.segment "RODATA"
fwd_dx: .byte 0, 1, 0, $FF
fwd_dy: .byte $FF, 0, 1, 0
seg_w:   .byte 24, 12, 8, 6
face_table:
    ; side d=2 s=-4
    .byte 2,$FC
    .byte 11,2,5
    .byte 12,2,5
    .byte 13,2,5
    .byte 14,2,5
    .byte $FF
    ; side d=2 s=4
    .byte 2,$04
    .byte 11,26,29
    .byte 12,26,29
    .byte 13,26,29
    .byte 14,26,29
    .byte $FF
    ; side d=2 s=-3
    .byte 2,$FD
    .byte 11,4,8
    .byte 12,4,8
    .byte 13,4,8
    .byte 14,4,8
    .byte $FF
    ; side d=2 s=3
    .byte 2,$03
    .byte 11,23,27
    .byte 12,23,27
    .byte 13,23,27
    .byte 14,23,27
    .byte $FF
    ; side d=2 s=-2
    .byte 2,$FE
    .byte 11,9,11
    .byte 12,9,11
    .byte 13,9,11
    .byte 14,9,11
    .byte $FF
    ; side d=2 s=2
    .byte 2,$02
    .byte 11,20,22
    .byte 12,20,22
    .byte 13,20,22
    .byte 14,20,22
    .byte $FF
    ; side d=2 s=-1
    .byte 2,$FF
    .byte 11,14,14
    .byte 12,14,14
    .byte 13,14,14
    .byte 14,14,14
    .byte $FF
    ; side d=2 s=1
    .byte 2,$01
    .byte 11,17,17
    .byte 12,17,17
    .byte 13,17,17
    .byte 14,17,17
    .byte $FF
    ; front d=2 s=-3
    .byte 2,$FD
    .byte 11,2,3
    .byte 12,2,3
    .byte 13,2,3
    .byte 14,2,3
    .byte $FF
    ; front d=2 s=-2
    .byte 2,$FE
    .byte 11,4,8
    .byte 12,4,8
    .byte 13,4,8
    .byte 14,4,8
    .byte $FF
    ; front d=2 s=-1
    .byte 2,$FF
    .byte 11,9,13
    .byte 12,9,13
    .byte 13,9,13
    .byte 14,9,13
    .byte $FF
    ; front d=2 s=0
    .byte 2,$00
    .byte 11,14,17
    .byte 12,14,17
    .byte 13,14,17
    .byte 14,14,17
    .byte $FF
    ; front d=2 s=1
    .byte 2,$01
    .byte 11,18,22
    .byte 12,18,22
    .byte 13,18,22
    .byte 14,18,22
    .byte $FF
    ; front d=2 s=2
    .byte 2,$02
    .byte 11,23,27
    .byte 12,23,27
    .byte 13,23,27
    .byte 14,23,27
    .byte $FF
    ; front d=2 s=3
    .byte 2,$03
    .byte 11,28,29
    .byte 12,28,29
    .byte 13,28,29
    .byte 14,28,29
    .byte $FF
    ; side d=1 s=-3
    .byte 1,$FD
    .byte 10,2,3
    .byte 11,2,3
    .byte 12,2,3
    .byte 13,2,3
    .byte 14,2,3
    .byte 15,2,3
    .byte $FF
    ; side d=1 s=3
    .byte 1,$03
    .byte 10,28,29
    .byte 11,28,29
    .byte 12,28,29
    .byte 13,28,29
    .byte 14,28,29
    .byte 15,28,29
    .byte $FF
    ; side d=1 s=-2
    .byte 1,$FE
    .byte 8,2,2
    .byte 9,2,5
    .byte 10,2,8
    .byte 11,2,8
    .byte 12,2,8
    .byte 13,2,8
    .byte 14,2,8
    .byte 15,2,8
    .byte 16,2,5
    .byte 17,2,2
    .byte $FF
    ; side d=1 s=2
    .byte 1,$02
    .byte 8,29,29
    .byte 9,26,29
    .byte 10,23,29
    .byte 11,23,29
    .byte 12,23,29
    .byte 13,23,29
    .byte 14,23,29
    .byte 15,23,29
    .byte 16,26,29
    .byte 17,29,29
    .byte $FF
    ; side d=1 s=-1
    .byte 1,$FF
    .byte 6,9,9
    .byte 7,9,10
    .byte 8,9,11
    .byte 9,9,12
    .byte 10,9,13
    .byte 11,9,13
    .byte 12,9,13
    .byte 13,9,13
    .byte 14,9,13
    .byte 15,9,13
    .byte 16,9,12
    .byte 17,9,11
    .byte 18,9,10
    .byte 19,9,9
    .byte $FF
    ; side d=1 s=1
    .byte 1,$01
    .byte 6,22,22
    .byte 7,21,22
    .byte 8,20,22
    .byte 9,19,22
    .byte 10,18,22
    .byte 11,18,22
    .byte 12,18,22
    .byte 13,18,22
    .byte 14,18,22
    .byte 15,18,22
    .byte 16,19,22
    .byte 17,20,22
    .byte 18,21,22
    .byte 19,22,22
    .byte $FF
    ; front d=1 s=-1
    .byte 1,$FF
    .byte 6,2,8
    .byte 7,2,8
    .byte 8,2,8
    .byte 9,2,8
    .byte 10,2,8
    .byte 11,2,8
    .byte 12,2,8
    .byte 13,2,8
    .byte 14,2,8
    .byte 15,2,8
    .byte 16,2,8
    .byte 17,2,8
    .byte 18,2,8
    .byte 19,2,8
    .byte $FF
    ; front d=1 s=0
    .byte 1,$00
    .byte 6,9,22
    .byte 7,9,22
    .byte 8,9,22
    .byte 9,9,22
    .byte 10,9,22
    .byte 11,9,22
    .byte 12,9,22
    .byte 13,9,22
    .byte 14,9,22
    .byte 15,9,22
    .byte 16,9,22
    .byte 17,9,22
    .byte 18,9,22
    .byte 19,9,22
    .byte $FF
    ; front d=1 s=1
    .byte 1,$01
    .byte 6,23,29
    .byte 7,23,29
    .byte 8,23,29
    .byte 9,23,29
    .byte 10,23,29
    .byte 11,23,29
    .byte 12,23,29
    .byte 13,23,29
    .byte 14,23,29
    .byte 15,23,29
    .byte 16,23,29
    .byte 17,23,29
    .byte 18,23,29
    .byte 19,23,29
    .byte $FF
    ; side d=0 s=-1
    .byte 0,$FF
    .byte 2,2,5
    .byte 3,2,6
    .byte 4,2,7
    .byte 5,2,8
    .byte 6,2,8
    .byte 7,2,8
    .byte 8,2,8
    .byte 9,2,8
    .byte 10,2,8
    .byte 11,2,8
    .byte 12,2,8
    .byte 13,2,8
    .byte 14,2,8
    .byte 15,2,8
    .byte 16,2,8
    .byte 17,2,8
    .byte 18,2,8
    .byte 19,2,8
    .byte 20,2,8
    .byte 21,2,7
    .byte 22,2,6
    .byte 23,2,5
    .byte $FF
    ; side d=0 s=1
    .byte 0,$01
    .byte 2,26,29
    .byte 3,25,29
    .byte 4,24,29
    .byte 5,23,29
    .byte 6,23,29
    .byte 7,23,29
    .byte 8,23,29
    .byte 9,23,29
    .byte 10,23,29
    .byte 11,23,29
    .byte 12,23,29
    .byte 13,23,29
    .byte 14,23,29
    .byte 15,23,29
    .byte 16,23,29
    .byte 17,23,29
    .byte 18,23,29
    .byte 19,23,29
    .byte 20,23,29
    .byte 21,24,29
    .byte 22,25,29
    .byte 23,26,29
    .byte $FF
    .byte $FF
floor_table:
    ; floor d=2 s=-2
    .byte 2,$FE
    .byte 14,8,10
    .byte $FF
    ; floor d=2 s=-1
    .byte 2,$FF
    .byte 14,11,13
    .byte $FF
    ; floor d=2 s=0
    .byte 2,$00
    .byte 14,14,16
    .byte $FF
    ; floor d=2 s=1
    .byte 2,$01
    .byte 14,17,19
    .byte $FF
    ; floor d=2 s=2
    .byte 2,$02
    .byte 14,20,22
    .byte $FF
    ; floor d=1 s=-1
    .byte 1,$FF
    .byte 15,8,12
    .byte 16,5,11
    .byte 17,2,10
    .byte 18,2,9
    .byte 19,2,8
    .byte $FF
    ; floor d=1 s=0
    .byte 1,$00
    .byte 15,13,17
    .byte 16,12,18
    .byte 17,11,19
    .byte 18,10,20
    .byte 19,9,21
    .byte $FF
    ; floor d=1 s=1
    .byte 1,$01
    .byte 15,18,22
    .byte 16,19,25
    .byte 17,20,28
    .byte 18,21,29
    .byte 19,22,29
    .byte $FF
    .byte $FF
vis_table:
    .byte 0,$FF,0
    .byte 0,$00,0
    .byte 0,$01,0
    .byte 1,$FE,2,0,$FF,1,$FF
    .byte 1,$FF,0
    .byte 1,$00,0
    .byte 1,$01,0
    .byte 1,$02,2,0,$01,1,$01
    .byte 2,$FD,4,0,$FF,1,$FE,1,$FF,2,$FE
    .byte 2,$FE,1,1,$FF
    .byte 2,$FF,2,1,$FF,1,$00
    .byte 2,$00,1,1,$00
    .byte 2,$01,2,1,$00,1,$01
    .byte 2,$02,1,1,$01
    .byte 2,$03,4,0,$01,1,$01,1,$02,2,$02
    .byte $FF

.segment "CODE"

; view_cell - view_d段先、view_s横ずれのセルをcalc_x/calc_yへ
.proc view_cell
    lda player_x
    sta calc_x
    lda player_y
    sta calc_y
    lda view_d
    beq @side
    sta view_i
@fwd:
    ldx player_dir
    lda calc_x
    clc
    adc fwd_dx,x
    sta calc_x
    lda calc_y
    clc
    adc fwd_dy,x
    sta calc_y
    dec view_i
    bne @fwd
@side:
    lda view_s
    beq @done
    bmi @left
    sta view_i
@right:
    lda player_dir
    clc
    adc #1
    and #3
    tax
    lda calc_x
    clc
    adc fwd_dx,x
    sta calc_x
    lda calc_y
    clc
    adc fwd_dy,x
    sta calc_y
    dec view_i
    bne @right
    rts
@left:
    eor #$FF
    clc
    adc #1
    sta view_i
@leftLoop:
    lda player_dir
    sec
    sbc #1
    and #3
    tax
    lda calc_x
    clc
    adc fwd_dx,x
    sta calc_x
    lda calc_y
    clc
    adc fwd_dy,x
    sta calc_y
    dec view_i
    bne @leftLoop
@done:
    rts
.endproc

; view_is_wall - view_d/view_s のセルが壁か A=1/0
.proc view_is_wall
    jsr view_cell
    lda calc_x
    cmp #MAP_W
    bcs @wall
    lda calc_y
    cmp #MAP_H
    bcs @wall
    jsr tile_at
    cmp #TILE_WALL
    beq @wall
    lda #0
    rts
@wall:
    lda #1
    rts
.endproc

; fill_rect - fr_x0..fr_x1, fr_y0..fr_y1 を fr_tile で塗る (描画OFF)
.proc fill_rect
    lda fr_y0
    sta view_y
@row:
    lda PPUSTATUS
    lda view_y
    lsr a
    lsr a
    lsr a
    clc
    adc #>BG_NT_ADDR
    sta PPUADDR
    lda view_y
    and #7
    asl a
    asl a
    asl a
    asl a
    asl a
    clc
    adc fr_x0
    sta PPUADDR
    lda fr_x1
    sec
    sbc fr_x0
    tax
    inx
    lda fr_tile
@col:
    sta PPUDATA
    dex
    bne @col
    inc view_y
    lda view_y
    cmp fr_y1
    bcc @row
    beq @row
    rts
.endproc

; draw_view3d - 一人称表示全体 (描画OFF)
.proc draw_view3d
    ; 地: 天井は空白、床は '.'
    lda #2
    sta fr_x0
    lda #29
    sta fr_x1
    lda #2
    sta fr_y0
    lda #12
    sta fr_y1
    lda #' '
    sta fr_tile
    jsr fill_rect
    lda #2
    sta fr_x0
    lda #29
    sta fr_x1
    lda #13
    sta fr_y0
    lda #21
    sta fr_y1
    lda #'.'
    sta fr_tile
    jsr fill_rect
    ; 階段は床面の一部。壁より先に描き、壁に上書きさせる
    jsr draw_stairs_floor
    ; 壁面を遠い順に描く
    lda #<face_table
    sta ptr0
    lda #>face_table
    sta ptr0+1
@face:
    ldy #0
    lda (ptr0),y
    cmp #$FF
    bne @faceGo
    jmp @glyphs
@faceGo:
    sta view_d
    iny
    lda (ptr0),y
    sta view_s
    lda ptr0
    clc
    adc #2
    sta ptr0
    bcc @faceWall
    inc ptr0+1
@faceWall:
    jsr view_is_wall
    sta view_wall
@row:
    ldy #0
    lda (ptr0),y
    cmp #$FF
    beq @nextFace
    sta fr_y0
    sta fr_y1
    iny
    lda (ptr0),y
    sta fr_x0
    iny
    lda (ptr0),y
    sta fr_x1
    lda ptr0
    clc
    adc #3
    sta ptr0
    bcc @rowDraw
    inc ptr0+1
@rowDraw:
    lda view_wall
    beq @row
    lda #'#'
    sta fr_tile
    jsr fill_rect
    jmp @row
@nextFace:
    inc ptr0
    bne @face
    inc ptr0+1
    jmp @face
@glyphs:
    rts
.endproc

; draw_stairs_floor - 視界内の階段セルの床面を '>' で描く (描画OFF)
.proc draw_stairs_floor
    lda #<floor_table
    sta ptr0
    lda #>floor_table
    sta ptr0+1
@face:
    ldy #0
    lda (ptr0),y
    cmp #$FF
    bne @faceGo
    rts
@faceGo:
    sta view_d
    iny
    lda (ptr0),y
    sta view_s
    lda ptr0
    clc
    adc #2
    sta ptr0
    bcc @cell
    inc ptr0+1
@cell:
    jsr view_cell
    lda calc_x
    cmp #MAP_W
    bcs @skip
    lda calc_y
    cmp #MAP_H
    bcs @skip
    jsr tile_at
    cmp #TILE_STAIRS
    bne @skip
    ; 視界内か (ptr0は表を指すので退避する)
    lda ptr0
    sta stairs_ptr_save
    lda ptr0+1
    sta stairs_ptr_save+1
    lda #<map_visible
    sta ptr0
    lda #>map_visible
    sta ptr0+1
    jsr bit_test
    sta view_wall
    lda stairs_ptr_save+1
    sta ptr0+1
    lda stairs_ptr_save
    sta ptr0
    lda view_wall
    bne @row
@skip:
    lda #0
    sta view_wall
@row:
    ldy #0
    lda (ptr0),y
    cmp #$FF
    beq @nextFace
    sta fr_y0
    sta fr_y1
    iny
    lda (ptr0),y
    sta fr_x0
    iny
    lda (ptr0),y
    sta fr_x1
    lda ptr0
    clc
    adc #3
    sta ptr0
    bcc @rowDraw
    inc ptr0+1
@rowDraw:
    lda view_wall
    bne @drawRow
    jmp @row
@drawRow:
    lda #'>'
    sta fr_tile
    jsr fill_rect
    jmp @row
@nextFace:
    inc ptr0
    beq @faceHi
    jmp @face
@faceHi:
    inc ptr0+1
    jmp @face
.endproc

.proc rogue_draw_screen
    lda #>BG_NT_ADDR
    jsr clear_nametable
    jsr set_attr_game
    jsr vram_queue_clear
    jsr draw_view3d
    jsr draw_screen_bottom
    rts
.endproc

; rogue_draw_map - ローグと同じ状態のマップ (描画OFFで呼ぶこと)
; 未探索は空白、探索済みは薄い地形、視界内はアイテムと敵も出す。
; プレイヤーは@。破壊: A, X, Y
.proc rogue_draw_map
    lda #>BG_NT_ADDR
    jsr clear_nametable
    jsr set_attr_game
    jsr vram_queue_clear
    lda #0
    sta calc_y
@row:
    lda calc_y
    clc
    adc #MAP_Y0
    ldy #MAP_X0
    jsr hud_addr
    lda #0
    sta calc_x
@col:
    lda calc_x
    cmp player_x
    bne @notPlayer
    lda calc_y
    cmp player_y
    bne @notPlayer
    lda #'@'
    jmp @write
@notPlayer:
    lda #<map_visible
    sta ptr0
    lda #>map_visible
    sta ptr0+1
    jsr bit_test
    beq @terrain
    ldx #0
@enLoop:
    ENT_TEST_EMPTY
    beq @enNext
    ENT_LOAD_X
    cmp calc_x
    bne @enNext
    ENT_LOAD_Y
    cmp calc_y
    bne @enNext
    ENT_LOAD_FOE_TYPE
    tay
    lda en_char_tbl,y
    jmp @write
@enNext:
    inx
    cpx #MAX_ENEMIES
    bcc @enLoop
@terrain:
    jsr cell_char
@write:
    sta PPUDATA
    inc calc_x
    lda calc_x
    cmp #MAP_W
    bcc @col
    inc calc_y
    lda calc_y
    cmp #MAP_H
    bcc @row
    jsr draw_screen_bottom
    rts
.endproc

.segment "RODATA"
dir_letter: .byte "NESW"
; コンパスのスロット位置 (行, 列)。上、右、下、左
compass_rc: .byte 26,29, 27,30, 28,29, 27,28
str_select_map: .byte " SELECT MAP",0
.segment "CODE"

; draw_compass - 右下3x3のコンパス。向いている方を上に回す。
; Nは赤いスプライトで置くのでBGは空白にする。破壊: A, X, Y
.proc draw_compass
    lda #0
    sta calc_i              ; スロット (0=上 1=右 2=下 3=左)
@loop:
    lda calc_i
    asl a
    tax
    lda compass_rc,x
    sta calc_tmp
    lda compass_rc+1,x
    tay
    lda calc_tmp
    jsr hud_addr
    lda player_dir
    clc
    adc calc_i
    and #3
    tax
    lda dir_letter,x
    cmp #'N'
    bne @write
@blank:
    lda #' '
@write:
    sta PPUDATA
    inc calc_i
    lda calc_i
    cmp #4
    bcc @loop
    rts
.endproc

; draw_screen_bottom - 座標 (行28)、コンパス、操作説明 (行29)、HUD開始
; 座標は左上原点のタイル座標。破壊: A, X, Y
.proc draw_screen_bottom
    jsr draw_compass
    lda #28
    ldy #1
    jsr hud_addr
    lda #'('
    sta PPUDATA
    lda player_x
    jsr hud_dec2
    lda #','
    sta PPUDATA
    lda player_y
    jsr hud_dec2
    lda #')'
    sta PPUDATA
    lda #<str_select_map
    sta ptr0
    lda #>str_select_map
    sta ptr0+1
    jsr hud_str
    ; 3D視界とメッセージの区切り線 (行23、列2-29)
    lda PPUSTATUS
    lda #>(BG_NT_ADDR + 23*32 + 2)
    sta PPUADDR
    lda #<(BG_NT_ADDR + 23*32 + 2)
    sta PPUADDR
    lda #'-'
    ldx #28
@divLoop:
    sta PPUDATA
    dex
    bne @divLoop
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
