; ============================================================
; state_game.s - PAIR DROP 本体
; 6列x12行フィールドへ2個ペアを落とし、4つ以上同色連結で消す。
; 左右移動、下で加速、A/B回転、連鎖、スコア、次ペア表示。
; ============================================================

.include "constants.inc"
.include "ram.inc"

.import ppu_rendering_off, ppu_rendering_on, clear_nametable
.import ppu_wait_vblank_start, ppu_oam_dma
.import draw_string, build_oam
.import common_init, common_close
.import state_pause_enter, state_pause_loop
.import rng_init, rng_next
.import sound_play_sfx, sfx_beep_desc
.import noise_play
.import vram_queue_clear

.export state_game_enter, state_game_loop, state_game_redraw

FIELD_COL = 12
FIELD_ROW = 6

.segment "RODATA"
str_name:  .byte "PAIR DROP", 0
str_score: .byte "SCORE", 0
str_next:  .byte "NEXT", 0
str_help:  .byte "LR MOVE DOWN FAST A/B ROT", 0
str_over:  .byte "GAME OVER", 0
str_retry: .byte "START RETRY", 0
color_tiles: .byte " RGB"
dir_dx: .byte 0, 1, 0, $FF
dir_dy: .byte $FF, 0, 1, 0
row_off: .byte 0,6,12,18,24,30,36,42,48,54,60,66
attr_table:
    .byte $55,$55,$D5,$F5,$F5,$55,$55,$55
    .byte $55,$55,$99,$0A,$8A,$15,$55,$55
    .byte $55,$55,$99,$00,$88,$55,$55,$55
    .byte $55,$55,$99,$00,$88,$55,$55,$55
    .byte $55,$55,$99,$A0,$A8,$55,$55,$55
    .byte $55,$55,$55,$55,$55,$55,$55,$55
    .byte $55,$55,$55,$55,$55,$55,$55,$55
    .byte $55,$55,$55,$55,$55,$55,$55,$55
score_place_lo: .byte <10000,<1000,<100,<10,<1
score_place_hi: .byte >10000,>1000,>100,>10,>1

.segment "CODE"

; draw_str_at - ptr0の文字列を row/col へ。in: A=row, Y=col, ptr0。破壊: A, X, Y
.macro DRAW_STR label, row, col
    lda #<label
    sta ptr0
    lda #>label
    sta ptr0+1
    lda #>(BG_NT_ADDR + row*32 + col)
    ldy #<(BG_NT_ADDR + row*32 + col)
    jsr draw_string
.endmacro

; cell_index - pd_cell_x/y から添字をXへ。破壊: A, X
.proc cell_index
    ldx pd_cell_y
    lda row_off,x
    clc
    adc pd_cell_x
    tax
    rts
.endproc

; cell_empty - pd_cell_x/y が空きならA=1。破壊: A, X
.proc cell_empty
    lda pd_cell_x
    cmp #6
    bcs @no
    lda pd_cell_y
    cmp #12
    bcs @no
    jsr cell_index
    lda pd_field,x
    bne @no
    lda #1
    rts
@no:
    lda #0
    rts
.endproc

; try_place - pd_try_x/y/dir に置けるならA=1。破壊: A, X, Y
.proc try_place
    lda pd_try_x
    sta pd_cell_x
    lda pd_try_y
    sta pd_cell_y
    jsr cell_empty
    beq @no
    ldx pd_try_dir
    lda pd_try_x
    clc
    adc dir_dx,x
    sta pd_sub_x
    sta pd_cell_x
    lda pd_try_y
    clc
    adc dir_dy,x
    sta pd_sub_y
    sta pd_cell_y
    jsr cell_empty
    rts
@no:
    lda #0
    rts
.endproc

; random_color - 1-3を返す (3色イージーモード)。破壊: A, Y
.proc random_color
    jsr rng_next
@mod:
    cmp #3
    bcc @done
    sec
    sbc #3
    jmp @mod
