; ============================================================
; boss.s - 3ステージ固有ボス (5x2 ASCII大型艦)
;   Stage 0: IRON CORE    (HP 35) - 2連弾 + 狙い撃ち
;   Stage 1: VORTEX RING  (HP 50) - 5方向ファン + 高速レーザー
;   Stage 2: NOVA CITADEL (HP 68) - ファン + 2連狙い撃ち + 前進圧力
; ============================================================

.include "constants.inc"
.include "ram.inc"

.import eb_spawn, eb_spawn_aimed, ex_spawn, it_spawn
.import score_add_pts
.import sound_play_sfx
.import noise_play
.import sfx_hit_desc
.import sfx_clear_desc
.import rng_next

.export boss_spawn
.export boss_update
.export boss_damage

.segment "RODATA"
boss_hp_tbl:
    .byte 35, 50, 68

.segment "CODE"

; ------------------------------------------------------------
; boss_spawn - 現在 stage_num のボスを出現させる
; ------------------------------------------------------------
; 破壊: A, X, Y
.proc boss_spawn
    lda #1
    sta boss_active
    lda stage_num
    sta boss_type
    lda #108                ; 中央 (256-40)/2
    sta boss_x
    lda #16                 ; 上端から進入
    sta boss_y
    lda #40
    sta boss_target_y
    lda #1
    sta boss_vx
    lda #0
    sta boss_timer
    sta boss_flash
    sta boss_phase
    lda #45
    sta boss_fire_cd

    ; HP = base + loop_count * 12 (上限250)
    ldy stage_num
    lda boss_hp_tbl,y
    ldx loop_count
    beq @setHp
@addLoop:
    clc
    adc #12
    bcc @nextL
    lda #250
@nextL:
    dex
    bne @addLoop
@setHp:
    sta boss_hp
    sta boss_max_hp

    lda #1
    sta boss_hud_dirty
    rts
.endproc

; ------------------------------------------------------------
; boss_damage - ボスへダメージ (in: A = ダメージ量)
; ------------------------------------------------------------
; 破壊: A, X, Y
.proc boss_damage
    sta boss_damage_amount
    lda boss_active
    bne @active
    rts
@active:

    lda boss_hp
    sec
    sbc boss_damage_amount
    beq @defeat
    bcc @defeat
    sta boss_hp
    lda #3
    sta boss_flash
    lda #1
    sta boss_hud_dirty
    lda #NOISE_HIT
    jsr noise_play
    lda #<sfx_hit_desc
    ldy #>sfx_hit_desc
    jsr sound_play_sfx
    rts

@defeat:
    lda #0
    sta boss_hp
    sta boss_active
    lda #1
    sta boss_hud_dirty
    lda #16
    sta flash_timer
    lda #NOISE_EXPLODE_LG
    jsr noise_play
    lda #<sfx_clear_desc
    ldy #>sfx_clear_desc
    jsr sound_play_sfx

    ; ボス撃破ボーナス +2500点
    lda #250
    jsr score_add_pts

    ; 敵弾全消去 + 連鎖爆発
    ldx #0
@ebClr:
    lda eb_active,x
    beq @ebN
    stx boss_loop_index
    lda #0
    sta eb_active,x
    lda eb_x,x
    ldy eb_y,x
    jsr ex_spawn
    ldx boss_loop_index
@ebN:
    inx
    cpx #MAX_EBULLETS
    bne @ebClr

    ; ボス艦体周囲に複数爆発
    lda boss_x
    ldy boss_y
    jsr ex_spawn
    lda boss_x
    clc
    adc #16
    ldy boss_y
    jsr ex_spawn
    lda boss_x
    clc
    adc #32
    ldy boss_y
    jsr ex_spawn
    lda boss_x
    clc
    adc #16
    sta boss_spawn_x
    lda boss_y
    clc
    adc #8
    tay
    lda boss_spawn_x
    jsr ex_spawn

    ; ボス撃破ボーナス: 1UP確定ドロップ (全スロット使用中ならスロット0を上書き)
    ldx #0
@chkIt:
    lda it_active,x
    beq @itSlotOk
    inx
    cpx #MAX_ITEMS
    bne @chkIt
    lda #0
    sta it_active
@itSlotOk:
    lda #IT_LIFE
    sta spawn_type
    lda boss_x
    clc
    adc #16
    sta boss_spawn_x
    lda boss_y
    clc
    adc #8
    tay
    lda boss_spawn_x
    jsr it_spawn

    ; ステージクリアフェーズへ移行
    lda #PHASE_CLEAR
    sta game_phase
    lda #150
    sta phase_timer
@done:
    rts
.endproc

; ------------------------------------------------------------
; boss_update - ボスの移動・攻撃AI
; ------------------------------------------------------------
; 破壊: A, X
.proc boss_update
    lda boss_active
    bne @alive
    rts
