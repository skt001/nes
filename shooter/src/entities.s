; ============================================================
; entities.s - 自機弾・敵・敵弾(4.4固定小数点狙い撃ち)・爆発・アイテム・当たり判定
; ============================================================

.include "constants.inc"
.include "ram.inc"

.import rng_next
.import score_add_pts
.import sound_play_sfx
.import abs_diff
.import noise_play
.import sfx_shot_desc
.import sfx_hit_desc
.import sfx_power_desc
.import sfx_bomb_desc
.import sfx_hurt_desc
.import boss_damage

.export entities_clear_all
.export player_fire_weapon
.export player_trigger_bomb
.export player_damage
.export pb_update
.export en_spawn
.export en_update
.export eb_spawn
.export eb_spawn_aimed
.export eb_update
.export ex_spawn
.export ex_update
.export it_spawn
.export it_update
.export collisions_update

.segment "RODATA"
; 敵種別ごとの初期HP
en_init_hp:
    .byte 1, 1, 3, 6, 5
; 敵種別ごとのスコア(10点単位)
en_score_tbl:
    .byte 10, 15, 30, 50, 25

.segment "CODE"

; ------------------------------------------------------------
; entities_clear_all - 全エンティティプールを消去
; ------------------------------------------------------------
; 破壊: A, X
.proc entities_clear_all
    lda #0
    ldx #(MAX_PBULLETS-1)
@pb: sta pb_active,x
    dex
    bpl @pb

    ldx #(MAX_ENEMIES-1)
@en: sta en_active,x
    dex
    bpl @en

    ldx #(MAX_EBULLETS-1)
@eb: sta eb_active,x
    dex
    bpl @eb

    ldx #(MAX_EXPLOSIONS-1)
@ex: sta ex_active,x
    dex
    bpl @ex

    ldx #(MAX_ITEMS-1)
@it: sta it_active,x
    dex
    bpl @it
    rts
.endproc

; ------------------------------------------------------------
; pb_spawn - 自機弾1発生成
;   in: A=x, Y=y, spawn_vx, spawn_vy, spawn_tile
; ------------------------------------------------------------
; 破壊: A, X
.proc pb_spawn
    sta spawn_x
    tya
    sta spawn_y
    ldx #0
@find:
    lda pb_active,x
    beq @found
    inx
    cpx #MAX_PBULLETS
    bne @find
    rts
@found:
    lda #1
    sta pb_active,x
    lda spawn_x
    sta pb_x,x
    lda spawn_y
    sta pb_y,x
    lda spawn_vx
    sta pb_vx,x
    lda spawn_vy
    sta pb_vy,x
    lda spawn_tile
    sta pb_tile,x
    rts
.endproc

; ------------------------------------------------------------
; player_fire_weapon - パワーレベルに応じたショット発射
; ------------------------------------------------------------
; 破壊: A, X, Y
.proc player_fire_weapon
    lda #PLAYER_FIRE_CD
    sta player_fire_cd

    ; 効果音 (優先度1: 他の重要なSFXを潰さない)
    lda #<sfx_shot_desc
    ldy #>sfx_shot_desc
    jsr sound_play_sfx

    lda player_power
    cmp #1
    beq @lv1
    cmp #2
    beq @lv2

@lv3:
    ; 中央
    lda #0
    sta spawn_vx
    lda #(256-6)            ; vy = -6
    sta spawn_vy
    lda #'^'
    sta spawn_tile
    lda player_x
    ldy player_y
    jsr pb_spawn
    ; 左斜め
    lda #(256-2)            ; vx = -2
    sta spawn_vx
    lda #(256-5)            ; vy = -5
    sta spawn_vy
    lda #'/'
    sta spawn_tile
    lda player_x
    ldy player_y
    jsr pb_spawn
    ; 右斜め
    lda #2
    sta spawn_vx
    lda #(256-5)
    sta spawn_vy
    lda #$5C                ; '\'
    sta spawn_tile
    lda player_x
    ldy player_y
    jsr pb_spawn
    rts