@done:
    clc
    adc #1
    rts
.endproc

; spawn_pair - 次ペアを現在にし、新しい次を作る。置けなければゲームオーバー。破壊: A, X, Y
.proc spawn_pair
    lda pd_next_a
    sta pd_color_a
    lda pd_next_b
    sta pd_color_b
    jsr random_color
    sta pd_next_a
    jsr random_color
    sta pd_next_b
    lda #2
    sta pd_axis_x
    lda #1
    sta pd_axis_y
    lda #0
    sta pd_dir
    lda #30
    sta pd_fall_timer
    lda pd_axis_x
    sta pd_try_x
    lda pd_axis_y
    sta pd_try_y
    lda pd_dir
    sta pd_try_dir
    jsr try_place
    bne @ok
    lda #1
    sta pd_over
@ok:
    rts
.endproc

; draw_field - フィールドと次ペアとスコアを描く。描画OFF中。破壊: A, X, Y
.proc draw_field
    lda #0
    sta pd_draw_i
@rowLoop:
    lda PPUSTATUS
    lda pd_draw_i
    clc
    adc #FIELD_ROW
    sta pd_cell_y
    and #7
    asl a
    asl a
    asl a
    asl a
    asl a
    clc
    adc #FIELD_COL
    sta pd_sub_x
    lda pd_cell_y
    lsr a
    lsr a
    lsr a
    clc
    adc #>BG_NT_ADDR
    sta PPUADDR
    lda pd_sub_x
    sta PPUADDR
    ldx pd_draw_i
    lda row_off,x
    tax
    ldy #6
@colLoop:
    lda pd_field,x
    sty pd_sub_y
    tay
    lda color_tiles,y
    sta PPUDATA
    ldy pd_sub_y
    inx
    dey
    bne @colLoop
    inc pd_draw_i
    lda pd_draw_i
    cmp #12
    bcc @rowLoop
    ; 次ペア (行6,7 列22)
    lda PPUSTATUS
    lda #>(BG_NT_ADDR + 6*32 + 22)
    sta PPUADDR
    lda #<(BG_NT_ADDR + 6*32 + 23)
    sta PPUADDR
    ldx pd_next_b
    lda color_tiles,x
    sta PPUDATA
    lda PPUSTATUS
    lda #>(BG_NT_ADDR + 7*32 + 22)
    sta PPUADDR
    lda #<(BG_NT_ADDR + 7*32 + 23)
    sta PPUADDR
    ldx pd_next_a
    lda color_tiles,x
    sta PPUDATA
    ; スコア5桁 (行5 列3)
    lda pd_score_lo
    sta pd_score_work_lo
    lda pd_score_hi
    sta pd_score_work_hi
    lda PPUSTATUS
    lda #>(BG_NT_ADDR + 5*32 + 3)
    sta PPUADDR
    lda #<(BG_NT_ADDR + 5*32 + 3)
    sta PPUADDR
    ldx #0
@digitLoop:
    lda #0
    sta pd_digit
@subLoop:
    lda pd_score_work_hi
    cmp score_place_hi,x
    bcc @digitDone
    bne @sub
    lda pd_score_work_lo
    cmp score_place_lo,x
    bcc @digitDone
@sub:
    lda pd_score_work_lo
    sec
    sbc score_place_lo,x
    sta pd_score_work_lo
    lda pd_score_work_hi
    sbc score_place_hi,x
    sta pd_score_work_hi
    inc pd_digit
    jmp @subLoop
@digitDone:
    lda pd_digit
    clc
    adc #'0'
    sta PPUDATA
    inx
    cpx #5
    bcc @digitLoop
    rts
.endproc

; state_game_redraw - 画面全体を描く。描画OFF中。破壊: A, X, Y
.proc state_game_redraw
    lda #>BG_NT_ADDR
    jsr clear_nametable
    DRAW_STR str_name, 2, 11
    DRAW_STR str_score, 4, 3
    DRAW_STR str_next, 4, 22
    DRAW_STR str_help, 26, 3
    ; 枠
    lda PPUSTATUS
    lda #>(BG_NT_ADDR + 5*32 + 11)
    sta PPUADDR
    lda #<(BG_NT_ADDR + 5*32 + 11)
    sta PPUADDR
    lda #'+'
    sta PPUDATA
    ldx #6