@alive:
    inc boss_timer
    lda boss_flash
    beq @noFlash
    dec boss_flash
@noFlash:

    ; 進入中は boss_target_y まで降りる
    lda boss_y
    cmp boss_target_y
    bcs @moveH
    inc boss_y
    rts

@moveH:
    ; Stage 2 (NOVA) は周期的に少し前進する
    lda boss_type
    cmp #2
    bne @sweep
    lda boss_timer
    and #$7F
    cmp #$40
    bcc @dipUp
    lda boss_y
    cmp #56
    bcs @sweep
    inc boss_y
    jmp @sweep
@dipUp:
    lda boss_y
    cmp #36
    bcc @sweep
    dec boss_y

@sweep:
    lda boss_vx
    bmi @goLeft
    lda boss_x
    clc
    adc boss_vx
    cmp #210
    bcc @setX
    ; 右端反転
    lda #210
    sta boss_x
    lda boss_type
    beq @rev0
    lda #(256-2)
    jmp @setVx
@rev0:
    lda #(256-1)
@setVx:
    sta boss_vx
    jmp @attack
@setX:
    sta boss_x
    jmp @attack

@goLeft:
    lda boss_x
    clc
    adc boss_vx
    cmp #8
    bcs @setX
    lda #8
    sta boss_x
    lda boss_type
    beq @fwd0
    lda #2
    jmp @setVx
@fwd0:
    lda #1
    jmp @setVx

@attack:
    dec boss_fire_cd
    beq @doFire
    rts

@doFire:
    lda boss_type
    beq @atk0
    cmp #1
    beq @atk1
    jmp @atk2

; ---- Boss 0: IRON CORE ----
@atk0:
    lda #34
    sta boss_fire_cd
    inc boss_phase
    lda boss_phase
    and #1
    bne @a0Aim
    ; 左右ツイン直進弾
    lda boss_x
    clc
    adc #8
    sta spawn_x
    lda boss_y
    clc
    adc #14
    sta spawn_y
    lda #0
    sta spawn_vx
    lda #32
    sta spawn_vy
    lda #'|'
    sta spawn_tile
    jsr eb_spawn
    lda boss_x
    clc
    adc #24
    sta spawn_x
    jsr eb_spawn
    rts
@a0Aim:
    lda boss_x
    clc
    adc #16
    sta spawn_x
    lda boss_y
    clc
    adc #14
    sta spawn_y
    jsr eb_spawn_aimed
    rts

; ---- Boss 1: VORTEX RING ----
@atk1:
    lda #28
    sta boss_fire_cd
    inc boss_phase
    lda boss_phase
    and #1
    bne @a1Fan
    ; 2連高速レーザー
    lda boss_x
    clc
    adc #4
    sta spawn_x
    lda boss_y
    clc
    adc #14
    sta spawn_y
    lda #0
    sta spawn_vx
    lda #48
    sta spawn_vy
    lda #'!'
    sta spawn_tile
    jsr eb_spawn
    lda boss_x
    clc
    adc #28
    sta spawn_x
    jsr eb_spawn
    rts
@a1Fan:
    jsr fire_5way
    rts

; ---- Boss 2: NOVA CITADEL ----
@atk2:
    lda #22
    sta boss_fire_cd
    inc boss_phase
    lda boss_phase
    and #1
    bne @a2Fan
    ; 狙い撃ち2連
    lda boss_x
    clc
    adc #8
    sta spawn_x
    lda boss_y
    clc
    adc #14
    sta spawn_y
    jsr eb_spawn_aimed
    lda boss_x
    clc
    adc #24
    sta spawn_x
    jsr eb_spawn_aimed
    rts
@a2Fan:
    jsr fire_5way
    rts
.endproc

; 5方向ファン弾発射 (ボス中央から)
; 破壊: A, X
.proc fire_5way
    lda boss_x
    clc
    adc #16
    sta spawn_x
    lda boss_y
    clc
    adc #14
    sta spawn_y
    lda #'*'
    sta spawn_tile

    ; 中央
    lda #0
    sta spawn_vx
    lda #34
    sta spawn_vy
    jsr eb_spawn
    ; 内側左右
    lda #(256-12)
    sta spawn_vx
    lda #30
    sta spawn_vy
    jsr eb_spawn
    lda #12
    sta spawn_vx
    lda #30
    sta spawn_vy
    jsr eb_spawn
    ; 外側左右
    lda #(256-24)
    sta spawn_vx
    lda #24
    sta spawn_vy
    jsr eb_spawn
    lda #24
    sta spawn_vx
    lda #24
    sta spawn_vy
    jsr eb_spawn
    rts
.endproc
