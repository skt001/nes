; ============================================================
; state_title.s - タイトル状態(サンプル)
; 画面を描いてサンプルBGMを始め、STARTでゲーム状態へ遷移する。
;
; 状態の作り方は、すべての状態で同じである。
;   - state_title_enter: 状態変数を立て、画面を描き、BGMを始め、
;                        build_oamでシャドウOAMを全非表示へ反映する
;   - state_title_loop : 毎フレーム common_init → 更新 →
;                        遷移(遷移先のenter → common_close → 遷移先のloopへjmp)
;                        / common_close → 先頭へ戻る、を繰り返す
; ループは戻らない。遷移は末尾の jmp で行う。
; ============================================================

.include "constants.inc"
.include "ram.inc"

.import ppu_rendering_off, ppu_rendering_on, clear_nametable
.import ppu_wait_vblank_start, ppu_oam_dma
.import rng_init
.import draw_string
.import build_oam
.import sound_play_bgm, sound_play_dtmf, sound_play_morse
.import sample_bgm_desc, dtmf_sample_desc, morse_sample_desc
.import common_init, common_close
.import state_game_enter, state_game_loop

.export state_title_enter
.export state_title_loop

.segment "RODATA"

str_title1:
    .byte "TEMPLATE", 0

str_title2:
    .byte "PRESS START", 0

str_title3:
    .byte "ASCII CHR TEMPLATE", 0

str_title4:
    .byte "A DTMF  B MORSE", 0

.segment "CODE"

; 破壊: A, X, Y
.proc state_title_enter
    lda #STATE_TITLE
    sta game_state

    jsr ppu_rendering_off
    lda #>BG_NT_ADDR
    jsr clear_nametable
    jsr sample_bgm_play

    lda #<str_title1
    sta ptr0
    lda #>str_title1
    sta ptr0+1
    lda #>(BG_NT_ADDR + 8*32 + 12)
    ldy #<(BG_NT_ADDR + 8*32 + 12)
    jsr draw_string

    lda #<str_title2
    sta ptr0
    lda #>str_title2
    sta ptr0+1
    lda #>(BG_NT_ADDR + 12*32 + 10)
    ldy #<(BG_NT_ADDR + 12*32 + 10)
    jsr draw_string

    lda #<str_title4
    sta ptr0
    lda #>str_title4
    sta ptr0+1
    lda #>(BG_NT_ADDR + 14*32 + 8)
    ldy #<(BG_NT_ADDR + 14*32 + 8)
    jsr draw_string

    lda #<str_title3
    sta ptr0
    lda #>str_title3
    sta ptr0+1
    lda #>(BG_NT_ADDR + 24*32 + 7)
    ldy #<(BG_NT_ADDR + 24*32 + 7)
    jsr draw_string

    ; 遷移中は描画を止めたまま画面を描き替えた。状態を変えた直後に
    ; build_oamでシャドウOAMを全非表示へ反映し、次のvblank開始に同期して
    ; OAM転送をしてから描画を再開する。画面の途中で再開すると、走査済みの
    ; 行は空白で残りの行だけが新画面になる部分フレームが出てちらつく。
    ; また転送を省くと、PPU側のOAMに前状態のスプライトが次回NMIまで残る
    ; (state_game_enterと同経路)。
    jsr build_oam
    jsr ppu_wait_vblank_start
    jsr ppu_oam_dma
    jsr ppu_rendering_on
    rts
.endproc

; サンプルBGMを再生開始する。テンポは記述子が持つ(sound.s参照)。
; 破壊: A, Y
.proc sample_bgm_play
    lda #<sample_bgm_desc
    ldy #>sample_bgm_desc
    jsr sound_play_bgm
    rts
.endproc

; 破壊: A, X, Y (遷移先のループへ制御を移すため戻らない)
.proc state_title_loop
@frame:
    jsr common_init
    jsr build_oam

    lda pad1_pressed
    and #BTN_START
    beq @chkA
    lda frame_counter       ; START押下タイミングで乱数を初期化
    jsr rng_init
    jsr state_game_enter
    jsr common_close
    jmp state_game_loop
@chkA:
    lda pad1_pressed
    and #BTN_A
    beq @chkB
    lda #<dtmf_sample_desc
    ldy #>dtmf_sample_desc
    jsr sound_play_dtmf
    jmp @done
@chkB:
    lda pad1_pressed
    and #BTN_B
    beq @done
    lda #<morse_sample_desc
    ldy #>morse_sample_desc
    jsr sound_play_morse
@done:
    jsr common_close
    jmp @frame
.endproc
