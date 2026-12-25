; ============================================================
; snd_1ch.s - BGM 1ch(Pulse1)の演奏エンジン
;
; 譜面(データ規約はconstants.inc、仕様はdoc/SCORE_SPEC.txt)を読み進めな
; がら音符を鳴らすエンジン。snd_2ch.s(BGM 2ch)とsfx.s(SFX)は、書き込み先の
; Pulseと名前だけが異なる同じ実装で、sound.sが3つをまとめて動かす。
;
; 動作中フラグ(snd1ch_active): 0の間、snd1ch_updateは何もしない。
; snd1ch_playで1になり、終端を読む、またはsnd1ch_stopで0になる。初期状態は
; 停止。譜面を処理し続けることを止めるのは、このフラグ。
;
; 停止(snd1ch_stop): 動作中フラグを下ろし、消音し、再生状態(位置・接続
; 状態・直前の音)をクリアする。snd1ch_playは先頭でこれを呼ぶため、曲の
; 切り替えで前の状態が残らない。
;
; 発音の抑止: snd1ch_set_suppressで抑止にすると、譜面は進め続けるが
; APUレジスタへは書き込まない(同じPulseを借りる別のエンジンへ発音を
; 譲るために使う)。抑止を解除すると、次の音符から発音が戻る。抑止中は
; snd1ch_stopの消音も書かない。
;
; 接続(STX〜ETX): 接続状態の間、直前の音と同じ音は再トリガーせずに鳴らし
; 続ける(タイ)。違う音は、そのまま次の音を鳴らす(レガート)。
;
; 通常ノート受信時は、直前の消音状態に関わらず毎回、音量を含む制御
; byteを明示的に書き込む。これにより、復元漏れによる次発音以降の
; 無音化を防いでいる。
;
; 譜面の長さに上限はない(256byteを超えてよい)。読み取り位置は、ポインタの
; 上位byte(snd1ch_ptr+1)がページ、snd1ch_posがページ内のオフセットを持ち、
; snd1ch_posが256に達するとsnd1ch_ptr+1を進める。ループは、保持しておいた
; 先頭アドレスの上位byte(snd1ch_base_hi)へsnd1ch_ptr+1を戻して行う。
; 時間を消費する記号を1つも含まずにループする譜面は、フレームが終わらなく
; なるため、読んだ時点で停止する。
; ============================================================

.include "constants.inc"
.include "ram.inc"

.import period_lo, period_hi

.export snd1ch_init
.export snd1ch_play
.export snd1ch_stop
.export snd1ch_set_suppress
.export snd1ch_update

.segment "CODE"

; 破壊: A
.proc snd1ch_init
    lda #0
    sta snd1ch_suppress
    lda #BGM_NOTE_TICKS
    sta snd1ch_note_ticks
    jsr snd1ch_stop         ; 初期状態は停止
    rts
.endproc

; ------------------------------------------------------------
; snd1ch_play - 指定した譜面を再生開始する(再生中なら、止めて頭から)
;   in: A = 譜面アドレス下位byte, Y = 上位byte
;   呼び出し側は、このjsrと同時にsnd1ch_note_ticks(ram.inc)へ
;   1音あたりのフレーム数を設定しておくこと(テンポは引数ではなく
;   このRAM変数経由で渡す)。省略した場合は前回設定値のまま鳴る。
; 破壊: A (Yは保持する)
; ------------------------------------------------------------
.proc snd1ch_play
    sta snd1ch_play_ptr_lo  ; 引数(ポインタ下位byte)を退避
    jsr snd1ch_stop         ; 破壊: A(Yは保持する)。前の譜面の状態を残さない
    lda snd1ch_play_ptr_lo
    sta snd1ch_ptr
    sty snd1ch_ptr+1
    sty snd1ch_base_hi      ; ループで先頭ページへ戻るために保持
    lda #1
    sta snd1ch_tick         ; 次のsnd1ch_update呼び出しで即座に1音目を処理させる
    sta snd1ch_active       ; 最後に立てる(立てる前のsnd1ch_updateは何もしない)
    rts
.endproc

