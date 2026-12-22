; ============================================================
; state_game.s - メインゲーム状態 (縦スクロールSTG)
; ============================================================

.include "constants.inc"
.include "ram.inc"

.import ppu_rendering_off, ppu_rendering_on, clear_nametable
.import ppu_wait_vblank_start, ppu_oam_dma, ppu_set_bg_color
.import hud_init_nt, hud_restore_row0
.import scroll_init_playfield, scroll_update_cpu, scroll_split_wait
.import score_reset, score_add_pts
.import entities_clear_all, player_fire_weapon, player_trigger_bomb
.import pb_update, en_update, eb_update, ex_update, it_update, collisions_update
.import waves_reset, waves_update
.import boss_spawn, boss_update
.import build_oam
.import sound_play_bgm
.import bgm_stage_desc
.import bgm_boss_desc
.import common_init, common_close
.import state_pause_enter, state_pause_loop
.import state_gameover_enter, state_gameover_loop

.export state_game_enter
.export state_game_loop
.export state_game_redraw

.segment "CODE"

; 破壊: A, Y
.proc play_stage_bgm
    lda #<bgm_stage_desc
    ldy #>bgm_stage_desc
    jsr sound_play_bgm
    rts
.endproc

; 破壊: A, Y
.proc play_boss_bgm
    lda #<bgm_boss_desc
    ldy #>bgm_boss_desc
    jsr sound_play_bgm
    rts
.endproc

; ポーズ復帰時: HUD行0だけを描き直す($2400プレイフィールドと座標は完全保持)
; 破壊: A, X
.proc state_game_redraw
    jsr hud_restore_row0
    rts
.endproc

; 破壊: A, X, Y
.proc state_game_enter
    lda #STATE_GAME
    sta game_state

    ; ゲーム状態初期化
    jsr score_reset
    jsr entities_clear_all
    jsr waves_reset

    lda #0
    sta stage_num
    sta loop_count
    sta game_phase
    sta boss_active
    sta boss_hud_dirty
    sta flash_timer
    sta player_fire_cd
    sta player_invuln
    sta stage_timer_lo
    sta stage_timer_hi
    sta phase_timer

    lda #1
    sta stage_disp
    sta player_alive
    lda config_lives
    sta player_lives
    lda config_bombs
    sta player_bombs
    lda #START_POWER
    sta player_power
    lda #PLAYER_START_X
    sta player_x
    lda #PLAYER_START_Y
    sta player_y

    jsr ppu_rendering_off
    lda #$0F
    jsr ppu_set_bg_color
    lda #>BG_NT_ADDR
    jsr clear_nametable
    jsr hud_init_nt
    jsr scroll_init_playfield
    jsr play_stage_bgm

    jsr build_oam
    jsr ppu_wait_vblank_start
    jsr ppu_oam_dma
    jsr ppu_rendering_on
    rts
.endproc

; プレイヤー移動・射撃・ボム
; 破壊: A, X, Y
.proc update_player_input
    lda player_alive
    bne @alive
    rts
@alive:
    lda player_invuln
    beq @cd
    dec player_invuln
@cd:
    lda player_fire_cd
    beq @move
    dec player_fire_cd

@move:
    ; 上
    lda pad1
    and #BTN_UP
    beq @chkDown
    lda player_y
    sec
    sbc #PLAYER_SPEED
    bcc @clampUp
    cmp #PLAYER_MIN_Y
    bcs @setUp
@clampUp:
    lda #PLAYER_MIN_Y
@setUp:
    sta player_y

@chkDown:
    lda pad1
    and #BTN_DOWN
    beq @chkLeft
    lda player_y
    clc
    adc #PLAYER_SPEED
    cmp #PLAYER_MAX_Y
    bcc @setDown
    lda #PLAYER_MAX_Y
@setDown:
    sta player_y

@chkLeft:
    lda pad1
    and #BTN_LEFT
    beq @chkRight
    lda player_x
    sec
    sbc #PLAYER_SPEED
    bcs @setLeft
    lda #PLAYER_MIN_X
@setLeft:
    sta player_x

@chkRight:
    lda pad1
    and #BTN_RIGHT
    beq @chkFire
    lda player_x
    clc
    adc #PLAYER_SPEED
    bcs @clampRight
    cmp #PLAYER_MAX_X
    bcc @setRight
@clampRight:
    lda #PLAYER_MAX_X
@setRight:
    sta player_x

@chkFire:
    lda pad1
    and #BTN_A
    beq @chkBomb
    lda player_fire_cd
    bne @chkBomb
    jsr player_fire_weapon

@chkBomb:
    lda pad1_pressed
    and #BTN_B
    beq @done
    jsr player_trigger_bomb
@done:
    rts
.endproc

; フェーズ進行管理 (通常ウェーブ / 警告 / ボス / ステージクリア)
; 破壊: A, X, Y
.proc update_phase
    lda game_phase
    beq @play
    cmp #PHASE_WARNING
    beq @warn
    cmp #PHASE_BOSS
    beq @boss
    jmp @clear

@play:
    jsr waves_update
    rts

@warn:
    dec phase_timer
    beq @spawnBoss
    ; 点滅警告フラッシュ
    lda phase_timer
    and #$0F
    cmp #8
    bne @wDone
    lda #2
    sta flash_timer
@wDone:
    rts
@spawnBoss:
    lda #PHASE_BOSS
    sta game_phase
    jsr boss_spawn
    jsr play_boss_bgm
    rts

@boss:
    jsr boss_update
    rts

@clear:
    dec phase_timer
    beq @nextStage
    rts
@nextStage:
    ; ステージクリアボーナス +1000点
    lda #100
    jsr score_add_pts
    inc stage_disp
    inc stage_num
    lda stage_num
    cmp #3
    bcc @stOk
    lda #0
    sta stage_num
    inc loop_count
    ; 周回ごとにボム+1
    lda player_bombs
    cmp #MAX_BOMBS
    bcs @stOk
    inc player_bombs
@stOk:
    ; ステージ2/3は少しスクロール加速
    lda stage_num
    beq @spd1
    cmp #2
    beq @spd2
    lda #1
    jmp @setSpd
@spd2:
    lda #2
    jmp @setSpd
@spd1:
    lda #1
@setSpd:
    sta scroll_speed

    lda #PHASE_PLAY
    sta game_phase
    lda #1
    sta hud_dirty
    jsr waves_reset
    jsr play_stage_bgm
    rts
.endproc

; 破壊: A, X, Y (遷移先へ jmp し戻らない)
.proc state_game_loop
@frame:
    jsr common_init

    ; Sprite 0 Hit を待って $2400 スクロールへ切替
    jsr scroll_split_wait

    ; START でポーズ
    lda pad1_pressed
    and #BTN_START
    beq @run
    jsr state_pause_enter
    jsr common_close
    jmp state_pause_loop

@run:
    jsr scroll_update_cpu
    jsr update_player_input
    jsr update_phase
    jsr pb_update
    jsr en_update
    jsr eb_update
    jsr ex_update
    jsr it_update
    jsr collisions_update

    ; ゲームオーバー判定
    lda player_alive
    bne @draw
    jsr state_gameover_enter
    jsr common_close
    jmp state_gameover_loop

@draw:
    jsr build_oam
    jsr common_close
    jmp @frame
.endproc
