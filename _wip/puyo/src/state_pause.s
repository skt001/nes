; ============================================================
; state_pause.s - ポーズ状態(サンプル)
;
; ゲーム状態中にSTARTが押されると(state_game.sのループ参照)、
; state_pause_enterによりこの状態へ入る。ゲーム内容の更新は一切
; 呼ばれなくなるため、スプライトの座標は遷移した瞬間の状態で凍結される。
; BGMはsound_updateが毎フレーム進むため、ポーズ中も鳴り続ける。
;
; 描画は現在の背景画面へPAUSEDの文字を重ね書きする。解除時は
; state_game_redrawで画面を描き直して重ね書きを消し、座標は保ったまま
; ゲームのループへ戻る(build_oamでスプライトを復元する)。
; ============================================================

.include "constants.inc"
.include "ram.inc"

.import ppu_rendering_off, ppu_rendering_on
.import ppu_wait_vblank_start, ppu_oam_dma
.import draw_string
.import build_oam
.import common_init, common_close
.import state_game_redraw, state_game_loop

.export state_pause_enter
.export state_pause_loop

.segment "RODATA"

str_pause1:
    .byte "PAUSED", 0

str_pause2:
    .byte "PRESS START", 0

.segment "CODE"

; 破壊: A, X, Y
.proc state_pause_enter
    lda #STATE_PAUSE
    sta game_state

    jsr ppu_rendering_off

    lda #<str_pause1
    sta ptr0
    lda #>str_pause1
    sta ptr0+1
    lda #>(BG_NT_ADDR + 14*32 + 13)
    ldy #<(BG_NT_ADDR + 14*32 + 13)
    jsr draw_string

    lda #<str_pause2
    sta ptr0
    lda #>str_pause2
    sta ptr0+1
    lda #>(BG_NT_ADDR + 16*32 + 10)
    ldy #<(BG_NT_ADDR + 16*32 + 10)
    jsr draw_string

    ; 遷移中は描画を止めたまま文字を重ね書きした。build_oamでシャドウOAMを
    ; 全非表示へ反映し、次のvblank開始に同期してOAM転送をしてから描画を
    ; 再開する(画面の途中で再開すると部分フレームが出てちらつく)。
    jsr build_oam
    jsr ppu_wait_vblank_start
    jsr ppu_oam_dma
    jsr ppu_rendering_on
    rts
.endproc

; 破壊: A, X, Y (ゲームのループへ制御を移すため戻らない)
.proc state_pause_loop
@frame:
    jsr common_init

    lda pad1_pressed
    and #BTN_START
    beq @done
    lda #STATE_GAME
    sta game_state
    jsr ppu_rendering_off
    jsr state_game_redraw    ; PAUSEDの重ね書きを描き直して消す(座標は保つ)
    ; 描画を止めたまま描き直した。build_oamでスプライトをシャドウOAMへ
    ; 復元し、次のvblank開始に同期してOAM転送をしてから描画を再開する
    ; (画面の途中で再開すると部分フレームが出てちらつく)。
    jsr build_oam
    jsr ppu_wait_vblank_start
    jsr ppu_oam_dma
    jsr ppu_rendering_on
    jsr common_close
    jmp state_game_loop
@done:
    jsr common_close
    jmp @frame
.endproc