@lv2:
    lda #0
    sta spawn_vx
    lda #(256-5)
    sta spawn_vy
    lda #'|'
    sta spawn_tile
    lda player_x
    sec
    sbc #4
    bcs @l2a
    lda #0
@l2a:
    ldy player_y
    jsr pb_spawn
    lda player_x
    clc
    adc #4
    bcc @l2b
    lda #248
@l2b:
    ldy player_y
    jsr pb_spawn
    rts

@lv1:
    lda #0
    sta spawn_vx
    lda #(256-5)
    sta spawn_vy
    lda #'|'
    sta spawn_tile
    lda player_x
    ldy player_y
    jsr pb_spawn
    rts
.endproc

; ------------------------------------------------------------
; pb_update - 自機弾移動
; ------------------------------------------------------------
; 破壊: A, X
.proc pb_update
    ldx #0
@loop:
    lda pb_active,x
    beq @next

    ; X += vx (signed)
    lda pb_vx,x
    beq @mvY
    bmi @subX
    clc
    adc pb_x,x
    bcs @kill
    cmp #249
    bcs @kill
    sta pb_x,x
    jmp @mvY
@subX:
    clc
    adc pb_x,x
    bcc @kill
    sta pb_x,x

@mvY:
    ; Y += vy (常に上方向・負)
    lda pb_y,x
    clc
    adc pb_vy,x
    bcc @kill
    cmp #16
    bcc @kill
    sta pb_y,x
    jmp @next

@kill:
    lda #0
    sta pb_active,x
@next:
    inx
    cpx #MAX_PBULLETS
    bne @loop
    rts
.endproc

; ------------------------------------------------------------
; ex_spawn - 爆発エフェクト生成 (in: A=x, Y=y)
; ------------------------------------------------------------
; 破壊: A, X
.proc ex_spawn
    sta spawn_x
    tya
    sta spawn_y
    ldx #0
@find:
    lda ex_active,x
    beq @found
    inx
    cpx #MAX_EXPLOSIONS
    bne @find
    rts
@found:
    lda #1
    sta ex_active,x
    lda spawn_x
    sta ex_x,x
    lda spawn_y
    sta ex_y,x
    lda #0
    sta ex_timer,x
    rts
.endproc

; 破壊: A, X
.proc ex_update
    ldx #0
@loop:
    lda ex_active,x
    beq @next
    inc ex_timer,x
    lda ex_timer,x
    cmp #12
    bcc @next
    lda #0
    sta ex_active,x
@next:
    inx
    cpx #MAX_EXPLOSIONS
    bne @loop
    rts
.endproc

; ------------------------------------------------------------
; it_spawn - アイテム生成 (in: A=x, Y=y, spawn_type)
; ------------------------------------------------------------
; 破壊: A, X
.proc it_spawn
    sta spawn_x
    tya
    sta spawn_y
    ldx #0
@find:
    lda it_active,x
    beq @found
    inx
    cpx #MAX_ITEMS
    bne @find
    rts
@found:
    lda #1
    sta it_active,x
    lda spawn_type
    sta it_type,x
    lda spawn_x
    sta it_x,x
    lda spawn_y
    sta it_y,x
    lda #0
    sta it_timer,x
    rts
.endproc

; 破壊: A, X
.proc it_update
    ldx #0
@loop:
    lda it_active,x
    beq @next
    inc it_timer,x
    ; 2フレームに1pxゆっくり落下
    lda it_timer,x
    and #1
    beq @next
    lda it_y,x
    clc
    adc #1
    cmp #236
    bcs @kill
    sta it_y,x
    jmp @next
@kill:
    lda #0
    sta it_active,x
@next:
    inx
    cpx #MAX_ITEMS
    bne @loop
    rts
.endproc

; ------------------------------------------------------------
; eb_spawn - 敵弾1発生成 (4.4固定小数点)
;   in: spawn_x, spawn_y, spawn_vx, spawn_vy, spawn_tile
; ------------------------------------------------------------
; 破壊: A, X
.proc eb_spawn
    ldx #0