@top:
    lda #'-'
    sta PPUDATA
    dex
    bne @top
    lda #'+'
    sta PPUDATA
    lda PPUSTATUS
    lda #>(BG_NT_ADDR + 18*32 + 11)
    sta PPUADDR
    lda #<(BG_NT_ADDR + 18*32 + 11)
    sta PPUADDR
    lda #'+'
    sta PPUDATA
    ldx #6
@bottom:
    lda #'-'
    sta PPUDATA
    dex
    bne @bottom
    lda #'+'
    sta PPUDATA
    ldx #12
    lda #6
    sta pd_draw_i
@side:
    lda PPUSTATUS
    lda pd_draw_i
    and #7
    asl a
    asl a
    asl a
    asl a
    asl a
    clc
    adc #11
    sta pd_sub_x
    lda pd_draw_i
    lsr a
    lsr a
    lsr a
    clc
    adc #>BG_NT_ADDR
    sta PPUADDR
    lda pd_sub_x
    sta PPUADDR
    lda #'|'
    sta PPUDATA
    lda PPUSTATUS
    lda pd_sub_x
    clc
    adc #7
    sta pd_sub_x
    lda pd_draw_i
    lsr a
    lsr a
    lsr a
    clc
    adc #>BG_NT_ADDR
    sta PPUADDR
    lda pd_sub_x
    sta PPUADDR
    lda #'|'
    sta PPUDATA
    inc pd_draw_i
    dex
    bne @side
    ; 属性テーブル: フィールド=BG0、枠=BG2、題名=BG3、他=BG1
    lda PPUSTATUS
    lda #$23
    sta PPUADDR
    lda #$C0
    sta PPUADDR
    ldx #0
@attrLoop:
    lda attr_table,x
    sta PPUDATA
    inx
    cpx #64
    bne @attrLoop
    jsr draw_field
    lda pd_over
    beq @done
    DRAW_STR str_over, 10, 11
    DRAW_STR str_retry, 12, 10
@done:
    rts
.endproc

; full_redraw - 描画を止めて描き直し再開。破壊: A, X, Y
.proc full_redraw
    jsr ppu_rendering_off
    jsr vram_queue_clear
    jsr state_game_redraw
    jsr build_oam
    jsr ppu_wait_vblank_start
    jsr ppu_oam_dma
    jsr ppu_rendering_on
    rts
.endproc

; apply_gravity - 各列を下へ詰める。破壊: A, X, Y
.proc apply_gravity
    lda #0
    sta pd_grav_col
@colLoop:
    lda #11
    sta pd_grav_write
    lda #11
    sta pd_grav_row
@rowLoop:
    lda pd_grav_col
    sta pd_cell_x
    lda pd_grav_row
    sta pd_cell_y
    jsr cell_index
    lda pd_field,x
    beq @next
    sta pd_group_color
    lda #0
    sta pd_field,x
    lda pd_grav_col
    sta pd_cell_x
    lda pd_grav_write
    sta pd_cell_y
    jsr cell_index
    lda pd_group_color
    sta pd_field,x
    dec pd_grav_write
@next:
    lda pd_grav_row
    beq @colDone
    dec pd_grav_row
    jmp @rowLoop
@colDone:
    inc pd_grav_col
    lda pd_grav_col
    cmp #6
    bcc @colLoop
    rts
.endproc

; flood_mark - pd_scan_i の連結成分を pd_mark に印し pd_group_count を数える。破壊: A, X, Y
.proc flood_mark
    ldx pd_scan_i
    lda pd_field,x
    sta pd_group_color
    lda #0
    sta pd_group_count
    sta pd_stack_ptr
    lda pd_scan_i
    ldx pd_stack_ptr
    sta pd_stack,x
    inc pd_stack_ptr
    ldx pd_scan_i
    lda #2
    sta pd_mark,x
