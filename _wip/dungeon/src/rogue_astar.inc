; ------------------------------------------------------------
; 賢い敵1体の選択とA*探索
;
; マンハッタン距離8以内で、隣接していない最接近の敵1体だけが
; A*でプレイヤーへ回り込む。同距離なら上、次に左の敵を選ぶ。
; 選んだ敵は、死ぬか距離9以上になるまで固定する。
;
; open listはゼロページに48件置き、1件へX座標5bit、Y座標5bit、
; g値6bitを詰める。親方向と訪問済み・確定済みは、map_tilesの
; 下位2bitの地形を除く上位bitへ、セル注釈として持つ。
; open listが溢れるなど探索に失敗したら、呼び出し側が
; ランダムウォークへ落とす。
; ------------------------------------------------------------

; smart_measure - smart_scan_i の敵とプレイヤーの距離を測る
; 破壊: A, X
.proc smart_measure
    ldx smart_scan_i
    ENT_LOAD_X
    sec
    sbc player_x
    bcs @dxPos
    eor #$FF
    clc
    adc #1
@dxPos:
    sta smart_scan_dx
    ldx smart_scan_i
    ENT_LOAD_Y
    sec
    sbc player_y
    bcs @dyPos
    eor #$FF
    clc
    adc #1
@dyPos:
    sta smart_scan_dy
    clc
    adc smart_scan_dx
    sta smart_scan_dist
    rts
.endproc

; smart_select - 賢い敵1体を選び、smart_indexへ入れる。いなければ$FF
; 破壊: A, X, Y
.proc smart_select
    lda smart_index
    cmp #$FF
    beq @choose
    cmp #MAX_ENEMIES
    bcs @clear
    tax
    ENT_TEST_EMPTY
    beq @clear
    stx smart_scan_i
    jsr smart_measure
    lda smart_scan_dist
    cmp #SMART_RANGE+1
    bcc @done
@clear:
    lda #$FF
    sta smart_index
@choose:
    lda #SMART_RANGE+1
    sta smart_best_dist
    lda #0
    sta smart_scan_i
@loop:
    ldx smart_scan_i
    ENT_TEST_EMPTY
    beq @next
    jsr smart_measure
    lda smart_scan_dist
    cmp #SMART_RANGE+1
    bcs @next
    cmp #2
    bcc @next
    lda smart_scan_dx
    cmp #1
    bne @candidate
    lda smart_scan_dy
    cmp #1
    beq @next
@candidate:
    lda smart_scan_dist
    cmp smart_best_dist
    bcc @take
    bne @next
    ; 同距離なら上、次に左
    ldx smart_index
    ENT_LOAD_Y
    sta calc_tmp
    ldx smart_scan_i
    ENT_LOAD_Y
    cmp calc_tmp
    bcc @take
    bne @next
    ldx smart_index
    ENT_LOAD_X
    sta calc_tmp
    ldx smart_scan_i
    ENT_LOAD_X
    cmp calc_tmp
    bcs @next
@take:
    lda smart_scan_dist
    sta smart_best_dist
    lda smart_scan_i
    sta smart_index
@next:
    inc smart_scan_i
    lda smart_scan_i
    cmp #MAX_ENEMIES
    bcc @loop
@done:
    rts
.endproc

; astar_clear_annotations - map_tilesの地形だけを残し、探索注釈を消す
; 破壊: A, X
.proc astar_clear_annotations
    ldx #0
@pages:
    lda map_tiles,x
    and #TILE_MASK
    sta map_tiles,x
    lda map_tiles+256,x
    and #TILE_MASK
    sta map_tiles+256,x
    inx
    bne @pages
    ldx #47
@tail:
    lda map_tiles+512,x
    and #TILE_MASK
    sta map_tiles+512,x
    dex
    bpl @tail
    rts
.endproc

; astar_mark_visited - astar_next_x/yへ訪問済みと親へ戻る方向を書く
; 破壊: A, X, Y
.proc astar_mark_visited
    lda astar_next_x
    sta calc_x
    lda astar_next_y
    sta calc_y
    jsr map_ptr_set
    lda astar_parent_dir
    asl a
    asl a
    asl a
    asl a
    sta astar_entry_g
    ldy #0
    lda (map_ptr),y
    and #TILE_MASK
    ora #ASTAR_VISITED
    ora astar_entry_g
    sta (map_ptr),y
    rts
