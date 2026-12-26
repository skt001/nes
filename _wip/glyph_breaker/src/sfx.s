; ============================================================
; sfx.s - 効果音(SFX)エンジン
;
; snd_1ch.sと同じ実装で、書き込み先がPulse2、音量がSND_CTRL_SFXで
; ある点だけが異なる。テンポは呼び出し側がsfx_note_ticksに設定する。
; BGMと同じ譜面を
; 同じように解釈する。ループする譜面も、STX/ETXを含む譜面も、BGMと同様に
; 動く(止めるのはsfx_stop)。仕組みは、snd_1ch.sの先頭コメントを参照。
;
; 再生中(sfx_activeが0以外)の間はPulse2を使っている。sound.sがこれを見て、
; BGM 2chの発音を抑止する。譜面はsfx_data.s。
; ============================================================

.include "constants.inc"
.include "ram.inc"

.import period_lo, period_hi

.export sfx_init
.export sfx_play
.export sfx_stop
.export sfx_set_suppress
.export sfx_update

.segment "CODE"

; 破壊: A
.proc sfx_init
    lda #0
    sta sfx_suppress
    lda #SFX_NOTE_TICKS
    sta sfx_note_ticks
    jsr sfx_stop         ; 初期状態は停止
    rts
.endproc

; ------------------------------------------------------------
; sfx_play - 指定した譜面を再生開始する(再生中なら、止めて頭から)
;   in: A = 譜面アドレス下位byte, Y = 上位byte
;   呼び出し側は、このjsrと同時にsfx_note_ticks(ram.inc)へ
;   1音あたりのフレーム数を設定しておくこと(テンポは引数ではなく
;   このRAM変数経由で渡す)。省略した場合は前回設定値のまま鳴る。
; 破壊: A (Yは保持する)
; ------------------------------------------------------------
.proc sfx_play
    sta sfx_play_ptr_lo  ; 引数(ポインタ下位byte)を退避
    jsr sfx_stop         ; 破壊: A(Yは保持する)。前の譜面の状態を残さない
    lda sfx_play_ptr_lo
    sta sfx_ptr
    sty sfx_ptr+1
    sty sfx_base_hi      ; ループで先頭ページへ戻るために保持
    lda #1
    sta sfx_tick         ; 次のsfx_update呼び出しで即座に1音目を処理させる
    sta sfx_active       ; 最後に立てる(立てる前のsfx_updateは何もしない)
    rts
.endproc

; ------------------------------------------------------------
; sfx_stop - 停止する
;   動作中フラグを下ろし(以後のsfx_updateは何もしない)、消音し、
;   再生状態(位置・接続状態・直前の音)をクリアする。テンポと発音の抑止は
;   呼び出し側からの入力なので残す。抑止中は、同じPulseを使っている別の
;   エンジンの音を切らないよう、消音を書かない。
; 破壊: A (Yは保持する)
; ------------------------------------------------------------
.proc sfx_stop
    lda #0
    sta sfx_active       ; 最初に下ろす
    sta sfx_pos
    sta sfx_connected
    sta sfx_prev_note
    lda sfx_suppress
    bne @done
    jsr sfx_mute
@done:
    rts
.endproc

; ------------------------------------------------------------
; sfx_set_suppress - 発音の抑止を設定する
;   in: A = 0なら解除、0以外なら抑止
; 破壊: なし
; ------------------------------------------------------------
.proc sfx_set_suppress
    sta sfx_suppress
    rts
.endproc

; 破壊: A
.proc sfx_mute
    lda #SND2_CTRL_MUTE
    sta SND2_CTRL
    rts
.endproc

; ------------------------------------------------------------
; sfx_update - 毎フレーム呼ぶ。動作中なら、1単位長ごとに譜面を1音進める
;   音と休符は1単位長を消費する。制御記号は消費せず、続きを同じ
;   フレームで読む。
; 破壊: A, X, Y
; ------------------------------------------------------------
.proc sfx_update
    lda sfx_active
    beq @done               ; 動作中でなければ何もしない
    dec sfx_tick
    beq @tick
@done:
    rts

@tick:
    lda sfx_note_ticks   ; テンポは即値ではなくsfx_note_ticksから読む(可変)
    bne @ticksOk
    lda #1                  ; テンポ0は1として扱う(0のままdecすると255になる)
@ticksOk:
    sta sfx_tick
    ldx #0                  ; このupdateでSND_LOOPを読んだ回数

@readByte:
    ldy sfx_pos
    lda (sfx_ptr),y

    cmp #SND_TERM
    bne @notTerm
    jsr sfx_stop         ; 終端に達したら、エンジン自身が停止する
    rts

@notTerm:
    cmp #SND_LOOP
    bne @notLoop
    inx
    cpx #2
    bcs @stall              ; 同じupdate内で2回目のループ=時間を消費する記号を含まない周回
    lda #0
    sta sfx_pos
    lda sfx_base_hi
    sta sfx_ptr+1        ; 譜面が256byteを超えていると上位byteが進んでいるため、先頭ページへ戻す
    jmp @readByte           ; 戻った直後の記号をこのフレームで処理する

@stall:
    jsr sfx_stop         ; このまま読み続けるとフレームが終わらないため停止する
    rts

@notLoop:
    cmp #SND_CONNECT_ON
    bne @notConnectOn
    lda sfx_connected
    bne @skip               ; すでに有効なら何も変えない
    lda #1
    sta sfx_connected
    lda #0
    sta sfx_prev_note    ; 無効から有効に変わったとき、直前の音は未定義になる
    jmp @skip

@notConnectOn:
    cmp #SND_CONNECT_OFF
    bne @notConnectOff
    lda #0
    sta sfx_connected

@skip:
    inc sfx_pos          ; 時間を消費しない記号: 位置だけ進めて、続きを読む
    bne @readByte
    inc sfx_ptr+1
    jmp @readByte

@notConnectOff:
    cmp #SND_REST
    bne @notRest
    lda sfx_suppress
    bne @restRecord         ; 抑止中はレジスタへ書かない
    jsr sfx_mute
@restRecord:
    lda #SND_REST
    sta sfx_prev_note
    jmp @advance            ; 休符は1単位長を消費する

@notRest:
    cmp #SND_NOTE_MIN
    bcc @skip               ; 残りの0x21未満は予約の制御記号(無視)
    cmp #SND_NOTE_MAX+1
    bcs @skip               ; 0x7F以上は予約の制御記号(無視)

    tax                     ; 音(X = ノート番号)
    lda sfx_suppress
    bne @record             ; 抑止中はレジスタへ書かない
    cpx sfx_prev_note
    bne @play
    lda sfx_connected
    bne @record             ; 接続中の同じ音はタイ: 再トリガーしない
@play:
    lda period_lo,x
    sta SND2_LO
    lda period_hi,x
    sta SND2_HI
    lda #SND_CTRL_SFX
    sta SND2_CTRL           ; 通常ノート受信時に音量を含む制御byteを毎回確定させる
@record:
    stx sfx_prev_note

@advance:
    inc sfx_pos
    bne @end
    inc sfx_ptr+1        ; ページ内のオフセットが256に達したら次のページへ
@end:
    rts
.endproc
