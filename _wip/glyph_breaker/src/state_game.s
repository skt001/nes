; ============================================================
; state_game.s - ゲーム本編(GLYPH BREAKER)
; ============================================================

.include "constants.inc"
.include "ram.inc"
.include "text.inc"

.import ppu_rendering_off, ppu_rendering_on, clear_nametable
.import ppu_wait_vblank_start, ppu_oam_dma, ppu_write_attr_table
.import game_attr_table
.import stage_ptr_lo, stage_ptr_hi, stage_name_lo, stage_name_hi
.import brick_row_off, brick_tile_left, brick_tile_right, brick_row_pts
.import draw_string
.import num_dec5, num_dec3
.import build_oam
.import rng_next
.import sound_play_bgm, sound_play_sfx, noise_play
.import game_bgm_desc
.import sfx_wall_desc, sfx_paddle_desc, sfx_chip_desc
.import sfx_brick_desc, sfx_power_desc, sfx_miss_desc, sfx_clear_desc
.import common_init, common_close
.import state_pause_enter, state_pause_loop
.import state_clear_enter, state_clear_loop
.import state_gameover_enter, state_gameover_loop
.import state_title_enter, state_title_loop
.import vram_queue_put, vram_queue_clear

.export state_game_enter
.export state_game_next_stage
.export state_game_redraw
.export state_game_loop

.segment "RODATA"

; ブロック行(0..7 -> NT行4..11)の先頭PPUアドレス
brick_nt_row_hi:
    .byte >(BG_NT_ADDR + 4*32), >(BG_NT_ADDR + 5*32)
    .byte >(BG_NT_ADDR + 6*32), >(BG_NT_ADDR + 7*32)
    .byte >(BG_NT_ADDR + 8*32), >(BG_NT_ADDR + 9*32)
    .byte >(BG_NT_ADDR + 10*32), >(BG_NT_ADDR + 11*32)

brick_nt_row_lo:
    .byte <(BG_NT_ADDR + 4*32), <(BG_NT_ADDR + 5*32)
    .byte <(BG_NT_ADDR + 6*32), <(BG_NT_ADDR + 7*32)
    .byte <(BG_NT_ADDR + 8*32), <(BG_NT_ADDR + 9*32)
    .byte <(BG_NT_ADDR + 10*32), <(BG_NT_ADDR + 11*32)

; ボール速度レベル(0..3)ごとの基本|vy| (符号なし8.8固定小数点)
speed_vy_lo:
    .byte $80, $E0, $40, $A0

speed_vy_hi:
    .byte $01, $01, $02, $02

; パドルヒットゾーン(0..6)ごとのvx (符号付き8.8固定小数点)
;   -2.25, -1.50, -0.75, +0.50(符号維持), +0.75, +1.50, +2.25
bounce_vx_lo:
    .byte $C0, $80, $40, $80, $C0, $80, $40

bounce_vx_hi:
    .byte $FD, $FE, $FF, $00, $00, $01, $02

str_hud_scr:
    .byte "SCR", 0

str_hud_hi:
    .byte "HI", 0

str_hud_stg:
    .byte "STG", 0

str_hud_life:
    .byte "LIFE", 0

str_hud_brk:
    .byte "BRK", 0

str_wall_top:
    .byte "+----------------------------+", 0

.segment "CODE"

; ------------------------------------------------------------
; paddle_set_normal - パドル幅を通常(32px)に戻す
; 破壊: A
; ------------------------------------------------------------
.proc paddle_set_normal
    lda wide_timer
    beq @apply
    lda #0
    sta wide_timer
    lda paddle_x
    clc
    adc #8                  ; 中央を保つため右へ8px寄せる
    sta paddle_x
@apply:
    lda #PADDLE_NORMAL_W
    sta paddle_w
    lda #PADDLE_NORMAL_TILES
    sta paddle_tiles
    lda #PADDLE_NORMAL_MAX_X
    sta paddle_max_x
    lda paddle_x
    cmp paddle_max_x
    bcc @ok
    lda paddle_max_x
    sta paddle_x
@ok:
    rts
.endproc

; ------------------------------------------------------------
; paddle_set_wide - パドル幅をワイド(48px)にする
; 破壊: A
; ------------------------------------------------------------
.proc paddle_set_wide
    lda wide_timer
    bne @refresh
    lda paddle_x
    cmp #(PADDLE_MIN_X + 8)
    bcs @shiftLeft
    lda #PADDLE_MIN_X
    sta paddle_x
    jmp @refresh
@shiftLeft:
    sec
    sbc #8
    sta paddle_x