.endproc

; astar_push_next - astar_next_x/y/gをopen listへ積む
; 呼び出し側で空きを確認する。破壊: A, X
.proc astar_push_next
    ldx astar_open_count
    lda astar_next_y
    and #7
    asl a
    asl a
    asl a
    asl a
    asl a
    sta astar_entry_x
    lda astar_next_x
    ora astar_entry_x
    sta astar_open_lo,x
    lda astar_next_g
    asl a
    asl a
    sta astar_entry_y
    lda astar_next_y
    lsr a
    lsr a
    lsr a
    ora astar_entry_y
    sta astar_open_hi,x
    inc astar_open_count
    rts
.endproc

; astar_unpack_entry - astar_scan_posのopen list項目をほどく
; 破壊: A, X
.proc astar_unpack_entry
    ldx astar_scan_pos
    lda astar_open_lo,x
    and #31
    sta astar_entry_x
    lda astar_open_lo,x
    lsr a
    lsr a
    lsr a
    lsr a
    lsr a
    sta astar_entry_y
    lda astar_open_hi,x
    and #3
    asl a
    asl a
    asl a
    ora astar_entry_y
    sta astar_entry_y
    lda astar_open_hi,x
    lsr a
    lsr a
    sta astar_entry_g
    rts
.endproc

; astar_pop_best - 最小f値の項目を取り出し、astar_cur_x/y/gへ入れる
; out: A=1 取り出した / 0 open listが空。破壊: A, X, Y
.proc astar_pop_best
    lda astar_open_count
    bne @scan
    lda #0
    rts
@scan:
    lda #255
    sta astar_best_f
    lda #0
    sta astar_best_pos
    sta astar_scan_pos
@loop:
    jsr astar_unpack_entry
    lda astar_entry_x
    sec
    sbc player_x
    bcs @dxPos
    eor #$FF
    clc
    adc #1
@dxPos:
    sta astar_entry_h
    lda astar_entry_y
    sec
    sbc player_y
    bcs @dyPos
    eor #$FF
    clc
    adc #1
@dyPos:
    clc
    adc astar_entry_h
    sta astar_entry_h
    clc
    adc astar_entry_g
    sta astar_entry_f
    cmp astar_best_f
    bcs @next
    sta astar_best_f
    lda astar_scan_pos
    sta astar_best_pos
@next:
    inc astar_scan_pos
    lda astar_scan_pos
    cmp astar_open_count
    bcc @loop
    lda astar_best_pos
    sta astar_scan_pos
    jsr astar_unpack_entry
    lda astar_entry_x
    sta astar_cur_x
    lda astar_entry_y
    sta astar_cur_y
    lda astar_entry_g
    sta astar_cur_g
    dec astar_open_count
    lda astar_best_pos
    cmp astar_open_count
    beq @done
    ldx astar_open_count
    ldy astar_best_pos
    lda astar_open_lo,x
    sta astar_open_lo,y
    lda astar_open_hi,x
    sta astar_open_hi,y
@done:
    lda #1
    rts
.endproc

; astar_find_open - astar_next_x/yと同じopen list項目を探す
; out: A=1 見つけた / 0 ない。見つけた位置はastar_scan_pos、
;      既存のg値はastar_entry_g。破壊: A, X
.proc astar_find_open
    lda #0
    sta astar_scan_pos
@loop:
    lda astar_scan_pos
    cmp astar_open_count
    bcs @notFound
    jsr astar_unpack_entry
    lda astar_entry_x
    cmp astar_next_x
    bne @next
    lda astar_entry_y
    cmp astar_next_y
    beq @found
@next:
    inc astar_scan_pos
    jmp @loop
@found:
    lda #1
    rts
@notFound:
    lda #0
    rts
.endproc

; astar_update_open_g - astar_scan_posの項目のg値をastar_next_gへ直す
; 破壊: A, X
.proc astar_update_open_g
    ldx astar_scan_pos
    lda astar_open_hi,x
    and #3
    sta astar_entry_y
    lda astar_next_g
    asl a
    asl a
    ora astar_entry_y
    sta astar_open_hi,x
    rts
.endproc

