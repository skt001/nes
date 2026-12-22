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

.import ppu_rendering_off, ppu_rendering_on, clear_nametable, ppu_write_attr_table
.import ppu_wait_vblank_start, ppu_oam_dma
.import draw_string
.import build_oam
.import sound_play_bgm
.import sample_bgm_desc
.import common_init, common_close
.import state_game_enter, state_game_loop

.export state_title_enter
.export state_title_loop

.segment "RODATA"

str_title1:
    .byte "TRACKER", 0

str_title2:
    .byte "PRESS START", 0

str_title3:
    .byte "KEYBOARD TRACKER", 0

; 画面の色分け(属性テーブル)。パレットは ppu.s の palette_data。
;   タイル行 8-9  題名 TRACKER(BG1)
;   タイル行 12-13 操作案内 PRESS START(BG2)
;   上記以外は白(BG0)
; 左上・右上・左下・右下の順にbit1-0・3-2・5-4・7-6。

title_attr_table:
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行0-3
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行4-7
    .byte $00,$00,$00,$05,$05,$00,$00,$00   ; 行8-11  題名
    .byte $00,$00,$08,$0A,$0A,$02,$00,$00   ; 行12-15 操作案内
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行16-19
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行20-23
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行24-27
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行28-31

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

    lda #<str_title3
    sta ptr0
    lda #>str_title3
    sta ptr0+1
    lda #>(BG_NT_ADDR + 24*32 + 7)
    ldy #<(BG_NT_ADDR + 24*32 + 7)
    jsr draw_string

    lda #<title_attr_table
    sta ptr0
    lda #>title_attr_table
    sta ptr0+1
    jsr ppu_write_attr_table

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
    beq @chkSelect
    lda frame_counter       ; START押下タイミングで乱数を初期化
    jsr state_game_enter
    jsr common_close
    jmp state_game_loop
@chkSelect:
@done:
    jsr common_close
    jmp @frame
.endproc
