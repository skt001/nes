; ============================================================
; state_title.s - タイトル状態
; 画面を描いてタイトルBGMを始め、STARTでゲーム状態へ遷移する。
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
.import sound_play_bgm
.import title_bgm_desc
.import common_init, common_close
.import state_game_enter, state_game_loop

.export state_title_enter
.export state_title_loop

.segment "RODATA"

str_title1:
    .byte "BLACKJACK", 0

str_title2:
    .byte "PRESS START", 0

.segment "CODE"

; 破壊: A, X, Y
.proc state_title_enter
    lda #STATE_TITLE
    sta game_state

    jsr ppu_rendering_off
    lda #>BG_NT_ADDR
    jsr clear_nametable
    jsr title_bgm_play

    lda #<str_title1
    sta ptr0
    lda #>str_title1
    sta ptr0+1
    lda #>(BG_NT_ADDR + 12*32 + 11)
    ldy #<(BG_NT_ADDR + 12*32 + 11)
    jsr draw_string

    lda #<str_title2
    sta ptr0
    lda #>str_title2
    sta ptr0+1
    lda #>(BG_NT_ADDR + 16*32 + 10)
    ldy #<(BG_NT_ADDR + 16*32 + 10)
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

; タイトルBGMを再生開始する。テンポは記述子が持つ(sound.s参照)。
; 破壊: A, Y
.proc title_bgm_play
    lda #<title_bgm_desc
    ldy #>title_bgm_desc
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
    beq @chkSelect
    lda frame_counter       ; START押下タイミングで乱数を初期化
    jsr rng_init
    jsr state_game_enter
    jsr common_close
    jmp state_game_loop
@chkSelect:
@done:
    jsr common_close
    jmp @frame
.endproc
