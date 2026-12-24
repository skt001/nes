; ============================================================
; dtmf.s - DTMF信号の発音エンジン
; Pulse譜面エンジン(snd_1ch/snd_2ch/sfx)とは独立に、2つのPulseで
; DTMF信号(電話のプッシュ音)を鳴らす。1つのキーは、低群の1周波数と
; 高群の1周波数を同時に鳴らして表す。低群をPulse1、高群をPulse2が鳴らす。
;
; 譜面はDTMF専用の文字列で、音符の譜面(doc/SCORE_SPEC.txt)とは別の
; 規則を持つ。仕様は doc/DTMF_SPEC.txt。キーと周波数の対応は
; dtmf_table.s(生成物)が持つ。
;
; 呼び出し方:
;   初期化: sound_init が dtmf_init を呼ぶ
;   再生:   sound_play_dtmf が dtmf_play を呼ぶ
;   停止:   sound_stop_dtmf が dtmf_stop を呼ぶ
;   更新:   sound_update が毎フレーム dtmf_update を呼ぶ
;
; Pulse1とPulse2は他のエンジンも使う。動作中かどうかは dtmf_active で
; sound.s へ伝わり、sound.s が他のエンジンの発音を抑止する。
; 不要なら、このファイルと呼び出し・定数・RAM変数・表を消す。
; ============================================================

.include "constants.inc"
.include "ram.inc"

.import dtmf_key_char, dtmf_row_timer, dtmf_col_timer

.export dtmf_init
.export dtmf_play
.export dtmf_stop
.export dtmf_update

.assert DTMF_TONE_FRAMES >= 1, error, "DTMF_TONE_FRAMESは1以上にする"
.assert DTMF_GAP_FRAMES >= 1, error, "DTMF_GAP_FRAMESは1以上にする"
.assert DTMF_REST_FRAMES >= 1, error, "DTMF_REST_FRAMESは1以上にする"

.segment "CODE"

; 破壊: A
.proc dtmf_init
    lda #0
    sta dtmf_active
    sta dtmf_sounding
    sta dtmf_pos
    jsr dtmf_mute           ; 初期状態は無音
    rts
.endproc

; ------------------------------------------------------------
; dtmf_play - 指定した譜面を再生開始する(再生中なら、止めて頭から)
;   in: A = 譜面アドレス下位byte, Y = 上位byte
; 破壊: A (Yは保持する)
; ------------------------------------------------------------
.proc dtmf_play
    sta dtmf_play_ptr_lo    ; 引数(ポインタ下位byte)を退避
    jsr dtmf_stop           ; 破壊: A(Yは保持する)。前の譜面の状態を残さない
    lda dtmf_play_ptr_lo
    sta dtmf_ptr
    sty dtmf_ptr+1
    lda #1
    sta dtmf_tick           ; 次のdtmf_update呼び出しで即座に1文字目を処理させる
    sta dtmf_active         ; 最後に立てる(立てる前のdtmf_updateは何もしない)
    rts
.endproc

; ------------------------------------------------------------
; dtmf_stop - 停止する
;   動作中だったときだけ消音する(動作していないときに消音を書くと、
;   同じPulseを使っている別のエンジンの音を切ってしまうため)。
;   再生状態(位置・区間)はクリアする。
; 破壊: A (Yは保持する)
; ------------------------------------------------------------
.proc dtmf_stop
    lda dtmf_active
    beq @clear
    jsr dtmf_mute
@clear:
    lda #0
    sta dtmf_active
    sta dtmf_pos
    sta dtmf_sounding
    rts
.endproc

; 2つのPulseを消音する。
; 破壊: A (Yは保持する)
.proc dtmf_mute
    lda #DTMF_CTRL_MUTE
    sta SND1_CTRL
    sta SND2_CTRL
    rts
.endproc

; ------------------------------------------------------------
; dtmf_update - 毎フレーム、sound_updateから呼ばれる
;   現在の区間の残りを1減らし、0になったら次の区間へ進む。
;   音の区間が終わったら消音して間隔(無音)に入り、無音の区間が終わったら
;   譜面から次の文字を読む。キーなら音の区間、休止記号なら無音の区間、
;   終端なら停止する。
; 破壊: A, X, Y
; ------------------------------------------------------------
.proc dtmf_update
    lda dtmf_active
    beq @done
    dec dtmf_tick
    bne @done               ; 区間の途中
    lda dtmf_sounding
    beq @nextChar           ; 無音の区間が終わった
    jsr dtmf_mute           ; 音の区間が終わった: 間隔(無音)に入る
    lda #0
    sta dtmf_sounding
    lda #DTMF_GAP_FRAMES
    sta dtmf_tick
@done:
    rts

@nextChar:
    ldy dtmf_pos
    lda (dtmf_ptr),y
    cmp #DTMF_TERM
    beq @finish
    inc dtmf_pos
    bne @read
    inc dtmf_ptr+1          ; ページ内のオフセットが256に達したら次のページへ
@read:
    cmp #DTMF_REST
    beq @rest
    ldx #15
@find:
    cmp dtmf_key_char,x
    beq @found
    dex
    bpl @find
    jmp @nextChar           ; 表にない文字は、時間を消費せず読み飛ばす

@rest:
    lda #DTMF_REST_FRAMES
    sta dtmf_tick
    rts

@found:
    txa
    and #3
    tay                     ; Y = 列(高群)
    txa
    lsr a
    lsr a
    tax                     ; X = 行(低群)
    lda dtmf_row_timer,x
    sta SND1_LO
    lda dtmf_col_timer,y
    sta SND2_LO
    lda #0                  ; タイマ値は255以下のため、上位bitは0
    sta SND1_HI
    sta SND2_HI
    lda #DTMF_CTRL_LOW
    sta SND1_CTRL
    lda #DTMF_CTRL_HIGH
    sta SND2_CTRL
    lda #1
    sta dtmf_sounding
    lda #DTMF_TONE_FRAMES
    sta dtmf_tick
    rts

@finish:
    jsr dtmf_stop           ; 直前が無音の区間のため、再度の消音は無害
    rts
.endproc
