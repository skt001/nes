; ============================================================
; sound.s - サウンドエンジンの窓口(親)
; ============================================================

.include "constants.inc"
.include "ram.inc"

.import snd1ch_init, snd1ch_play, snd1ch_stop, snd1ch_update
.import snd2ch_init, snd2ch_play, snd2ch_stop, snd2ch_update, snd2ch_set_suppress
.import sfx_init, sfx_play, sfx_stop, sfx_update
.import noise_init

.export sound_init
.export sound_update
.export sound_stop_bgm
.export sound_stop_sfx
.export sound_play_bgm
.export sound_play_sfx

.segment "CODE"

; 破壊: A
.proc sound_init
    lda #SND_ENABLE_MASK
    sta SND_STATUS

    jsr snd1ch_init
    jsr snd2ch_init
    jsr sfx_init
    jsr noise_init
    lda #0
    sta sfx_priority
    rts
.endproc

; 破壊: A
.proc sound_stop_bgm
    jsr snd1ch_stop
    jsr snd2ch_stop
    rts
.endproc

; 破壊: A
.proc sound_stop_sfx
    jsr sfx_stop
    lda #0
    sta sfx_priority
    rts
.endproc

; ------------------------------------------------------------
; sound_play_bgm - BGM記述子で1ch・2chを再生開始する(再生中なら頭から)
;   in: A = 記述子アドレス下位byte, Y = 上位byte
; 破壊: A, Y
; ------------------------------------------------------------
.proc sound_play_bgm
    sta sound_desc_ptr
    sty sound_desc_ptr+1

    ldy #0
    lda (sound_desc_ptr),y
    sta bgm_title_ptr
    iny
    lda (sound_desc_ptr),y
    sta bgm_title_ptr+1
    iny
    lda (sound_desc_ptr),y
    sta snd1ch_note_ticks
    iny
    lda (sound_desc_ptr),y
    sta sound_score_lo
    iny
    lda (sound_desc_ptr),y
    tay
    lda sound_score_lo
    jsr snd1ch_play

    ldy #5
    lda (sound_desc_ptr),y
    sta snd2ch_note_ticks
    iny
    lda (sound_desc_ptr),y
    sta sound_score_lo
    iny
    lda (sound_desc_ptr),y
    tay
    lda sound_score_lo
    jsr snd2ch_play
    rts
.endproc

; ------------------------------------------------------------
; sound_play_sfx - SFX記述子で効果音を再生開始する
;   in: A = 記述子アドレス下位byte, Y = 上位byte
;   再生中のSFXより優先度が低ければ何もしない。
; 破壊: A, Y
; ------------------------------------------------------------
.proc sound_play_sfx
    sta sound_desc_ptr
    sty sound_desc_ptr+1

    lda sfx_active
    beq @play
    ldy #3
    lda (sound_desc_ptr),y
    cmp sfx_priority
    bcs @play
    rts
@play:
    ldy #0
    lda (sound_desc_ptr),y
    sta sfx_title_ptr
    iny
    lda (sound_desc_ptr),y
    sta sfx_title_ptr+1
    iny
    lda (sound_desc_ptr),y
    sta sfx_note_ticks
    iny
    lda (sound_desc_ptr),y
    sta sfx_priority
    iny
    lda (sound_desc_ptr),y
    sta sound_score_lo
    iny
    lda (sound_desc_ptr),y
    tay
    lda sound_score_lo
    jsr sfx_play
    rts
.endproc

; ------------------------------------------------------------
; sound_update - 毎vblank、nmi.sから直接呼ばれる
; 破壊: A, X, Y
; ------------------------------------------------------------
.proc sound_update
    jsr sfx_update
    lda sfx_active          ; 0以外=SFXがPulse2を使っている
    jsr snd2ch_set_suppress
    jsr snd1ch_update
    jsr snd2ch_update
    lda sfx_active
    bne @done
    lda #0
    sta sfx_priority
@done:
    rts
.endproc