@refresh:
    lda #WIDE_TICKS
    sta wide_timer
    lda #PADDLE_WIDE_W
    sta paddle_w
    lda #PADDLE_WIDE_TILES
    sta paddle_tiles
    lda #PADDLE_WIDE_MAX_X
    sta paddle_max_x
    lda paddle_x
    cmp paddle_max_x
    bcc @ok
    lda paddle_max_x
    sta paddle_x
@ok:
    rts
.endproc

; ------------------------------------------------------------
; ball_reset_on_paddle - ボールをパドル上に載せる
; 破壊: A
; ------------------------------------------------------------
.proc ball_reset_on_paddle
    lda #1
    sta ball_stuck
    lda #0
    sta ball_x_lo
    sta ball_y_lo
    lda paddle_w
    lsr a
    clc
    adc paddle_x
    sec
    sbc #4
    sta ball_x_hi
    lda #(PADDLE_Y - 8)
    sta ball_y_hi
    rts
.endproc

; ------------------------------------------------------------
; stage_load - stage_idx のステージデータを bricks[] へ展開
; 破壊: A, X, Y
; ------------------------------------------------------------
.proc stage_load
    ldx stage_idx
    lda stage_ptr_lo,x
    sta ptr0
    lda stage_ptr_hi,x
    sta ptr0+1

    lda #0
    sta bricks_left
    ldy #0
@copyLoop:
    lda (ptr0),y
    sta bricks,y
    beq @empty
    inc bricks_left
@empty:
    iny
    cpy #BRICK_COUNT_MAX
    bne @copyLoop

    lda #PADDLE_START_X
    sta paddle_x
    lda #0
    sta wide_timer
    sta pwr_active
    sta spark_timer
    jsr paddle_set_normal
    lda #1
    sta combo
    jsr ball_reset_on_paddle
    lda #$07
    sta hud_dirty
    rts
.endproc

; ------------------------------------------------------------
; state_game_redraw - 現在のゲーム画面をまるごと描き直す(描画OFF前提)
;   bricks[] の現在値を使うためポーズ復帰でも状態が保たれる
; 破壊: A, X, Y
; ------------------------------------------------------------
.proc state_game_redraw
    lda #>BG_NT_ADDR
    jsr clear_nametable

    lda #<game_attr_table
    sta ptr0
    lda #>game_attr_table
    sta ptr0+1
    jsr ppu_write_attr_table

    ; 上壁(Row 2, Col 1..30)
    DRAW_STR str_wall_top, 2, 1

    ; 左右壁(Rows 3..27, Col 1 & Col 30)
    lda #3
    sta stage_draw_r
@wallLoop:
    lda stage_draw_r
    lsr a
    lsr a
    lsr a
    clc
    adc #>BG_NT_ADDR
    sta brick_nt_hi
    lda stage_draw_r
    and #7
    asl a
    asl a
    asl a
    asl a
    asl a
    sta brick_nt_lo

    lda PPUSTATUS
    lda brick_nt_hi
    sta PPUADDR
    lda brick_nt_lo
    clc
    adc #1
    sta PPUADDR
    lda #'|'
    sta PPUDATA

    lda brick_nt_hi
    sta PPUADDR
    lda brick_nt_lo
    clc
    adc #30
    sta PPUADDR
    lda #'|'
    sta PPUDATA

    inc stage_draw_r
    lda stage_draw_r
    cmp #28
    bne @wallLoop

    ; HUD固定ラベル
    DRAW_STR str_hud_scr, 0, 1
    DRAW_STR str_hud_hi, 0, 11
    DRAW_STR str_hud_stg, 1, 1
    DRAW_STR str_hud_life, 1, 9
    DRAW_STR str_hud_brk, 1, 21

    ; HUD数値: SCORE
    lda score_lo
    ldy score_hi
    jsr num_dec5
    DRAW_STR num_buf, 0, 5

    ; HUD数値: HI
    lda hiscore_lo
    ldy hiscore_hi
    jsr num_dec5
    DRAW_STR num_buf, 0, 14

    ; HUD数値: STAGE(2桁)
    lda stage_num
    jsr num_dec3
    lda #<(num_buf+1)
    sta ptr0
    lda #>(num_buf+1)
    sta ptr0+1
    lda #>(BG_NT_ADDR + 1*32 + 5)
    ldy #<(BG_NT_ADDR + 1*32 + 5)
    jsr draw_string

    ; HUDアイコン: LIVES
    lda PPUSTATUS
    lda #>(BG_NT_ADDR + 1*32 + 14)
    sta PPUADDR
    lda #<(BG_NT_ADDR + 1*32 + 14)
    sta PPUADDR
    ldx #0
