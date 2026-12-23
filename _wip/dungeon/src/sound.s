; ============================================================
; sound.s - サウンドエンジンの窓口(親)
;
; 実際に音を出すエンジンは3つあり、それぞれ別のファイルが持つ。3つは、
; 書き込み先と名前だけが異なる同じ実装で、同じ譜面を同じように解釈する。
;   snd_1ch.s : BGM 1ch(Pulse1)
;   snd_2ch.s : BGM 2ch(Pulse2)
;   sfx.s     : 効果音(Pulse2を借りて鳴らす)
; このファイルは、外部(nmi.s・各state)に対する唯一の窓口で、3つの
; エンジンを毎フレーム更新し、Pulse2をBGM 2chとSFXのどちらが鳴らすかを
; 決める。3つのエンジンは互いを知らない。
;
; 譜面の書式(データ規約)はconstants.inc、仕様はdoc/SCORE_SPEC.txt。
;
; 再生は「記述子」で渡す。タイトル・テンポ・譜面を1組にしておくことで、
; 呼び出し側がテンポ(*_note_ticks)を書き忘れて前回の値で鳴る事故をなくす。
; 記述子の形式は次のとおりで、bgm_data.s / sfx_data.s に置く。
;
;   BGM記述子(8byte):
;     +0 .word タイトル文字列(0終端)
;     +2 .byte 1chテンポ(1音あたりのフレーム数)
;     +3 .word 1ch譜面
;     +5 .byte 2chテンポ
;     +6 .word 2ch譜面
;   SFX記述子(6byte):
;     +0 .word タイトル文字列(0終端)
;     +2 .byte テンポ
;     +3 .byte 優先度(大きいほど強い)
;     +4 .word 譜面
;
; タイトルは bgm_title_ptr / sfx_title_ptr に保持され、表示や
; 表示に使える。SFXは再生中の優先度より弱い要求を
; 捨てる(同等以上なら頭から鳴らし直す)。SFXの再生中はBGM 2chの発音を
; 抑止する(譜面は進め続けるため、SFXが終わると次の音符から再開する)。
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

    ; 最初のsound_update呼び出しより前に、全エンジンを停止状態(消音)に
    ; しておく(RESET直後のAPUレジスタの初期値は不定という前提のため)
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
;   移調(bgm_transpose)は0に戻す。移調したい呼び出し側は再生後に設定する。
; 破壊: A, Y
; ------------------------------------------------------------
.proc sound_play_bgm
    sta sound_desc_ptr
    sty sound_desc_ptr+1
    lda #0
    sta bgm_transpose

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
; sound_update - 毎vblank、nmi.sから直接呼ばれる(main loopの遅延に
; 左右されず音声の刻みを維持するため)
;   先にSFXを更新してPulse2を使っているかを確定させ、その結果でBGM 2chの
;   発音を抑止/解除してから、BGMの2チャンネルを更新する。
;   NMI/CPUフレーム同期により、CPU側のsound_play_*との排他は
;   同期機構が保証するため、ここでは追加の排他処理を持たない。
; ------------------------------------------------------------
; 破壊: A, X, Y
.proc sound_update
    jsr sfx_update
    lda sfx_active          ; 0以外=SFXがPulse2を使っている
    jsr snd2ch_set_suppress
    jsr snd1ch_update
    jsr snd2ch_update
    ; SFXが終わっていたら優先度を戻し、次の要求を妨げない
    lda sfx_active
    bne @done
    lda #0
    sta sfx_priority
@done:
    rts
.endproc