@find:
    lda eb_active,x
    beq @found
    inx
    cpx #MAX_EBULLETS
    bne @find
    rts
@found:
    lda #1
    sta eb_active,x
    lda spawn_x
    sta eb_x,x
    lda spawn_y
    sta eb_y,x
    lda #0
    sta eb_x_frac,x
    sta eb_y_frac,x
    lda spawn_vx
    sta eb_vx,x
    lda spawn_vy
    sta eb_vy,x
    lda spawn_tile
    sta eb_tile,x
    rts
.endproc

; ------------------------------------------------------------
; eb_spawn_aimed - (spawn_x, spawn_y) から自機方向への狙い撃ち弾
;   速度はおよそ 1.75 px/frame (4.4固定小数点: 28 = $1C)
; ------------------------------------------------------------
; ------------------------------------------------------------
; eb_spawn_aimed - (spawn_x, spawn_y) から自機方向への狙い撃ち弾
;   速度はおよそ 1.75 px/frame (4.4固定小数点: 28 = $1C)
; 破壊: A, X, Y
; ------------------------------------------------------------
.proc eb_spawn_aimed
    ; |dx| と符号を求める
    lda spawn_x
    sta abs_diff_b
    lda player_x
    cmp spawn_x
    bcs @dxPos
    lda #1                  ; signX = neg
    sta aimed_sign_x
    jmp @dxAbs
@dxPos:
    lda #0
    sta aimed_sign_x        ; signX = pos
@dxAbs:
    lda player_x
    jsr abs_diff
    sta aimed_abs_dx
    ; |dy| と符号を求める
    lda spawn_y
    sta abs_diff_b
    lda player_y
    cmp spawn_y
    bcs @dyPos
    lda #1
    sta aimed_sign_y
    jmp @dyAbs
@dyPos:
    lda #0
    sta aimed_sign_y
@dyAbs:
    lda player_y
    jsr abs_diff
    tax                     ; X = |dy|

@classify:
    ; aimed_abs_dx = |dx|, X = |dy|
    ; 簡易3比率分類: |dx| >= 2*|dy| → 横、|dy| >= 2*|dx| → 縦、それ以外 → 斜め
    txa                     ; A = |dy|
    asl a
    bcs @notHoriz
    cmp aimed_abs_dx
    bcs @notHoriz
    ; ほぼ水平
    lda #28
    sta spawn_vx
    lda #0
    sta spawn_vy
    jmp @applySigns

@notHoriz:
    lda aimed_abs_dx                ; |dx|
    asl a
    bcs @diag
    stx spawn_vy
    cmp spawn_vy
    bcs @diag
    ; ほぼ垂直
    lda #0
    sta spawn_vx
    lda #28
    sta spawn_vy
    jmp @applySigns

@diag:
    ; 45度斜め (20, 20)
    lda #20
    sta spawn_vx
    lda #20
    sta spawn_vy

@applySigns:
    ; Loop 2+ では速度アップ (+8)
    lda loop_count
    beq @signX
    lda spawn_vx
    beq @spdY
    clc
    adc #8
    sta spawn_vx
@spdY:
    lda spawn_vy
    beq @signX
    clc
    adc #8
    sta spawn_vy

@signX:
    lda aimed_sign_x
    beq @signY
    lda spawn_vx
    eor #$FF
    clc
    adc #1
    sta spawn_vx
@signY:
    lda aimed_sign_y
    beq @fire
    lda spawn_vy
    eor #$FF
    clc
    adc #1
    sta spawn_vy
@fire:
    lda #'o'
    sta spawn_tile
    jsr eb_spawn
    rts
.endproc

; ------------------------------------------------------------
; eb_update - 4.4固定小数点移動
; ------------------------------------------------------------
; 破壊: A, X
.proc eb_update
    ldx #0
