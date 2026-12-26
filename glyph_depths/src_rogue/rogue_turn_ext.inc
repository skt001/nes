; ============================================================
; rogue_turn_ext.inc (rogue / 2D見下ろし用)
; 巻物効果(scroll_blast)の差分実装。
; ============================================================

; scroll_blast - 視界内の敵全員に5ダメージ。破壊: A, X, Y
.proc scroll_blast
    ldx #0
@loop:
    ENT_TEST_EMPTY
    beq @next
    stx calc_i
    ENT_LOAD_X
    sta calc_x
    ENT_LOAD_Y
    sta calc_y
    lda #<map_visible
    sta ptr0
    lda #>map_visible
    sta ptr0+1
    jsr bit_test
    beq @nextI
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
