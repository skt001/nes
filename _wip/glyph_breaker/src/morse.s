; ============================================================
; morse.s - モールス信号の発音エンジン
; Pulse譜面エンジン(snd_1ch/snd_2ch/sfx)とは独立に、英文テキストの
; 譜面をモールス符号へ変換してPulse2で鳴らす。SFXと同じくPulse2を
; 借りて鳴らすため、再生中はBGM 2chとSFXの発音が抑止される
; (sound.s)。BGM 1ch(Pulse1)はそのまま鳴る。
;
; 譜面はモールス専用の文字列で、音符の譜面(doc/SCORE_SPEC.txt)とも
; DTMFの譜面(doc/DTMF_SPEC.txt)とも別の規則を持つ。仕様は
; doc/MORSE_SPEC.txt。文字と符号の対応はこのファイルの末尾の表が持つ。
;
; 呼び出し方:
;   初期化: sound_init が morse_init を呼ぶ
;   再生:   sound_play_morse が morse_play を呼ぶ
;   停止:   sound_stop_morse が morse_stop を呼ぶ
;   更新:   sound_update が毎フレーム morse_update を呼ぶ
;
; Pulse2は他のエンジンも使う。動作中かどうかは morse_active で
; sound.s へ伝わり、sound.s がBGM 2chとSFXの発音を抑止する。
; 逆にDTMFが動作中の間は、sound.s が morse_set_suppress でこの
; エンジンの発音を抑止する(譜面は進め続ける)。
; 不要なら、このファイルと呼び出し・定数・RAM変数を消す。
; ============================================================

.include "constants.inc"
.include "ram.inc"

.export morse_init
.export morse_play
.export morse_stop
.export morse_set_suppress
.export morse_update

.assert MORSE_UNIT_FRAMES >= 1, error, "MORSE_UNIT_FRAMESは1以上にする"
; 無音の区間は最大で単位長の4倍(スペース)を1byteのカウンタで数える
.assert MORSE_UNIT_FRAMES <= 63, error, "MORSE_UNIT_FRAMESは63以下にする"

.segment "CODE"

; 破壊: A
.proc morse_init
    lda #0
    sta morse_suppress
    sta morse_active
    sta morse_sounding
    sta morse_pos
    sta morse_count
    jsr morse_mute          ; 初期状態は無音
    rts
.endproc

; ------------------------------------------------------------
; morse_play - 指定した譜面を再生開始する(再生中なら、止めて頭から)
;   in: A = 譜面アドレス下位byte, Y = 上位byte
; 破壊: A (Yは保持する)
; ------------------------------------------------------------
.proc morse_play
    sta morse_play_ptr_lo   ; 引数(ポインタ下位byte)を退避
    jsr morse_stop          ; 破壊: A(Yは保持する)。前の譜面の状態を残さない
    lda morse_play_ptr_lo
    sta morse_ptr
    sty morse_ptr+1
    lda #1
    sta morse_tick          ; 次のmorse_update呼び出しで即座に1文字目を処理させる
    sta morse_active        ; 最後に立てる(立てる前のmorse_updateは何もしない)
    rts
.endproc

; ------------------------------------------------------------
; morse_stop - 停止する
;   動作中だったときだけ消音する(動作していないときに消音を書くと、
;   同じPulseを使っている別のエンジンの音を切ってしまうため)。
;   抑止中も、同じ理由で消音を書かない。再生状態(位置・区間・符号)は
;   クリアする。発音の抑止は呼び出し側からの入力なので残す。
; 破壊: A (Yは保持する)
; ------------------------------------------------------------
.proc morse_stop
    lda morse_active
    beq @clear
    jsr morse_mute
@clear:
    lda #0
    sta morse_active
    sta morse_pos
    sta morse_sounding
    sta morse_count
    rts
.endproc

; ------------------------------------------------------------
; morse_set_suppress - 発音の抑止を設定する
;   in: A = 0なら解除、0以外なら抑止
; 破壊: なし
; ------------------------------------------------------------
.proc morse_set_suppress
    sta morse_suppress
    rts
.endproc

; Pulse2を消音する。抑止中はレジスタへ書かない。
; 破壊: A (Yは保持する)
.proc morse_mute
    lda morse_suppress
    bne @done
    lda #MORSE_CTRL_MUTE
    sta SND2_CTRL
@done:
    rts
.endproc

