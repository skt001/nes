; ============================================================
; rogue_turn_ext.inc (dungeon / 3D一人称用)
; 巻物効果(scroll_blast)と被弾時の振り向き(face_attacker)。
; ============================================================

; scroll_blast - チェビシェフ距離3以内の敵全員に5ダメージ。
; 視界には依らない (向きや壁で効果が変わらない)。破壊: A, X, Y
.proc scroll_blast
    ldx #0
@loop:
    ENT_TEST_EMPTY
    beq @next
    stx calc_i
    ENT_LOAD_X
    sec
    sbc player_x
    bcs @dxPos
    eor #$FF
    clc
    adc #1
@dxPos:
    cmp #4
    bcs @nextI
    ldx calc_i
    ENT_LOAD_Y
    sec
    sbc player_y
    bcs @dyPos
    eor #$FF
    clc
    adc #1
@dyPos:
    cmp #4
    bcs @nextI
    ldx calc_i
    lda en_hp,x
    sec
    sbc #5
    sta en_hp,x
    bcc @blastKill
    lda calc_i
    sta hit_flash_index
    lda #8
    sta hit_flash_timer
    jmp @nextI
@blastKill:
    ldx calc_i
    ENT_LOAD_FOE_TYPE
    tay
    lda en_score_tbl,y
    jsr add_score
    ldx calc_i
    ENT_LOAD_FOE_TYPE
    tay
    lda en_xp_tbl,y
    jsr gain_xp
    ldx calc_i
    jsr ent_clear
@nextI:
    ldx calc_i
@next:
    inx
    cpx #MAX_ENEMIES
    bcc @loop
    rts
.endproc

; face_attacker - calc_i の敵のいる直交方向へ向きを変える。
; 攻撃は直交隣接とブレスだけなので方向は一意に決まる。
; 複数から攻撃されたターンは最後の攻撃者を向く。破壊: A, X
.proc face_attacker
    ldx calc_i
    ENT_LOAD_X
    cmp player_x
    beq @sameX
    bcc @west
    lda #1                  ; 東
    sta player_dir
    rts
@west:
    lda #3                  ; 西
    sta player_dir
    rts
@sameX:
    ldx calc_i
    ENT_LOAD_Y
    cmp player_y
    bcc @north
    lda #2                  ; 南
    sta player_dir
    rts
@north:
    lda #0                  ; 北
    sta player_dir
    rts
.endproc