@loop:
    lda eb_active,x
    beq @nextJmp

    ; ---- X方向 (4.4固定小数点: fracと整数部を正しくキャリー/ボロー連携) ----
    lda eb_vx,x
    beq @doY
    bmi @xNeg
    ; 正: dx_frac = (vx << 4), dx_int = (vx >> 4)
    sta eb_calc_v
    lsr a
    lsr a
    lsr a
    lsr a
    sta eb_calc_int                ; dx_int
    lda eb_calc_v
    asl a
    asl a
    asl a
    asl a                   ; dx_frac
    clc
    adc eb_x_frac,x
    sta eb_x_frac,x
    lda eb_x,x
    adc eb_calc_int                ; fracからのcarryを加算!
    bcs @killJmp
    cmp #250
    bcs @killJmp
    sta eb_x,x
    jmp @doY
@killJmp:
    jmp @kill
@nextJmp:
    jmp @next
@xNeg:
    eor #$FF
    clc
    adc #1                  ; abs(vx)
    sta eb_calc_v
    lsr a
    lsr a
    lsr a
    lsr a
    sta eb_calc_int                ; |dx_int|
    lda eb_calc_v
    asl a
    asl a
    asl a
    asl a
    sta eb_calc_frac                ; |dx_frac|
    lda eb_x_frac,x
    sec
    sbc eb_calc_frac
    sta eb_x_frac,x
    lda eb_x,x
    sbc eb_calc_int                ; fracからのborrowを減算!
    bcc @kill
    sta eb_x,x

    ; ---- Y方向 ----
@doY:
    lda eb_vy,x
    beq @next
    bmi @yNeg
    sta eb_calc_v
    lsr a
    lsr a
    lsr a
    lsr a
    sta eb_calc_int
    lda eb_calc_v
    asl a
    asl a
    asl a
    asl a
    clc
    adc eb_y_frac,x
    sta eb_y_frac,x
    lda eb_y,x
    adc eb_calc_int
    bcs @kill
    cmp #236
    bcs @kill
    sta eb_y,x
    jmp @next
@yNeg:
    eor #$FF
    clc
    adc #1
    sta eb_calc_v
    lsr a
    lsr a
    lsr a
    lsr a
    sta eb_calc_int
    lda eb_calc_v
    asl a
    asl a
    asl a
    asl a
    sta eb_calc_frac
    lda eb_y_frac,x
    sec
    sbc eb_calc_frac
    sta eb_y_frac,x
    lda eb_y,x
    sbc eb_calc_int
    bcc @kill
    cmp #16
    bcc @kill
    sta eb_y,x
    jmp @next

@kill:
    lda #0
    sta eb_active,x
@next:
    inx
    cpx #MAX_EBULLETS
    bne @loopJmp
    rts
@loopJmp:
    jmp @loop
.endproc

; ------------------------------------------------------------
; en_spawn - 敵1体生成
;   in: A=type(EN_*), X=spawn_x, Y=spawn_y
;   破壊: A, X, Y, eb_calc_v..eb_calc_frac
; ------------------------------------------------------------
.proc en_spawn
    sta spawn_type                ; type
    stx spawn_x                ; x
    sty spawn_y                ; y
    ldx #0
@find:
    lda en_active,x
    beq @found
    inx
    cpx #MAX_ENEMIES
    bne @find
    rts
@found:
    lda #1
    sta en_active,x
    lda spawn_type
    sta en_type,x
    lda spawn_x
    sta en_x,x
    lda spawn_y
    sta en_y,x
    lda #0
    sta en_timer,x
    sta en_flash,x
    sta en_phase,x
    ; 初期HP (+周回ボーナス)
    ldy spawn_type
    lda en_init_hp,y
    clc
    adc loop_count
    sta en_hp,x

    ; 初期速度設定
    lda spawn_type
    beq @sScout
    cmp #EN_DART
    beq @sDart
    cmp #EN_SPINNER
    beq @sSpin
    cmp #EN_CRUISER
    beq @sCruiser
@sAst:
    lda #0
    sta en_vx,x
    lda #1
    sta en_vy,x
    rts
@sScout:
    lda #0
    sta en_vx,x
    lda #1
    sta en_vy,x
    rts
