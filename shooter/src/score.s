; ============================================================
; score.s - 6桁 unpacked BCD スコア & ハイスコア管理
;   score_bcd[0] が十万の位 .. score_bcd[5] が一の位
; ============================================================

.include "constants.inc"
.include "ram.inc"

.export score_init_all
.export score_reset
.export score_add_pts

.segment "CODE"

; 電源投入・初回のみハイスコアも0初期化
; 破壊: A, X
.proc score_init_all
    ldx #5
    lda #0
@loop:
    sta score_bcd,x
    sta hiscore_bcd,x
    dex
    bpl @loop
    rts
.endproc

; ゲーム開始時のスコア初期化(ハイスコアは維持)
; 破壊: A, X
.proc score_reset
    ldx #5
    lda #0
@loop:
    sta score_bcd,x
    dex
    bpl @loop
    sta new_record
    lda #1
    sta hud_dirty
    rts
.endproc

; score_bcd に (A * 10) 点を加算する。例: A=10 → +100点, A=50 → +500点, A=100 → +1000点
;   in: A = 加算値(10の位単位、0..255)
;   破壊: A, X, Y
.proc score_add_pts
    ; A を 100の位(Y) と 10の位(score_add_value) と 1000の位(X) に簡易分解せず、ループで1桁ずつ加算
    sta score_add_value
    lda #0
    sta score_add_hundreds          ; 100の位
    lda score_add_value
@div10:
    cmp #10
    bcc @divDone
    sec
    sbc #10
    inc score_add_hundreds
    bne @div10
@divDone:
    ; A = 十の位(index 4), score_add_hundreds = 百の位(index 3)
    clc
    adc score_bcd+4
    sta score_bcd+4
    lda score_add_hundreds
    clc
    adc score_bcd+3
    sta score_bcd+3

    ; 桁上がり処理 (index 4 -> 0)
    ldx #4
@carry:
    lda score_bcd,x
@sub10:
    cmp #10
    bcc @next
    sec
    sbc #10
    sta score_bcd,x
    cpx #0
    beq @cap
    inc score_bcd-1,x
    lda score_bcd,x
    jmp @sub10
@cap:
    ; 999999 でカンスト
    ldy #5
    lda #9
@fill9:
    sta score_bcd,y
    dey
    bpl @fill9
    jmp @chkHi
@next:
    dex
    bpl @carry

@chkHi:
    ; ハイスコア比較
    ldx #0
@cmp:
    lda score_bcd,x
    cmp hiscore_bcd,x
    bcc @done
    bne @copyHi
    inx
    cpx #6
    bne @cmp
    jmp @done

@copyHi:
    ldx #5
@copyLoop:
    lda score_bcd,x
    sta hiscore_bcd,x
    dex
    bpl @copyLoop
    lda #1
    sta new_record

@done:
    lda #1
    sta hud_dirty
    rts
.endproc