@lifeLoop:
    cpx lives
    bcc @lifeOn
    lda #' '
    jmp @lifePut
@lifeOn:
    lda #'o'
@lifePut:
    sta PPUDATA
    inx
    cpx #MAX_LIVES
    bne @lifeLoop

    ; HUD数値: BRK(2桁)
    lda bricks_left
    jsr num_dec3
    lda #<(num_buf+1)
    sta ptr0
    lda #>(num_buf+1)
    sta ptr0+1
    lda #>(BG_NT_ADDR + 1*32 + 25)
    ldy #<(BG_NT_ADDR + 1*32 + 25)
    jsr draw_string

    ; HUD数値: COMBO
    lda PPUSTATUS
    lda #>(BG_NT_ADDR + 1*32 + 29)
    sta PPUADDR
    lda #<(BG_NT_ADDR + 1*32 + 29)
    sta PPUADDR
    lda #'x'
    sta PPUDATA
    lda combo
    clc
    adc #'0'
    sta PPUDATA

    ; ブロック描画(Rows 0..7, Cols 0..11)
    lda #0
    sta stage_draw_r
    sta stage_draw_i
@rowLoop:
    ldx stage_draw_r
    lda brick_nt_row_hi,x
    sta brick_nt_hi
    lda brick_nt_row_lo,x
    clc
    adc #BRICK_NT_COL
    sta brick_nt_lo

    lda PPUSTATUS
    lda brick_nt_hi
    sta PPUADDR
    lda brick_nt_lo
    sta PPUADDR

    lda #0
    sta stage_draw_c
@colLoop:
    ldx stage_draw_i
    lda bricks,x
    tax
    lda brick_tile_left,x
    sta PPUDATA
    lda brick_tile_right,x
    sta PPUDATA
    inc stage_draw_i
    inc stage_draw_c
    lda stage_draw_c
    cmp #BRICK_COLS
    bne @colLoop

    inc stage_draw_r
    lda stage_draw_r
    cmp #BRICK_ROWS
    bne @rowLoop

    ; ステージ名(Row 28, Col 8)
    ldx stage_idx
    lda stage_name_lo,x
    sta ptr0
    lda stage_name_hi,x
    sta ptr0+1
    lda #>(BG_NT_ADDR + 28*32 + 8)
    ldy #<(BG_NT_ADDR + 28*32 + 8)
    jsr draw_string

    lda #0
    sta hud_dirty
    rts
.endproc

; ------------------------------------------------------------
; state_game_enter - 新規ゲーム開始
; 破壊: A, X, Y
; ------------------------------------------------------------
.proc state_game_enter
    lda #STATE_GAME
    sta game_state
    lda #0
    sta score_lo
    sta score_hi
    sta stage_idx
    sta stage_speed
    sta ball_speed_lvl
    lda #1
    sta stage_num
    lda #START_LIVES
    sta lives

    jsr stage_load

    lda #<game_bgm_desc
    ldy #>game_bgm_desc
    jsr sound_play_bgm

    jsr ppu_rendering_off
    jsr vram_queue_clear
    jsr state_game_redraw
    jsr build_oam
    jsr ppu_wait_vblank_start
    jsr ppu_oam_dma
    jsr ppu_rendering_on
    rts
.endproc

; ------------------------------------------------------------
; state_game_next_stage - 次のステージ開始
; 破壊: A, X, Y
; ------------------------------------------------------------
.proc state_game_next_stage
    lda #STATE_GAME
    sta game_state

    inc stage_num
    inc stage_idx
    lda stage_idx
    cmp #NUM_STAGES
    bcc @noWrap
    lda #0
    sta stage_idx
    inc stage_speed
    lda stage_speed
    cmp #4
    bcc @noWrap
    lda #3
    sta stage_speed
@noWrap:
    lda stage_idx
    clc
    adc stage_speed
    cmp #4
    bcc @spdOk
    lda #3
@spdOk:
    sta ball_speed_lvl

    jsr stage_load

    jsr ppu_rendering_off
    jsr vram_queue_clear
    jsr state_game_redraw
    jsr build_oam
    jsr ppu_wait_vblank_start
    jsr ppu_oam_dma
    jsr ppu_rendering_on
    rts
.endproc

; ------------------------------------------------------------
; add_score - score_add_lo/hi をスコアへ加算(65535上限・HI更新)
; 破壊: A
; ------------------------------------------------------------
.proc add_score
    clc
    lda score_lo
    adc score_add_lo
    sta score_lo
    lda score_hi
    adc score_add_hi
    sta score_hi
    bcc @noCap
    lda #$FF
    sta score_lo
    sta score_hi
