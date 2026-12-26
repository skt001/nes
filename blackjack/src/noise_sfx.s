; ============================================================
; noise_sfx.s - APUノイズチャンネル効果音エンジン
; Pulse譜面エンジン(snd_1ch/snd_2ch/sfx)とは独立に、
; APU Noise ($400C/$400E/$400F) でカードスナップ等の音を鳴らす。
; ============================================================

.include "constants.inc"
.include "ram.inc"

.export noise_init
.export noise_play
.export noise_update

.segment "RODATA"

; 種別ごとの持続フレーム数・初期音量・周波数 (添字は種別-1)
; 音量は初期音量から持続フレーム数かけて直線的に0まで減衰する。
;   NOISE_HIT        : カード配布の短いスナップ
;   NOISE_EXPLODE_SM : 勝利時の軽い演出
;   NOISE_EXPLODE_LG : 敗北/バースト時の低いノイズ
;   NOISE_BOMB       : ブラックジャック演出
noise_duration_tbl: .byte 4, 10, 18, 28
noise_volume_tbl:   .byte 8, 11, 13, 15
noise_freq_tbl:     .byte $03, $07, $0B, $0D

.segment "CODE"

; 破壊: A
.proc noise_init
    lda #0
    sta noise_timer
    sta noise_type
    sta noise_volume
    sta noise_volume_init
    sta noise_fade_acc
    lda #(SND_FLAG_HALT | SND_FLAG_CVOL)  ; vol=0
    sta NOISE_CTRL
    rts
.endproc

; in: A = NOISE_* 種別 (1..4)
; 破壊: A, X
.proc noise_play
    cmp #NOISE_HIT
    bcc @ignore
    cmp #NOISE_BOMB+1
    bcs @ignore
    ldx noise_timer
    beq @accept
    cmp noise_type
    bcc @ignore
@accept:
    sta noise_type
    tax
    dex
    lda noise_duration_tbl,x
    sta noise_timer
    lda noise_volume_tbl,x
    sta noise_volume
    sta noise_volume_init
    lda #0
    sta noise_fade_acc
    lda noise_volume
    ora #(SND_FLAG_HALT | SND_FLAG_CVOL)
    sta NOISE_CTRL
    lda noise_freq_tbl,x
    sta NOISE_FREQ
    lda #$00
    sta NOISE_LEN
@ignore:
    rts
.endproc

; 毎フレーム NMI から呼ぶ (初期音量から直線減衰し、終了フレームで0)
; 破壊: A, X
.proc noise_update
    lda noise_timer
    beq @done
    dec noise_timer
    beq @mute

    ldx noise_type
    dex
    lda noise_fade_acc
    clc
    adc noise_volume_init
@fade:
    cmp noise_duration_tbl,x
    bcc @fadeDone
    sec
    sbc noise_duration_tbl,x
    dec noise_volume
    jmp @fade
@fadeDone:
    sta noise_fade_acc
    lda noise_volume
    bpl @volOk
    lda #0
    sta noise_volume
@volOk:
    ora #(SND_FLAG_HALT | SND_FLAG_CVOL)
    sta NOISE_CTRL
    rts

@mute:
    lda #0
    sta noise_type
    sta noise_volume
    lda #(SND_FLAG_HALT | SND_FLAG_CVOL)
    sta NOISE_CTRL
@done:
    rts
.endproc
