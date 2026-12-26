; ============================================================
; snd_2ch.s - BGM 2ch(Pulse2)の演奏エンジン
;
; snd_1ch.sと、書き込み先のPulseと名前だけが異なる同じ実装。譜面を読み進めな
; がら音符を鳴らす仕組み(動作中フラグ、停止、発音の抑止、接続、ページ
; 繰り上げ)は、snd_1ch.sの先頭コメントを参照。
;
; Pulse2はSFX(sfx.s)も使うため、SFXの再生中はsound.sがsnd2ch_set_suppress
; で発音を抑止する。譜面は進め続けるため、SFXが終わると、次の音符から
; BGM 1chと同じ位置で鳴り始める。
; ============================================================

.include "constants.inc"
.include "ram.inc"

.import period_lo, period_hi

.export snd2ch_init
.export snd2ch_play
.export snd2ch_stop
.export snd2ch_set_suppress
.export snd2ch_update

.segment "CODE"

; 破壊: A
.proc snd2ch_init
    lda #0
    sta snd2ch_suppress
    lda #BGM_NOTE_TICKS
    sta snd2ch_note_ticks
    jsr snd2ch_stop         ; 初期状態は停止
    rts
.endproc

; ------------------------------------------------------------
; snd2ch_play - 指定した譜面を再生開始する(再生中なら、止めて頭から)
;   in: A = 譜面アドレス下位byte, Y = 上位byte
;   呼び出し側は、このjsrと同時にsnd2ch_note_ticks(ram.inc)へ
;   1音あたりのフレーム数を設定しておくこと(テンポは引数ではなく
;   このRAM変数経由で渡す)。省略した場合は前回設定値のまま鳴る。
; 破壊: A (Yは保持する)
; ------------------------------------------------------------
.proc snd2ch_play
    sta snd2ch_play_ptr_lo  ; 引数(ポインタ下位byte)を退避
    jsr snd2ch_stop         ; 破壊: A(Yは保持する)。前の譜面の状態を残さない
    lda snd2ch_play_ptr_lo
    sta snd2ch_ptr
    sty snd2ch_ptr+1
    sty snd2ch_base_hi      ; ループで先頭ページへ戻るために保持
    lda #1
    sta snd2ch_tick         ; 次のsnd2ch_update呼び出しで即座に1音目を処理させる
    sta snd2ch_active       ; 最後に立てる(立てる前のsnd2ch_updateは何もしない)
    rts
.endproc

; ------------------------------------------------------------
; snd2ch_stop - 停止する
;   動作中フラグを下ろし(以後のsnd2ch_updateは何もしない)、消音し、
;   再生状態(位置・接続状態・直前の音)をクリアする。テンポと発音の抑止は
;   呼び出し側からの入力なので残す。抑止中は、同じPulseを使っている別の
;   エンジンの音を切らないよう、消音を書かない。
; 破壊: A (Yは保持する)
; ------------------------------------------------------------
.proc snd2ch_stop
    lda #0
    sta snd2ch_active       ; 最初に下ろす
    sta snd2ch_pos
    sta snd2ch_connected
    sta snd2ch_prev_note
    lda snd2ch_suppress
    bne @done
    jsr snd2ch_mute
@done:
    rts
.endproc

; ------------------------------------------------------------
; snd2ch_set_suppress - 発音の抑止を設定する
;   in: A = 0なら解除、0以外なら抑止
; 破壊: なし
; ------------------------------------------------------------
.proc snd2ch_set_suppress
    sta snd2ch_suppress
    rts
.endproc

; 破壊: A
.proc snd2ch_mute
    lda #SND2_CTRL_MUTE
    sta SND2_CTRL
    rts
.endproc

; ------------------------------------------------------------
; snd2ch_update - 毎フレーム呼ぶ。動作中なら、1単位長ごとに譜面を1音進める
;   音と休符は1単位長を消費する。制御記号は消費せず、続きを同じ
;   フレームで読む。
; 破壊: A, X, Y
; ------------------------------------------------------------
.proc snd2ch_update
    lda snd2ch_active
    beq @done               ; 動作中でなければ何もしない
    dec snd2ch_tick
    beq @tick
@done:
    rts

@tick:
    lda snd2ch_note_ticks   ; テンポは即値ではなくsnd2ch_note_ticksから読む(可変)
    sta snd2ch_tick
    ldx #0                  ; このupdateでSND_LOOPを読んだ回数

@readByte:
    ldy snd2ch_pos
    lda (snd2ch_ptr),y

    cmp #SND_TERM
    bne @notTerm
    jsr snd2ch_stop         ; 終端に達したら、エンジン自身が停止する
    rts

@notTerm:
    cmp #SND_LOOP
    bne @notLoop
    inx
    cpx #2
    bcs @stall              ; 同じupdate内で2回目のループ=時間を消費する記号を含まない周回
    lda #0
    sta snd2ch_pos
    lda snd2ch_base_hi
    sta snd2ch_ptr+1        ; 譜面が256byteを超えていると上位byteが進んでいるため、先頭ページへ戻す
    jmp @readByte           ; 戻った直後の記号をこのフレームで処理する

@stall:
    jsr snd2ch_stop         ; このまま読み続けるとフレームが終わらないため停止する
    rts

@notLoop:
    cmp #SND_CONNECT_ON
    bne @notConnectOn
    lda snd2ch_connected
    bne @skip               ; すでに有効なら何も変えない
    lda #1
    sta snd2ch_connected
    lda #0
    sta snd2ch_prev_note    ; 無効から有効に変わったとき、直前の音は未定義になる
    jmp @skip

@notConnectOn:
    cmp #SND_CONNECT_OFF
    bne @notConnectOff
    lda #0
    sta snd2ch_connected

@skip:
    inc snd2ch_pos          ; 時間を消費しない記号: 位置だけ進めて、続きを読む
    bne @readByte
    inc snd2ch_ptr+1
    jmp @readByte

@notConnectOff:
    cmp #SND_REST
    bne @notRest
    lda snd2ch_suppress
    bne @restRecord         ; 抑止中はレジスタへ書かない
    jsr snd2ch_mute
@restRecord:
    lda #SND_REST
    sta snd2ch_prev_note
    jmp @advance            ; 休符は1単位長を消費する

@notRest:
    cmp #SND_NOTE_MIN
    bcc @skip               ; 残りの0x21未満は予約の制御記号(無視)
    cmp #SND_NOTE_MAX+1
    bcs @skip               ; 0x7F以上は予約の制御記号(無視)

    sec
    sbc bgm_transpose       ; 移調(階層が深いほど低く。SFXには掛からない)
    bcs @transposeOk
    lda #0                  ; 音符番号の負側アンダーフロー(period表境界外)を防ぐ
@transposeOk:
    tax                     ; 音(X = 移調後のノート番号)
    lda snd2ch_suppress
    bne @record             ; 抑止中はレジスタへ書かない
    cpx snd2ch_prev_note
    bne @play
    lda snd2ch_connected
    bne @record             ; 接続中の同じ音はタイ: 再トリガーしない
@play:
    lda period_lo,x
    sta SND2_LO
    lda period_hi,x
    sta SND2_HI
    lda #SND_CTRL_BGM2
    sta SND2_CTRL           ; 通常ノート受信時に音量を含む制御byteを毎回確定させる
@record:
    stx snd2ch_prev_note

@advance:
    inc snd2ch_pos
    bne @end
    inc snd2ch_ptr+1        ; ページ内のオフセットが256に達したら次のページへ
@end:
    rts
.endproc