@noCap:
    ; HI比較 (score > hiscore なら更新)
    lda score_hi
    cmp hiscore_hi
    bcc @done
    bne @updateHi
    lda score_lo
    cmp hiscore_lo
    bcc @done
    beq @done
@updateHi:
    lda score_lo
    sta hiscore_lo
    lda score_hi
    sta hiscore_hi
@done:
    lda hud_dirty
    ora #$01
    sta hud_dirty
    rts
.endproc

; ------------------------------------------------------------
; add_score_combo - brick_row の基本点を combo 倍して加算
; 破壊: A, X
; ------------------------------------------------------------
.proc add_score_combo
    ldx brick_row
    lda brick_row_pts,x
    sta score_add_lo
    lda #0
    sta score_add_hi
    lda combo
    sta add_score_loop
@loop:
    jsr add_score
    dec add_score_loop
    bne @loop
    rts
.endproc

; ------------------------------------------------------------
; negate_ball_vx / negate_ball_vy - 16bit符号反転
; 破壊: A
; ------------------------------------------------------------
.proc negate_ball_vx
    sec
    lda #0
    sbc ball_vx_lo
    sta ball_vx_lo
    lda #0
    sbc ball_vx_hi
    sta ball_vx_hi
    rts
.endproc

.proc negate_ball_vy
    sec
    lda #0
    sbc ball_vy_lo
    sta ball_vy_lo
    lda #0
    sbc ball_vy_hi
    sta ball_vy_hi
    rts
.endproc

; ------------------------------------------------------------
; spawn_spark - スパーク演出を発生させる
;   in: A = x, Y = y
; 破壊: A
; ------------------------------------------------------------
.proc spawn_spark
    sta spark_x
    sty spark_y
    lda #SPARK_FRAMES
    sta spark_timer
    rts
.endproc

; ------------------------------------------------------------
; maybe_spawn_powerup - ブロック破壊時に確率でアイテム落下
; 破壊: A, Y
; ------------------------------------------------------------
.proc maybe_spawn_powerup
    lda pwr_active
    beq @roll
    rts
@roll:
    jsr rng_next
    cmp #PWR_DROP_RATE
    bcc @drop
    rts
@drop:
    jsr rng_next
    cmp #96
    bcc @wide
    cmp #166
    bcc @slow
    cmp #236
    bcc @bonus
    lda #PWR_LIFE
    jmp @spawn
@wide:
    lda #PWR_WIDE
    jmp @spawn
@slow:
    lda #PWR_SLOW
    jmp @spawn
@bonus:
    lda #PWR_BONUS
@spawn:
    sta pwr_active
    lda brick_col
    asl a
    asl a
    asl a
    asl a
    clc
    adc #(BRICK_MIN_X + 4)
    sta pwr_x
    lda brick_row
    asl a
    asl a
    asl a
    clc
    adc #BRICK_MIN_Y
    sta pwr_y
    rts
.endproc

; ------------------------------------------------------------
; check_brick_hit - (brick_px, brick_py) のブロック当たり判定・破壊
;   out: A = 1(ヒットした) / 0(なし)
; 破壊: A, X, Y
; ------------------------------------------------------------
.proc check_brick_hit
    lda brick_py
    cmp #BRICK_MIN_Y
    bcc @miss
    cmp #BRICK_MAX_Y
    bcs @miss
    lda brick_px
    cmp #BRICK_MIN_X
    bcc @miss
    cmp #BRICK_MAX_X
    bcs @miss

    ; row = (py - 32) >> 3
    lda brick_py
    sec
    sbc #BRICK_MIN_Y
    lsr a
    lsr a
    lsr a
    sta brick_row

    ; col = (px - 32) >> 4
    lda brick_px
    sec
    sbc #BRICK_MIN_X
    lsr a
    lsr a
    lsr a
    lsr a
    sta brick_col

    ; idx = brick_row_off[row] + col
    ldx brick_row
    lda brick_row_off,x
    clc
    adc brick_col
    sta brick_idx
    tax
    lda bricks,x
    bne @hit
@miss:
    lda #0
    rts