@pop:
    lda pd_stack_ptr
    beq @done
    dec pd_stack_ptr
    ldx pd_stack_ptr
    lda pd_stack,x
    sta pd_scan_i
    inc pd_group_count
    ; 座標へ分解
    lda #0
    sta pd_cell_y
    lda pd_scan_i
@div:
    cmp #6
    bcc @divDone
    sec
    sbc #6
    inc pd_cell_y
    jmp @div
@divDone:
    sta pd_cell_x
    ; 左
    lda pd_cell_x
    beq @right
    lda pd_scan_i
    sec
    sbc #1
    jsr visit
@right:
    lda pd_cell_x
    cmp #5
    bcs @up
    lda pd_scan_i
    clc
    adc #1
    jsr visit
@up:
    lda pd_cell_y
    beq @down
    lda pd_scan_i
    sec
    sbc #6
    jsr visit
@down:
    lda pd_cell_y
    cmp #11
    bcs @pop
    lda pd_scan_i
    clc
    adc #6
    jsr visit
    jmp @pop
@done:
    rts
.endproc

; visit - A=添字、同色で未印なら印して積む。破壊: A, X
.proc visit
    tax
    lda pd_mark,x
    bne @done
    lda pd_field,x
    cmp pd_group_color
    bne @done
    lda #2
    sta pd_mark,x
    txa
    ldx pd_stack_ptr
    sta pd_stack,x
    inc pd_stack_ptr
@done:
    rts
.endproc

; resolve_chains - 消去と重力を繰り返す。破壊: A, X, Y
.proc resolve_chains
    lda #0
    sta pd_chain
@chainLoop:
    ldx #71
    lda #0
@clearMark:
    sta pd_mark,x
    dex
    bpl @clearMark
    lda #0
    sta pd_erased
    sta pd_scan_i
@scan:
    ldx pd_scan_i
    lda pd_field,x
    beq @scanNext
    lda pd_mark,x
    bne @scanNext
    lda pd_scan_i
    sta pd_grav_col
    jsr flood_mark
    lda pd_group_count
    cmp #4
    bcc @scanNext2
    ; 印のうち同色を消す
    ldx #71
@erase:
    lda pd_mark,x
    cmp #2
    bne @eraseNext
    lda #0
    sta pd_field,x
    inc pd_erased
@eraseNext:
    dex
    bpl @erase
@scanNext2:
    ldx #71
@markDone:
    lda pd_mark,x
    cmp #2
    bne @markNext
    lda #1
    sta pd_mark,x
@markNext:
    dex
    bpl @markDone
    lda pd_grav_col
    sta pd_scan_i
@scanNext:
    inc pd_scan_i
    lda pd_scan_i
    cmp #72
    bcc @scan
    lda pd_erased
    beq @done
    inc pd_chain
    ; スコア += 消去数 * 10 * 連鎖数
    ldx pd_erased
@scoreLoop:
    ldy pd_chain
@scoreInner:
    lda pd_score_lo
    clc
    adc #10
    sta pd_score_lo
    lda pd_score_hi
    adc #0
    sta pd_score_hi
    dey
    bne @scoreInner
    dex
    bne @scoreLoop
    lda #NOISE_EXPLODE_SM
    jsr noise_play
    jsr apply_gravity
    jmp @chainLoop
@done:
    rts
.endproc

; lock_pair - 現在ペアをフィールドへ書き、消去処理と次ペア。破壊: A, X, Y
.proc lock_pair
    lda pd_axis_x
    sta pd_cell_x
    lda pd_axis_y
    sta pd_cell_y
    jsr cell_index
    lda pd_color_a
    sta pd_field,x
    ldx pd_dir
    lda pd_axis_x
    clc
    adc dir_dx,x
    sta pd_cell_x
    lda pd_axis_y
    clc
    adc dir_dy,x
    sta pd_cell_y
    jsr cell_index
    lda pd_color_b
    sta pd_field,x
    jsr apply_gravity
    jsr resolve_chains
    jsr spawn_pair
    jsr full_redraw
    rts