@sDart:
    lda en_x,x
    cmp #124
    bcc @dRight
    lda #(256-1)
    sta en_vx,x
    jmp @dVy
@dRight:
    lda #1
    sta en_vx,x
@dVy:
    lda #2
    sta en_vy,x
    rts
@sSpin:
    lda #0
    sta en_vx,x
    lda #1
    sta en_vy,x
    rts
@sCruiser:
    lda #1
    sta en_vx,x
    lda #1
    sta en_vy,x
    rts
.endproc

; ------------------------------------------------------------
; en_update - 敵AI・移動・発射
; ------------------------------------------------------------
; 破壊: A, X
.proc en_update
    ldx #0
@loop:
    lda en_active,x
    beq @nextJmp
    stx en_loop_index                ; slot退避

    inc en_timer,x
    lda en_flash,x
    beq @noFlash
    dec en_flash,x
@noFlash:

    lda en_type,x
    beq @aiScout
    cmp #EN_DART
    beq @aiDartJ
    cmp #EN_SPINNER
    beq @aiSpinnerJ
    cmp #EN_CRUISER
    beq @aiCruiserJ
    jmp @aiAsteroid
@aiDartJ:
    jmp @aiDart
@aiSpinnerJ:
    jmp @aiSpinner
@aiCruiserJ:
    jmp @aiCruiser

@nextJmp:
    jmp @next

; ---- Scout ('v') ----
@aiScout:
    ; 横サイン風揺らぎ
    lda en_timer,x
    and #$20
    beq @scL
    lda en_x,x
    cmp #246
    bcs @scY
    inc en_x,x
    jmp @scY
@scL:
    lda en_x,x
    cmp #2
    bcc @scY
    dec en_x,x
@scY:
    lda en_y,x
    clc
    adc #1
    cmp #236
    bcs @killJ
    sta en_y,x
    ; たまに狙い撃ち
    lda en_timer,x
    cmp #50
    beq @scFire
    cmp #110
    beq @scFire
    jmp @next
@killJ:
    jmp @kill
@scFire:
    lda en_x,x
    sta spawn_x
    lda en_y,x
    sta spawn_y
    jsr eb_spawn_aimed
    ldx en_loop_index
    jmp @next

; ---- Dart ('Y') ----
@aiDart:
    lda en_x,x
    clc
    adc en_vx,x
    cmp #248
    bcs @kill
    sta en_x,x
    lda en_y,x
    clc
    adc #2
    cmp #236
    bcs @kill
    sta en_y,x
    lda en_timer,x
    cmp #28
    beq @dFire
    jmp @next
@dFire:
    lda en_x,x
    sta spawn_x
    lda en_y,x
    sta spawn_y
    lda #0
    sta spawn_vx
    lda #48                 ; 下向き高速弾
    sta spawn_vy
    lda #'!'
    sta spawn_tile
    jsr eb_spawn
    ldx en_loop_index
    jmp @next

; ---- Spinner ('X'/'+') ----
@aiSpinner:
    lda en_timer,x
    and #1
    beq @spFireChk
    lda en_y,x
    clc
    adc #1
    cmp #236
    bcs @kill
    sta en_y,x
@spFireChk:
    lda en_timer,x
    and #$3F
    cmp #30
    beq @spFire
    jmp @next
@spFire:
    lda en_x,x
    sta spawn_x
    lda en_y,x
    sta spawn_y
    jsr eb_spawn_aimed
    ldx en_loop_index
    jmp @next

@kill:
    lda #0
    sta en_active,x
    jmp @next

; ---- Cruiser ('W') ----
@aiCruiser:
    lda en_phase,x
    bne @crHover
    ; 降下フェーズ
    lda en_y,x
    clc
    adc #1
    sta en_y,x
    cmp #56
    bcc @nextJ
    lda #1
    sta en_phase,x
@nextJ:
    jmp @next
@crHover:
    ; 左右往復
    lda en_vx,x
    bmi @crLeft
    lda en_x,x
    clc
    adc #1
    sta en_x,x
    cmp #216
    bcc @crFireChk
    lda #(256-1)
    sta en_vx,x
    jmp @crFireChk