@hit:
    sec
    sbc #1
    sta brick_hp
    sta bricks,x

    ; タイル描画アドレス計算
    ldx brick_row
    lda brick_nt_row_hi,x
    sta brick_nt_hi
    lda brick_col
    asl a
    clc
    adc #BRICK_NT_COL
    clc
    adc brick_nt_row_lo,x
    sta brick_nt_lo

    ; 左右2タイルをキューへ積む
    lda brick_nt_hi
    sta vram_queue_put_hi
    lda brick_nt_lo
    sta vram_queue_put_lo
    ldx brick_hp
    lda brick_tile_left,x
    sta vram_queue_put_tile
    jsr vram_queue_put

    lda brick_nt_hi
    sta vram_queue_put_hi
    lda brick_nt_lo
    clc
    adc #1
    sta vram_queue_put_lo
    ldx brick_hp
    lda brick_tile_right,x
    sta vram_queue_put_tile
    jsr vram_queue_put

    ; スパーク発生
    lda brick_px
    ldy brick_py
    jsr spawn_spark

    lda brick_hp
    beq @destroyed

    ; 耐久ブロックにヒビ
    lda #10
    sta score_add_lo
    lda #0
    sta score_add_hi
    jsr add_score
    lda #<sfx_chip_desc
    ldy #>sfx_chip_desc
    jsr sound_play_sfx
    lda #1
    rts

@destroyed:
    dec bricks_left
    jsr add_score_combo
    lda combo
    cmp #MAX_COMBO
    bcs @comboMax
    inc combo
@comboMax:
    lda hud_dirty
    ora #$02
    sta hud_dirty

    lda #<sfx_brick_desc
    ldy #>sfx_brick_desc
    jsr sound_play_sfx
    lda #NOISE_HIT
    jsr noise_play
    jsr maybe_spawn_powerup

    lda #1
    rts
.endproc

; ------------------------------------------------------------
; launch_ball - パドルからボールを発射する
; 破壊: A, X
; ------------------------------------------------------------
.proc launch_ball
    lda #0
    sta ball_stuck

    ldx ball_speed_lvl
    sec
    lda #0
    sbc speed_vy_lo,x
    sta ball_vy_lo
    lda #0
    sbc speed_vy_hi,x
    sta ball_vy_hi

    ; 入力方向かパドル位置で発射角を決める
    lda pad1
    and #BTN_LEFT
    bne @goLeft
    lda pad1
    and #BTN_RIGHT
    bne @goRight
    lda paddle_x
    cmp #112
    bcs @goLeft
@goRight:
    lda #$C0
    sta ball_vx_lo
    lda #$00
    sta ball_vx_hi
    jmp @sfx
@goLeft:
    lda #$40
    sta ball_vx_lo
    lda #$FF
    sta ball_vx_hi
@sfx:
    lda #<sfx_paddle_desc
    ldy #>sfx_paddle_desc
    jsr sound_play_sfx
    rts
.endproc

; ------------------------------------------------------------
; check_paddle_bounce - パドルとボールの衝突・反射角計算
; 破壊: A, X, Y
; ------------------------------------------------------------
.proc check_paddle_bounce
    ; 下向き飛行中のみ
    lda ball_vy_hi
    bpl @down
    rts
@down:
    lda ball_y_hi
    cmp #(PADDLE_Y - 7)
    bcs @chkYMax
    rts
@chkYMax:
    cmp #(PADDLE_Y + 5)
    bcc @chkXMin
    rts
@chkXMin:
    ; 水平重なりチェック: ball_x+7 >= paddle_x && ball_x < paddle_x+paddle_w
    lda ball_x_hi
    clc
    adc #7
    cmp paddle_x
    bcs @chkXMax
    rts
@chkXMax:
    lda paddle_x
    clc
    adc paddle_w
    cmp ball_x_hi
    beq @noHit
    bcs @isHit
@noHit:
    rts
@isHit:

    ; ヒット！
    lda #(PADDLE_Y - 7)
    sta ball_y_hi
    lda #0
    sta ball_y_lo

    ; コンボリセット
    lda #1
    sta combo
    lda hud_dirty
    ora #$02
    sta hud_dirty

    ; 中心からのオフセット dx = (ball_x + 3) - (paddle_x + paddle_w/2)
    lda paddle_w
    lsr a
    clc
    adc paddle_x
    sta paddle_hit_dx
    lda ball_x_hi
    clc
    adc #3
    sec
    sbc paddle_hit_dx
    sta paddle_hit_dx

    ; 符号付き7ゾーン判定
    bpl @dxPos
    cmp #$F4                ; < -12
    bcc @zone0
    cmp #$F9                ; -12..-7
    bcc @zone1
    cmp #$FE                ; -6..-2
    bcc @zone2
    jmp @zone3
@dxPos:
    cmp #2                  ; 0..1
    bcc @zone3
    cmp #7                  ; 2..6
    bcc @zone4
    cmp #13                 ; 7..12
    bcc @zone5
    jmp @zone6