; ------------------------------------------------------------
; snd1ch_stop - 停止する
;   動作中フラグを下ろし(以後のsnd1ch_updateは何もしない)、消音し、
;   再生状態(位置・接続状態・直前の音)をクリアする。テンポと発音の抑止は
;   呼び出し側からの入力なので残す。抑止中は、同じPulseを使っている別の
;   エンジンの音を切らないよう、消音を書かない。
; 破壊: A (Yは保持する)
; ------------------------------------------------------------
.proc snd1ch_stop
    lda #0
    sta snd1ch_active       ; 最初に下ろす
    sta snd1ch_pos
    sta snd1ch_connected
    sta snd1ch_prev_note
    lda snd1ch_suppress
    bne @done
    jsr snd1ch_mute
@done:
    rts
.endproc

; ------------------------------------------------------------
; snd1ch_set_suppress - 発音の抑止を設定する
;   in: A = 0なら解除、0以外なら抑止
; 破壊: なし
; ------------------------------------------------------------
.proc snd1ch_set_suppress
    sta snd1ch_suppress
    rts
.endproc

; 破壊: A
.proc snd1ch_mute
    lda #SND1_CTRL_MUTE
    sta SND1_CTRL
    rts
.endproc

; ------------------------------------------------------------
; snd1ch_update - 毎フレーム呼ぶ。動作中なら、1単位長ごとに譜面を1音進める
;   音と休符は1単位長を消費する。制御記号は消費せず、続きを同じ
;   フレームで読む。
; 破壊: A, X, Y
; ------------------------------------------------------------
.proc snd1ch_update
    lda snd1ch_active
    beq @done               ; 動作中でなければ何もしない
    dec snd1ch_tick
    beq @tick
@done:
    rts

@tick:
    lda snd1ch_note_ticks   ; テンポは即値ではなくsnd1ch_note_ticksから読む(可変)
    sta snd1ch_tick
    ldx #0                  ; このupdateでSND_LOOPを読んだ回数

@readByte:
    ldy snd1ch_pos
    lda (snd1ch_ptr),y

    cmp #SND_TERM
    bne @notTerm
    jsr snd1ch_stop         ; 終端に達したら、エンジン自身が停止する
    rts

@notTerm:
    cmp #SND_LOOP
    bne @notLoop
    inx
    cpx #2
    bcs @stall              ; 同じupdate内で2回目のループ=時間を消費する記号を含まない周回
    lda #0
    sta snd1ch_pos
    lda snd1ch_base_hi
    sta snd1ch_ptr+1        ; 譜面が256byteを超えていると上位byteが進んでいるため、先頭ページへ戻す
    jmp @readByte           ; 戻った直後の記号をこのフレームで処理する

@stall:
    jsr snd1ch_stop         ; このまま読み続けるとフレームが終わらないため停止する
    rts

@notLoop:
    cmp #SND_CONNECT_ON
    bne @notConnectOn
    lda snd1ch_connected
    bne @skip               ; すでに有効なら何も変えない
    lda #1
    sta snd1ch_connected
    lda #0
    sta snd1ch_prev_note    ; 無効から有効に変わったとき、直前の音は未定義になる
    jmp @skip

@notConnectOn:
    cmp #SND_CONNECT_OFF
    bne @notConnectOff
    lda #0
    sta snd1ch_connected

@skip:
    inc snd1ch_pos          ; 時間を消費しない記号: 位置だけ進めて、続きを読む
    bne @readByte
    inc snd1ch_ptr+1
    jmp @readByte

@notConnectOff:
    cmp #SND_REST
    bne @notRest
    lda snd1ch_suppress
    bne @restRecord         ; 抑止中はレジスタへ書かない
    jsr snd1ch_mute
@restRecord:
    lda #SND_REST
    sta snd1ch_prev_note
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
    lda snd1ch_suppress
    bne @record             ; 抑止中はレジスタへ書かない
    cpx snd1ch_prev_note
    bne @play
    lda snd1ch_connected
    bne @record             ; 接続中の同じ音はタイ: 再トリガーしない
@play:
    lda period_lo,x
    sta SND1_LO
    lda period_hi,x
    sta SND1_HI
    lda #SND_CTRL_BGM1
    sta SND1_CTRL           ; 通常ノート受信時に音量を含む制御byteを毎回確定させる
@record:
    stx snd1ch_prev_note

@advance:
    inc snd1ch_pos
    bne @end
    inc snd1ch_ptr+1        ; ページ内のオフセットが256に達したら次のページへ
@end:
    rts
.endproc
