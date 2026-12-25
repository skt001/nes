; ============================================================
; noise_sfx.s - APUノイズチャンネル効果音エンジン
; Pulse譜面エンジン(snd_1ch/snd_2ch/sfx)とは独立に、
; APU Noise ($400C/$400E/$400F) で爆発・衝突などの音を鳴らす。
;
; 呼び出し方:
;   初期化: sound_init が noise_init を呼ぶ
;   再生:   A = NOISE_* 種別を入れて noise_play
;   更新:   NMI が毎フレーム noise_update を呼ぶ (音量フェード)
;
; 種別番号はそのまま優先度である (大きいほど強い)。
; 再生中により弱い音を要求しても無視される。
; 不要なら、このファイルと呼び出し・定数・RAM変数を消す。
; ============================================================

.include "constants.inc"
.include "ram.inc"

.export noise_init
.export noise_play
.export noise_update

.segment "RODATA"

; 種別ごとの持続フレーム数・音量・周波数 (添字は種別-1)
noise_duration_tbl: .byte 3, 10, 22, 36
noise_volume_tbl:   .byte 6, 10, 15, 15
noise_freq_tbl:     .byte $04, $08, $0C, $0E

.segment "CODE"

; 破壊: A
.proc noise_init
    lda #0
    sta noise_timer
    sta noise_type
    lda #%00110000          ; length halt + cvol + vol=0
    sta NOISE_CTRL
    rts
.endproc

; in: A = NOISE_* 種別 (1..4)
; 破壊: A, X
.proc noise_play
    ; 種別の検証を先に行う (未知の種別では状態を変えない)
    cmp #NOISE_HIT
    bcc @ignore
    cmp #NOISE_BOMB+1
    bcs @ignore
    ; 再生中なら、弱い音では上書きしない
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
    ora #%00110000
    sta NOISE_CTRL
    lda noise_freq_tbl,x
    sta NOISE_FREQ
    lda #$00
    sta NOISE_LEN
@ignore:
    rts
.endproc

; 毎フレーム NMI から呼ぶ (音量をフェードアウト)
; 破壊: A
.proc noise_update
    lda noise_timer
    beq @done
    dec noise_timer
    beq @mute

    ; noise_timer を 0..15 にクランプして音量フェード
    lda noise_timer
    lsr a
    cmp #15
    bcc @volOk
    lda #15
@volOk:
    ora #%00110000
    sta NOISE_CTRL
    rts

@mute:
    lda #0
    sta noise_type
    lda #%00110000
    sta NOISE_CTRL
@done:
    rts
.endproc