@zone0:
    ldx #0
    jmp @applyZone
@zone1:
    ldx #1
    jmp @applyZone
@zone2:
    ldx #2
    jmp @applyZone
@zone3:
    ; 中央: 現在の水平方向を維持して ±0.50
    lda ball_vx_hi
    bmi @z3Left
    lda #$80
    sta ball_vx_lo
    lda #$00
    sta ball_vx_hi
    jmp @setVy
@z3Left:
    lda #$80
    sta ball_vx_lo
    lda #$FF
    sta ball_vx_hi
    jmp @setVy
@zone4:
    ldx #4
    jmp @applyZone
@zone5:
    ldx #5
    jmp @applyZone
@zone6:
    ldx #6
@applyZone:
    lda bounce_vx_lo,x
    sta ball_vx_lo
    lda bounce_vx_hi,x
    sta ball_vx_hi

@setVy:
    ldx ball_speed_lvl
    sec
    lda #0
    sbc speed_vy_lo,x
    sta ball_vy_lo
    lda #0
    sbc speed_vy_hi,x
    sta ball_vy_hi

    lda ball_x_hi
    ldy #(PADDLE_Y - 4)
    jsr spawn_spark

    lda #<sfx_paddle_desc
    ldy #>sfx_paddle_desc
    jsr sound_play_sfx
@ret:
    rts
.endproc

; ------------------------------------------------------------
; update_powerup - パワーアップ落下と取得処理
; 破壊: A, X
; ------------------------------------------------------------
.proc update_powerup
    lda pwr_active
    bne @active
    rts
@active:
    lda pwr_y
    clc
    adc #PWR_SPEED
    sta pwr_y
    cmp #BALL_KILL_Y
    bcc @chkCatch
    lda #PWR_NONE
    sta pwr_active
    rts

@chkCatch:
    cmp #(PADDLE_Y - 7)
    bcs @pcYMax
    rts
@pcYMax:
    cmp #(PADDLE_Y + 7)
    bcc @pcXMin
    rts
@pcXMin:
    lda pwr_x
    clc
    adc #7
    cmp paddle_x
    bcs @pcXMax
    rts
@pcXMax:
    lda paddle_x
    clc
    adc paddle_w
    cmp pwr_x
    beq @pcMiss
    bcs @pcHit
@pcMiss:
    rts
@pcHit:

    ; 取得！
    lda pwr_active
    cmp #PWR_WIDE
    beq @doWide
    cmp #PWR_SLOW
    beq @doSlow
    cmp #PWR_BONUS
    beq @doBonus
    cmp #PWR_LIFE
    beq @doLife
    jmp @clearPwr

@doWide:
    jsr paddle_set_wide
    jmp @gotSfx

@doSlow:
    lda #0
    sta ball_speed_lvl
    lda ball_vy_hi
    bmi @slowUp
    lda speed_vy_lo
    sta ball_vy_lo
    lda speed_vy_hi
    sta ball_vy_hi
    jmp @gotSfx
@slowUp:
    sec
    lda #0
    sbc speed_vy_lo
    sta ball_vy_lo
    lda #0
    sbc speed_vy_hi
    sta ball_vy_hi
    jmp @gotSfx

@doBonus:
    lda #<500
    sta score_add_lo
    lda #>500
    sta score_add_hi
    jsr add_score
    jmp @gotSfx

@doLife:
    lda lives
    cmp #MAX_LIVES
    bcs @doBonus
    inc lives
    lda hud_dirty
    ora #$04
    sta hud_dirty

@gotSfx:
    lda #<sfx_power_desc
    ldy #>sfx_power_desc
    jsr sound_play_sfx
@clearPwr:
    lda #PWR_NONE
    sta pwr_active
@ret:
    rts
.endproc

; ------------------------------------------------------------
; hud_queue_flush - 変更のあるHUD項目をVRAMキューへ積む
; 破壊: A, X, Y
; ------------------------------------------------------------
.proc hud_queue_flush
    ; bit0: SCORE(5) + HI(5) = 10byte
    lda hud_dirty
    and #$01
    beq @chkBrk
    lda vram_queue_count
    cmp #(VRAM_QUEUE_MAX - 9)
    bcs @chkBrk

    lda score_lo
    ldy score_hi
    jsr num_dec5
    lda #0
    sta hud_copy_idx
