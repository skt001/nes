; ============================================================
; waves.s - ステージ別ウェーブディレクター (3ステージ × 各10ウェーブ)
;   各エントリ 4 byte:
;     wait_frames, enemy_type, spawn_x, count (or $FF=BOSS出現!)
;   count > 1 のときは横へ等間隔に編隊配置する。
; ============================================================

.include "constants.inc"
.include "ram.inc"

.import en_spawn
.import boss_spawn
.import sound_play_sfx
.import sfx_warn_desc

.export waves_reset
.export waves_update

.segment "RODATA"
; Stage 0: STARFIELD
waves_stage0:
    .byte  40, EN_SCOUT,     56, 3
    .byte 120, EN_SCOUT,    140, 3
    .byte 120, EN_DART,      32, 2
    .byte 100, EN_ASTEROID, 120, 2
    .byte 110, EN_SPINNER,   80, 2
    .byte 120, EN_CRUISER,  120, 1
    .byte 130, EN_SCOUT,     40, 4
    .byte 110, EN_DART,     190, 2
    .byte 100, EN_SPINNER,   64, 3
    .byte 130, EN_CRUISER,   96, 1
    .byte 140, $FF,           0, 0      ; BOSS!

; Stage 1: ASTEROID BELT
waves_stage1:
    .byte  40, EN_ASTEROID,  56, 3
    .byte 110, EN_DART,      40, 3
    .byte 110, EN_SCOUT,     80, 4
    .byte 100, EN_ASTEROID, 100, 2
    .byte 110, EN_SPINNER,   60, 3
    .byte 120, EN_CRUISER,   72, 1
    .byte 120, EN_DART,     180, 3
    .byte 100, EN_ASTEROID,  64, 3
    .byte 120, EN_CRUISER,  160, 1
    .byte 130, EN_SPINNER,   56, 3
    .byte 140, $FF,           0, 0      ; BOSS!

; Stage 2: ORBITAL CITADEL
waves_stage2:
    .byte  35, EN_DART,      48, 3
    .byte 100, EN_SPINNER,   56, 3
    .byte 110, EN_CRUISER,   80, 1
    .byte 110, EN_SCOUT,     36, 4
    .byte 100, EN_CRUISER,  170, 1
    .byte 110, EN_DART,     190, 3
    .byte 100, EN_SPINNER,   64, 3
    .byte 110, EN_ASTEROID,  88, 2
    .byte 100, EN_CRUISER,  112, 1
    .byte 110, EN_SPINNER,   48, 4
    .byte 140, $FF,           0, 0      ; BOSS!

wave_tbl_lo:
    .byte <waves_stage0, <waves_stage1, <waves_stage2
wave_tbl_hi:
    .byte >waves_stage0, >waves_stage1, >waves_stage2

.segment "CODE"

; 破壊: A
.proc waves_reset
    lda #0
    sta wave_idx
    lda #30
    sta wave_wait
    rts
.endproc

; 破壊: A, X, Y
.proc waves_update
    lda wave_wait
    beq @fire
    dec wave_wait
    rts

@fire:
    ; ptr0 = waves_stage[stage_num]
    ldy stage_num
    lda wave_tbl_lo,y
    sta ptr0
    lda wave_tbl_hi,y
    sta ptr0+1

    ; offset = wave_idx * 4
    lda wave_idx
    asl a
    asl a
    tay

    ; byte0 = 次の待機フレーム (現在エントリの発火後)
    lda (ptr0),y
    sta wave_next_wait                ; wait (next wave)
    iny
    lda (ptr0),y            ; type
    cmp #$FF
    beq @startBoss
    sta wave_enemy_type                ; enemy type
    iny
    lda (ptr0),y            ; base spawn_x
    sta wave_spawn_x
    iny
    lda (ptr0),y            ; count
    sta wave_spawn_count

    ; 編隊スポーン (横間隔32px)
@spawnLoop:
    lda wave_enemy_type
    ldx wave_spawn_x
    ldy #16
    jsr en_spawn
    lda wave_spawn_x
    clc
    adc #32
    cmp #232
    bcc @xOk
    lda #40
@xOk:
    sta wave_spawn_x
    lda wave_spawn_count
    sec
    sbc #1
    beq @spawnDone
    sta wave_spawn_count
    jmp @spawnLoop
@spawnDone:

    ; 次ウェーブ待機セット
    inc wave_idx
    lda wave_next_wait
    ; Loop 2+ は少しテンポアップ
    ldx loop_count
    beq @setWait
    cmp #40
    bcc @setWait
    sec
    sbc #15
@setWait:
    sta wave_wait
    rts

@startBoss:
    ; WARNING フェーズ開始 (ボス警報＋敵弾消去)
    lda #PHASE_WARNING
    sta game_phase
    lda #90
    sta phase_timer
    lda #1
    sta boss_hud_dirty
    lda #<sfx_warn_desc
    ldy #>sfx_warn_desc
    jsr sound_play_sfx

    ; 敵弾消去でフェアなボス入場
    ldx #0
@ebClr:
    lda #0
    sta eb_active,x
    inx
    cpx #MAX_EBULLETS
    bne @ebClr
    rts
.endproc