@crLeft:
    dec en_x,x
    lda en_x,x
    cmp #24
    bcs @crFireChk
    lda #1
    sta en_vx,x
@crFireChk:
    lda en_timer,x
    and #$3F
    cmp #20
    bne @next
    ; 3方向ファン弾
    lda en_x,x
    sta spawn_x
    lda en_y,x
    clc
    adc #6
    sta spawn_y
    lda #0
    sta spawn_vx
    lda #32
    sta spawn_vy
    lda #'*'
    sta spawn_tile
    jsr eb_spawn
    lda #(256-14)
    sta spawn_vx
    lda #28
    sta spawn_vy
    jsr eb_spawn
    lda #14
    sta spawn_vx
    lda #28
    sta spawn_vy
    jsr eb_spawn
    ldx en_loop_index
    jmp @next

; ---- Asteroid ('O') ----
@aiAsteroid:
    lda en_timer,x
    and #1
    beq @next
    lda en_y,x
    clc
    adc #1
    cmp #236
    bcc @astOk
    jmp @kill
@astOk:
    sta en_y,x

@next:
    inx
    cpx #MAX_ENEMIES
    bne @loopJmp
    rts
@loopJmp:
    jmp @loop
.endproc

; ------------------------------------------------------------
; en_destroy - 敵撃破処理 (in: X = enemy slot)
; ------------------------------------------------------------
; 破壊: A, X, Y
.proc en_destroy
    stx en_loop_index
    lda #0
    sta en_active,x

    lda en_x,x
    ldy en_y,x
    jsr ex_spawn
    lda #NOISE_EXPLODE_SM
    jsr noise_play

    ldx en_loop_index
    ldy en_type,x
    lda en_score_tbl,y
    jsr score_add_pts

    ; アイテムドロップ判定
    ldx en_loop_index
    lda en_type,x
    cmp #EN_CRUISER
    beq @dropGuaranteed
    jsr rng_next
    and #$0F
    cmp #2                  ; 約12.5%
    bcc @dropRand
    rts
@dropGuaranteed:
    jsr rng_next
    and #$03
    cmp #3
    beq @dropBomb
    cmp #2
    beq @dropLife
    lda #IT_POWER
    jmp @doDrop
@dropRand:
    jsr rng_next
    and #$07
    beq @dropLife           ; 12.5% で 1UP
    cmp #3
    bcc @dropBomb           ; 25% で ボム
    lda #IT_POWER           ; 62.5% で パワー
    jmp @doDrop
@dropBomb:
    lda #IT_BOMB
    jmp @doDrop
@dropLife:
    lda #IT_LIFE
@doDrop:
    sta spawn_type
    ldx en_loop_index
    lda en_x,x
    ldy en_y,x
    jsr it_spawn
    rts
.endproc

; ------------------------------------------------------------
; player_trigger_bomb - EMPボム発動 (ボム在庫を1消費)
; ------------------------------------------------------------
; 破壊: A
.proc player_trigger_bomb
    lda player_bombs
    bne @hasBomb
    rts
@hasBomb:
    dec player_bombs
    lda #1
    sta hud_dirty
    jmp player_bomb_effect
.endproc

; ------------------------------------------------------------
; player_bomb_effect - EMPボム効果発動 (在庫非消費)
;   全敵弾消去(小爆発化) + 全敵に6ダメージ + ボスに10ダメージ + フラッシュ/轟音
; ------------------------------------------------------------
; 破壊: A, X, Y
.proc player_bomb_effect
    lda #10
    sta flash_timer
    lda #NOISE_BOMB
    jsr noise_play
    lda #<sfx_bomb_desc
    ldy #>sfx_bomb_desc
    jsr sound_play_sfx

    ; 全敵弾を消去(小爆発に変換)
    ldx #0
@eb:
    lda eb_active,x
    beq @ebN
    stx en_loop_index
    lda #0
    sta eb_active,x
    lda eb_x,x
    ldy eb_y,x
    jsr ex_spawn
    ldx en_loop_index