; ------------------------------------------------------------
; morse_update - 毎フレーム、sound_updateから呼ばれる
;   現在の区間の残りを1減らし、0になったら次の区間へ進む。
;   音の区間が終わったら消音して無音の区間に入る。無音の長さは、
;   同じ文字の符号が残っていれば単位長1つ分(符号間)、文字が終わって
;   いれば単位長3つ分(文字間)である。無音の区間が終わったら、符号が
;   残っていれば次の符号を鳴らし、残っていなければ譜面から次の文字を
;   読む。スペースは単位長4つ分の無音を足す(直前の文字間の3つ分と
;   合わせて単語間の7つ分になる)。対応する文字なら符号の先頭を鳴らし、
;   終端なら停止する。
; 破壊: A, X, Y
; ------------------------------------------------------------
.proc morse_update
    lda morse_active
    beq @done
    dec morse_tick
    bne @done               ; 区間の途中
    lda morse_sounding
    beq @next               ; 無音の区間が終わった
    jsr morse_mute          ; 音の区間が終わった: 無音の区間に入る
    lda #0
    sta morse_sounding
    lda morse_count
    beq @charGap
    lda #MORSE_UNIT_FRAMES  ; 符号間: 単位長1つ分
    sta morse_tick
@done:
    rts

@charGap:
    lda #(MORSE_UNIT_FRAMES * 3)    ; 文字間: 単位長3つ分
    sta morse_tick
    rts

@next:
    lda morse_count
    bne @element            ; 同じ文字の次の符号

@nextChar:
    ldy morse_pos
    lda (morse_ptr),y
    cmp #MORSE_TERM
    beq @finish
    inc morse_pos
    bne @read
    inc morse_ptr+1         ; ページ内のオフセットが256に達したら次のページへ
@read:
    cmp #MORSE_SPACE
    beq @space
    cmp #'A'
    bcc @digit
    cmp #'Z'+1
    bcs @skip
    sec
    sbc #'A'                ; A-Z は表の添字0-25
    jmp @load

@digit:
    cmp #'0'
    bcc @skip
    cmp #'9'+1
    bcs @skip
    sec
    sbc #'0'
    clc
    adc #26                 ; 0-9 は表の添字26-35

@load:
    tax
    lda morse_code_table,x
    sta morse_code
    and #%00000111
    sta morse_count         ; 符号の要素数(短点・長点の数)

@element:
    asl morse_code          ; 先頭の要素をキャリーへ(1=長点、0=短点)
    dec morse_count
    lda morse_suppress
    bne @tone               ; 抑止中はレジスタへ書かない
    lda #MORSE_TIMER_LO
    sta SND2_LO
    lda #0                  ; タイマ値は255以下のため、上位bitは0
    sta SND2_HI
    lda #MORSE_CTRL
    sta SND2_CTRL
@tone:
    lda #1
    sta morse_sounding
    bcs @dash
    lda #MORSE_UNIT_FRAMES          ; 短点: 単位長1つ分
    sta morse_tick
    rts

@dash:
    lda #(MORSE_UNIT_FRAMES * 3)    ; 長点: 単位長3つ分
    sta morse_tick
    rts

@space:
    lda #(MORSE_UNIT_FRAMES * 4)    ; 文字間3つ分と合わせて単語間7つ分
    sta morse_tick
    rts

@skip:
    jmp @nextChar           ; 対応しない文字は、時間を消費せず読み飛ばす

@finish:
    jsr morse_stop          ; 直前が無音の区間のため、再度の消音は無害
    rts
.endproc

.segment "RODATA"

; 文字とモールス符号の対応表。添字は A-Z が0-25、0-9 が26-35。
; 1byteに符号を詰める: 下位3bitが要素数(1-5)、上位5bitが要素を
; 先頭から並べたもの(bit7が先頭。1=長点、0=短点)。エンジンは
; 左シフトで先頭から1要素ずつ取り出す。内容の検算は
; debug/verify_morse_table.py。
morse_code_table:
    .byte $42, $84, $A4, $83, $01, $24, $C3, $04  ; A B C D E F G H
    .byte $02, $74, $A3, $44, $C2, $82, $E3, $64  ; I J K L M N O P
    .byte $D4, $43, $03, $81, $23, $14, $63, $94  ; Q R S T U V W X
    .byte $B4, $C4                                ; Y Z
    .byte $FD, $7D, $3D, $1D, $0D, $05, $85, $C5  ; 0 1 2 3 4 5 6 7
    .byte $E5, $F5                                ; 8 9