; astar_expand_cur - astar_cur_x/y/gの隣接セルをopen listへ入れる
; out: A=1 続行できる / 0 open listが溢れた。破壊: A, X, Y
.proc astar_expand_cur
    lda #0
    sta astar_dir
@dirLoop:
    ldx astar_dir
    lda astar_cur_x
    clc
    adc dir_dx,x
    sta astar_next_x
    cmp #MAP_W
    bcs @nextDir
    lda astar_cur_y
    clc
    adc dir_dy,x
    sta astar_next_y
    cmp #MAP_H
    bcs @nextDir
    lda astar_cur_g
    clc
    adc #1
    sta astar_next_g
    cmp #64
    bcs @nextDir
    lda astar_next_x
    sta calc_x
    lda astar_next_y
    sta calc_y
    jsr map_ptr_set
    ldy #0
    lda (map_ptr),y
    sta astar_cell
    and #TILE_MASK
    cmp #TILE_WALL
    beq @nextDir
    jsr enemy_at
    cmp #$FF
    bne @nextDir
    lda astar_cell
    and #ASTAR_CLOSED
    bne @nextDir
    lda astar_dir
    eor #1
    sta astar_parent_dir
    lda astar_cell
    and #ASTAR_VISITED
    beq @newCell
    jsr astar_find_open
    beq @nextDir
    lda astar_next_g
    cmp astar_entry_g
    bcs @nextDir
    jsr astar_mark_visited
    jsr astar_update_open_g
    jmp @nextDir
@newCell:
    lda astar_open_count
    cmp #ASTAR_OPEN_MAX
    bcs @fail
    jsr astar_mark_visited
    jsr astar_push_next
@nextDir:
    inc astar_dir
    lda astar_dir
    cmp #4
    bcc @dirLoop
    lda #1
    rts
@fail:
    lda #0
    rts
.endproc

; astar_step - calc_iの敵をA*の最短経路で1歩動かす
; out: A=1 動いた / 0 探索または移動に失敗。破壊: A, X, Y
.proc astar_step
    jsr astar_clear_annotations
    lda #0
    sta astar_open_count
    sta astar_next_g
    sta astar_parent_dir
    ldx calc_i
    ENT_LOAD_X
    sta astar_next_x
    ENT_LOAD_Y
    sta astar_next_y
    jsr astar_mark_visited
    jsr astar_push_next
@searchLoop:
    jsr astar_pop_best
    bne @popped
    jmp @fail
@popped:
    lda astar_cur_x
    sta calc_x
    lda astar_cur_y
    sta calc_y
    jsr map_ptr_set
    ldy #0
    lda (map_ptr),y
    sta astar_cell
    and #ASTAR_CLOSED
    bne @searchLoop
    lda astar_cur_x
    cmp player_x
    bne @expand
    lda astar_cur_y
    cmp player_y
    beq @reconstruct
@expand:
    lda astar_cell
    ora #ASTAR_CLOSED
    ldy #0
    sta (map_ptr),y
    jsr astar_expand_cur
    beq @fail
    jmp @searchLoop
@reconstruct:
    lda #0
    sta astar_path_steps
@backLoop:
    inc astar_path_steps
    lda astar_path_steps
    cmp #64
    bcs @fail
    lda astar_cur_x
    sta calc_x
    lda astar_cur_y
    sta calc_y
    jsr map_ptr_set
    ldy #0
    lda (map_ptr),y
    lsr a
    lsr a
    lsr a
    lsr a
    and #3
    sta astar_parent_dir
    ldx astar_parent_dir
    lda astar_cur_x
    clc
    adc dir_dx,x
    sta astar_next_x
    lda astar_cur_y
    clc
    adc dir_dy,x
    sta astar_next_y
    ldx calc_i
    ENT_LOAD_X
    cmp astar_next_x
    bne @moveBack
    ENT_LOAD_Y
    cmp astar_next_y
    beq @firstStep
@moveBack:
    lda astar_next_x
    sta astar_cur_x
    lda astar_next_y
    sta astar_cur_y
    jmp @backLoop
@firstStep:
    lda astar_parent_dir
    eor #1
    tax
    lda dir_dx,x
    sta calc_dx
    lda dir_dy,x
    sta calc_dy
    jsr enemy_step
    rts
@fail:
    lda #0
    rts
.endproc