@ebN:
    inx
    cpx #MAX_EBULLETS
    bne @eb

    ; 全敵に6ダメージ
    ldx #0
@en:
    lda en_active,x
    beq @enN
    stx en_loop_index
    lda en_hp,x
    sec
    sbc #6
    bcs @enAlive
    jsr en_destroy
    ldx en_loop_index
    jmp @enN
@enAlive:
    beq @enKill
    sta en_hp,x
    lda #4
    sta en_flash,x
    jmp @enN
@enKill:
    jsr en_destroy
    ldx en_loop_index
@enN:
    inx
    cpx #MAX_ENEMIES
    bne @en

    ; ボスにも10ダメージ
    lda boss_active
    beq @done
    lda #10
    jsr boss_damage
@done:
    rts
.endproc

; ------------------------------------------------------------
; player_damage - 自機被弾
; ------------------------------------------------------------
; 破壊: A, X, Y
.proc player_damage
    lda player_invuln
    bne @done
    lda player_alive
    beq @done

    lda player_x
    ldy player_y
    jsr ex_spawn
    lda #8
    sta flash_timer
    lda #NOISE_EXPLODE_LG
    jsr noise_play
    lda #<sfx_hurt_desc
    ldy #>sfx_hurt_desc
    jsr sound_play_sfx

    ; 武器Lvが2以上なら1下げる
    lda player_power
    cmp #2
    bcc @decLife
    dec player_power

@decLife:
    dec player_lives
    lda #1
    sta hud_dirty
    lda player_lives
    beq @dead
    lda #PLAYER_INVULN
    sta player_invuln
    rts
@dead:
    lda #0
    sta player_alive
@done:
    rts
.endproc

; ------------------------------------------------------------
; play_sfx_power - アイテム取得効果音 (優先度3)
; ------------------------------------------------------------
; 破壊: A, Y
.proc play_sfx_power
    lda #<sfx_power_desc
    ldy #>sfx_power_desc
    jsr sound_play_sfx
    rts
.endproc

; ------------------------------------------------------------
; collisions_update - 全当たり判定
; ------------------------------------------------------------
; 破壊: A, X, Y
.proc collisions_update
    ; ---- 1. 自機弾 vs 敵 ----
    ldx #0
@pbLoop:
    lda pb_active,x
    beq @pbNextJ
    stx collision_loop_index                ; pb index

    ldy #0
@enLoop:
    lda en_active,y
    beq @enNext

    ; |pb_x - en_x| < 8 && |pb_y - en_y| < 8
    lda pb_x,x
    sec
    sbc en_x,y
    bcs @dx1
    eor #$FF
    adc #1
@dx1:
    cmp #8
    bcs @enNext
    lda pb_y,x
    sec
    sbc en_y,y
    bcs @dy1
    eor #$FF
    adc #1
@dy1:
    cmp #8
    bcs @enNext

    ; 命中!
    lda #0
    sta pb_active,x
    tya
    tax                     ; X = enemy slot
    dec en_hp,x
    beq @enDead
    lda #3
    sta en_flash,x
    lda #NOISE_HIT
    jsr noise_play
    lda #<sfx_hit_desc
    ldy #>sfx_hit_desc
    jsr sound_play_sfx
    ldx collision_loop_index
    jmp @pbNext
@enDead:
    jsr en_destroy
    ldx collision_loop_index
    jmp @pbNext

@pbNextJ:
    jmp @pbNext
@enNext:
    iny
    cpy #MAX_ENEMIES
    bne @enLoop

    ; ---- 2. 自機弾 vs ボス (40x16) ----
    lda boss_active
    beq @pbNext
    lda pb_x,x
    cmp boss_x
    bcc @pbNext
    sec
    sbc boss_x
    cmp #40
    bcs @pbNext
    lda pb_y,x
    cmp boss_y
    bcc @pbNext
    sec
    sbc boss_y
    cmp #16
    bcs @pbNext
    ; ボス命中!
    lda #0
    sta pb_active,x
    lda #1
    jsr boss_damage
    ldx collision_loop_index