.endproc

; state_game_enter - 初期化して開始。破壊: A, X, Y
.proc state_game_enter
    lda #STATE_GAME
    sta game_state
    lda frame_counter
    jsr rng_init
    ldx #71
    lda #0
@clear:
    sta pd_field,x
    dex
    bpl @clear
    lda #0
    sta pd_over
    sta pd_score_lo
    sta pd_score_hi
    sta pd_chain
    jsr random_color
    sta pd_next_a
    jsr random_color
    sta pd_next_b
    jsr spawn_pair
    jsr full_redraw
    rts
.endproc

; try_move - pd_try_* へ動けたら現在位置へ反映しA=1。破壊: A, X, Y
.proc try_move
    jsr try_place
    beq @no
    lda pd_try_x
    sta pd_axis_x
    lda pd_try_y
    sta pd_axis_y
    lda pd_try_dir
    sta pd_dir
    lda #1
    rts
@no:
    lda #0
    rts
.endproc

; state_game_loop - 本体ループ。破壊: A, X, Y (戻らない)
.proc state_game_loop
@frame:
    jsr common_init
    lda pd_over
    beq @playing
    lda pad1_pressed
    and #BTN_START
    bne @retry
    jmp @draw
@retry:
    jsr state_game_enter
    jmp @draw
@playing:
    lda pad1_pressed
    and #BTN_START
    beq @input
    jsr state_pause_enter
    jsr common_close
    jmp state_pause_loop
@input:
    ; 回転 A=時計回り B=反時計回り
    lda pad1_pressed
    and #BTN_A
    beq @chkB
    lda pd_axis_x
    sta pd_try_x
    lda pd_axis_y
    sta pd_try_y
    lda pd_dir
    clc
    adc #1
    and #3
    sta pd_try_dir
    jsr try_move
@chkB:
    lda pad1_pressed
    and #BTN_B
    beq @chkLR
    lda pd_axis_x
    sta pd_try_x
    lda pd_axis_y
    sta pd_try_y
    lda pd_dir
    clc
    adc #3
    and #3
    sta pd_try_dir
    jsr try_move
@chkLR:
    lda pad1
    and #(BTN_LEFT|BTN_RIGHT)
    bne @lrHeld
    lda #0
    sta pd_repeat
    jmp @fall
@lrHeld:
    lda pad1_pressed
    and #(BTN_LEFT|BTN_RIGHT)
    bne @lrDo
    dec pd_repeat
    bne @fall
    lda #6
    sta pd_repeat
    jmp @lrMove
@lrDo:
    lda #14
    sta pd_repeat
@lrMove:
    lda pd_axis_y
    sta pd_try_y
    lda pd_dir
    sta pd_try_dir
    lda pad1
    and #BTN_LEFT
    beq @right
    lda pd_axis_x
    sec
    sbc #1
    sta pd_try_x
    jsr try_move
    jmp @fall
@right:
    lda pd_axis_x
    clc
    adc #1
    sta pd_try_x
    jsr try_move
@fall:
    dec pd_fall_timer
    lda pad1
    and #BTN_DOWN
    beq @chkFall
    lda pd_fall_timer
    cmp #3
    bcc @chkFall
    lda #2
    sta pd_fall_timer
@chkFall:
    lda pd_fall_timer
    bne @draw
    lda #30
    sta pd_fall_timer
    lda pd_axis_x
    sta pd_try_x
    lda pd_axis_y
    clc
    adc #1
    sta pd_try_y
    lda pd_dir
    sta pd_try_dir
    jsr try_move
    bne @draw
    jsr lock_pair
@draw:
    jsr build_oam
    jsr common_close
    jmp @frame
.endproc