@scrLoop:
    ldx hud_copy_idx
    lda num_buf,x
    sta vram_queue_put_tile
    lda #>(BG_NT_ADDR + 0*32 + 5)
    sta vram_queue_put_hi
    txa
    clc
    adc #<(BG_NT_ADDR + 0*32 + 5)
    sta vram_queue_put_lo
    jsr vram_queue_put
    inc hud_copy_idx
    lda hud_copy_idx
    cmp #5
    bne @scrLoop

    lda hiscore_lo
    ldy hiscore_hi
    jsr num_dec5
    lda #0
    sta hud_copy_idx
@hiLoop:
    ldx hud_copy_idx
    lda num_buf,x
    sta vram_queue_put_tile
    lda #>(BG_NT_ADDR + 0*32 + 14)
    sta vram_queue_put_hi
    txa
    clc
    adc #<(BG_NT_ADDR + 0*32 + 14)
    sta vram_queue_put_lo
    jsr vram_queue_put
    inc hud_copy_idx
    lda hud_copy_idx
    cmp #5
    bne @hiLoop

    lda hud_dirty
    and #$FE
    sta hud_dirty

@chkBrk:
    ; bit1: BRK(2) + COMBO(1) = 3byte
    lda hud_dirty
    and #$02
    beq @chkLife
    lda vram_queue_count
    cmp #(VRAM_QUEUE_MAX - 2)
    bcs @chkLife

    lda bricks_left
    jsr num_dec3
    lda num_buf+1
    sta vram_queue_put_tile
    lda #>(BG_NT_ADDR + 1*32 + 25)
    sta vram_queue_put_hi
    lda #<(BG_NT_ADDR + 1*32 + 25)
    sta vram_queue_put_lo
    jsr vram_queue_put

    lda num_buf+2
    sta vram_queue_put_tile
    lda #>(BG_NT_ADDR + 1*32 + 26)
    sta vram_queue_put_hi
    lda #<(BG_NT_ADDR + 1*32 + 26)
    sta vram_queue_put_lo
    jsr vram_queue_put

    lda combo
    clc
    adc #'0'
    sta vram_queue_put_tile
    lda #>(BG_NT_ADDR + 1*32 + 30)
    sta vram_queue_put_hi
    lda #<(BG_NT_ADDR + 1*32 + 30)
    sta vram_queue_put_lo
    jsr vram_queue_put

    lda hud_dirty
    and #$FD
    sta hud_dirty

@chkLife:
    ; bit2: LIVES(5) = 5byte
    lda hud_dirty
    and #$04
    beq @done
    lda vram_queue_count
    cmp #(VRAM_QUEUE_MAX - 4)
    bcs @done

    lda #0
    sta hud_copy_idx
@lifeQ:
    lda hud_copy_idx
    cmp lives
    bcc @lqOn
    lda #' '
    jmp @lqPut
@lqOn:
    lda #'o'
@lqPut:
    sta vram_queue_put_tile
    lda #>(BG_NT_ADDR + 1*32 + 14)
    sta vram_queue_put_hi
    lda hud_copy_idx
    clc
    adc #<(BG_NT_ADDR + 1*32 + 14)
    sta vram_queue_put_lo
    jsr vram_queue_put
    inc hud_copy_idx
    lda hud_copy_idx
    cmp #MAX_LIVES
    bne @lifeQ

    lda hud_dirty
    and #$FB
    sta hud_dirty
@done:
    rts
.endproc

; ------------------------------------------------------------
; state_game_loop - 毎フレーム更新ループ
; 破壊: A, X, Y (戻らない)
; ------------------------------------------------------------
.proc state_game_loop
@frame:
    jsr common_init

    ; START: ポーズ
    lda pad1_pressed
    and #BTN_START
    beq @chkSel
    jsr state_pause_enter
    jsr common_close
    jmp state_pause_loop

@chkSel:
    lda pad1_pressed
    and #BTN_SELECT
    beq @updateTimers
    jsr state_title_enter
    jsr common_close
    jmp state_title_loop

@updateTimers:
    lda spark_timer
    beq @chkWide
    dec spark_timer
@chkWide:
    lda wide_timer
    beq @movePaddle
    lda frame_counter
    and #$03
    bne @movePaddle
    dec wide_timer
    bne @movePaddle
    jsr paddle_set_normal

@movePaddle:
    lda pad1
    and #BTN_LEFT
    beq @chkRight
    lda paddle_x
    cmp #(PADDLE_MIN_X + PADDLE_SPEED)
    bcs @subLeft
    lda #PADDLE_MIN_X
    sta paddle_x
    jmp @chkRight
@subLeft:
    sec
    sbc #PADDLE_SPEED
    sta paddle_x