@pbNext:
    inx
    cpx #MAX_PBULLETS
    bne @pbLoopJ
    jmp @chkItems
@pbLoopJ:
    jmp @pbLoop

    ; ---- 3. アイテム vs 自機 (10x10 広め) ----
@chkItems:
    lda player_alive
    bne @chkItemsGo
    jmp @done
@chkItemsGo:
    ldx #0
@itLoop:
    lda it_active,x
    beq @itNextJ
    lda it_x,x
    sec
    sbc player_x
    bcs @idx
    eor #$FF
    adc #1
@idx:
    cmp #10
    bcs @itNextJ
    lda it_y,x
    sec
    sbc player_y
    bcs @idy
    eor #$FF
    adc #1
@idy:
    cmp #10
    bcs @itNextJ

    ; 取得!
    stx collision_loop_index
    lda #0
    sta it_active,x
    lda it_type,x
    beq @gotPower
    cmp #IT_BOMB
    beq @gotBomb
    ; 1UP
    jsr play_sfx_power
    lda player_lives
    cmp #MAX_LIVES
    bcs @bonus1000
    inc player_lives
    lda #1
    sta hud_dirty
    jmp @itRestore
@itNextJ:
    jmp @itNext
@gotPower:
    lda player_power
    cmp #MAX_POWER
    bcs @maxPowerBomb
    inc player_power
    jsr play_sfx_power
    jmp @itRestore
@maxPowerBomb:
    ; パワー最大時は在庫を消費せず即座にEMPボム効果を発動
    lda collision_loop_index
    sta it_saved_index
    jsr player_bomb_effect
    lda it_saved_index
    tax
    jmp @itNext
@gotBomb:
    jsr play_sfx_power
    lda player_bombs
    cmp #MAX_BOMBS
    bcs @bonus1000
    inc player_bombs
    lda #1
    sta hud_dirty
    jmp @itRestore
@bonus1000:
    lda #100                ; +1000点
    jsr score_add_pts
@itRestore:
    ldx collision_loop_index
@itNext:
    inx
    cpx #MAX_ITEMS
    beq @itDone
    jmp @itLoop
@itDone:

    ; ---- 4. 自機 vs 敵弾 (小さめ4x4コア判定) ----
    lda player_invuln
    bne @doneJmp
    ldx #0
@ebLoop:
    lda eb_active,x
    beq @ebNext
    lda eb_x,x
    sec
    sbc player_x
    bcs @edx
    eor #$FF
    adc #1
@edx:
    cmp #5
    bcs @ebNext
    lda eb_y,x
    sec
    sbc player_y
    bcs @edy
    eor #$FF
    adc #1
@edy:
    cmp #5
    bcs @ebNext
    lda #0
    sta eb_active,x
    jsr player_damage
    rts
@doneJmp:
    rts
@ebNext:
    inx
    cpx #MAX_EBULLETS
    bne @ebLoop

    ; ---- 5. 自機 vs 敵本体 (6x6) ----
    ldx #0
@ecLoop:
    lda en_active,x
    beq @ecNext
    lda en_x,x
    sec
    sbc player_x
    bcs @ecx
    eor #$FF
    adc #1
@ecx:
    cmp #6
    bcs @ecNext
    lda en_y,x
    sec
    sbc player_y
    bcs @ecy
    eor #$FF
    adc #1
@ecy:
    cmp #6
    bcs @ecNext
    jsr player_damage
    rts
@ecNext:
    inx
    cpx #MAX_ENEMIES
    bne @ecLoop

    ; ---- 6. 自機 vs ボス (36x14) ----
    lda boss_active
    beq @done
    lda player_x
    clc
    adc #4
    cmp boss_x
    bcc @done
    sec
    sbc boss_x
    cmp #38
    bcs @done
    lda player_y
    clc
    adc #4
    cmp boss_y
    bcc @done
    sec
    sbc boss_y
    cmp #15
    bcs @done
    jsr player_damage
@done:
    rts
.endproc