@chkRight:
    lda pad1
    and #BTN_RIGHT
    beq @afterPaddle
    lda paddle_x
    clc
    adc #PADDLE_SPEED
    cmp paddle_max_x
    bcc @setRight
    lda paddle_max_x
@setRight:
    sta paddle_x

@afterPaddle:
    lda ball_stuck
    beq @ballFly

    ; 発射待ち: パドルに追従
    jsr ball_reset_on_paddle
    lda pad1_pressed
    and #(BTN_A | BTN_B | BTN_UP)
    bne @doLaunch
    jmp @afterBall
@doLaunch:
    jsr launch_ball
    jmp @afterBall

@ballFly:
    ; ---- X軸移動・壁・ブロック ----
    lda ball_x_hi
    sta ball_old_x
    clc
    lda ball_x_lo
    adc ball_vx_lo
    sta ball_x_lo
    lda ball_x_hi
    adc ball_vx_hi
    sta ball_x_hi

    lda ball_x_hi
    cmp #BALL_MIN_X
    bcs @chkRightWall
    lda #BALL_MIN_X
    sta ball_x_hi
    jsr negate_ball_vx
    lda #<sfx_wall_desc
    ldy #>sfx_wall_desc
    jsr sound_play_sfx
    jmp @moveY

@chkRightWall:
    cmp #(BALL_MAX_X + 1)
    bcc @chkBrickX
    lda #BALL_MAX_X
    sta ball_x_hi
    jsr negate_ball_vx
    lda #<sfx_wall_desc
    ldy #>sfx_wall_desc
    jsr sound_play_sfx
    jmp @moveY

@chkBrickX:
    lda ball_vx_hi
    bmi @bxLeft
    lda ball_x_hi
    clc
    adc #7
    jmp @bxGo
@bxLeft:
    lda ball_x_hi
@bxGo:
    sta brick_px
    lda ball_y_hi
    clc
    adc #3
    sta brick_py
    jsr check_brick_hit
    beq @moveY
    lda ball_old_x
    sta ball_x_hi
    jsr negate_ball_vx

@moveY:
    ; ---- Y軸移動・上壁・ブロック ----
    lda ball_y_hi
    sta ball_old_y
    clc
    lda ball_y_lo
    adc ball_vy_lo
    sta ball_y_lo
    lda ball_y_hi
    adc ball_vy_hi
    sta ball_y_hi

    lda ball_y_hi
    cmp #BALL_MIN_Y
    bcs @chkKillY
    lda #BALL_MIN_Y
    sta ball_y_hi
    jsr negate_ball_vy
    lda #<sfx_wall_desc
    ldy #>sfx_wall_desc
    jsr sound_play_sfx
    jmp @chkClear

@chkKillY:
    cmp #BALL_KILL_Y
    bcc @chkBrickY
    jmp @ballMissed

@chkBrickY:
    lda ball_x_hi
    clc
    adc #3
    sta brick_px
    lda ball_vy_hi
    bmi @byUp
    lda ball_y_hi
    clc
    adc #7
    jmp @byGo
@byUp:
    lda ball_y_hi
@byGo:
    sta brick_py
    jsr check_brick_hit
    beq @chkPad
    lda ball_old_y
    sta ball_y_hi
    jsr negate_ball_vy
    jmp @chkClear

@chkPad:
    jsr check_paddle_bounce

@chkClear:
    lda bricks_left
    bne @afterBall
    ; ステージクリア！
    lda #<500
    sta score_add_lo
    lda #>500
    sta score_add_hi
    jsr add_score
    lda #<sfx_clear_desc
    ldy #>sfx_clear_desc
    jsr sound_play_sfx
    lda #NOISE_EXPLODE_LG
    jsr noise_play
    jsr state_clear_enter
    jsr common_close
    jmp state_clear_loop

@ballMissed:
    dec lives
    lda #PWR_NONE
    sta pwr_active
    jsr paddle_set_normal
    lda hud_dirty
    ora #$04
    sta hud_dirty
    lda #<sfx_miss_desc
    ldy #>sfx_miss_desc
    jsr sound_play_sfx
    lda #NOISE_EXPLODE_SM
    jsr noise_play

    lda lives
    bne @respawn
    jsr state_gameover_enter
    jsr common_close
    jmp state_gameover_loop

@respawn:
    lda #1
    sta combo
    lda hud_dirty
    ora #$02
    sta hud_dirty
    jsr ball_reset_on_paddle

@afterBall:
    jsr update_powerup
    jsr hud_queue_flush
    jsr build_oam
    jsr common_close
    jmp @frame
.endproc
