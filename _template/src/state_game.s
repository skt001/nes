; ============================================================
; state_game.s - ゲーム状態(サンプル)
; 十字キーでスプライトの文字(@)を動かし、Aで効果音を鳴らす。
; STARTでポーズ状態へ、SELECTでタイトル状態へ遷移する。
;
;   - state_game_enter : 状態変数と座標を初期化し、画面を描き、
;                        build_oamでスプライトをシャドウOAMへ反映する
;   - state_game_redraw: 画面だけを描き直す(座標は初期化しない)
;                        ポーズからの復帰で、重ね書きしたPAUSED表示を消すために使う
;   - state_game_loop  : 更新 → build_oam → 遷移 / common_close
; ============================================================

.include "constants.inc"
.include "ram.inc"

.import ppu_rendering_off, ppu_rendering_on, clear_nametable
.import ppu_wait_vblank_start, ppu_oam_dma
.import draw_string
.import build_oam
.import sound_play_sfx
.import sfx_beep_desc
.import noise_play
.import common_init, common_close
.import state_pause_enter, state_pause_loop
.import state_title_enter, state_title_loop
.import vram_queue_put, vram_queue_clear

.export state_game_enter
.export state_game_loop
.export state_game_redraw

.segment "RODATA"

str_game1:
    .byte "DEMO", 0

str_game2:
    .byte "DPAD MOVE  A BEEP", 0

str_game3:
    .byte "START PAUSE  SEL TITLE", 0

.segment "CODE"

; 画面だけを描く。描画OFFの状態で呼ぶこと( clear_nametable / draw_string の前提)。
; 破壊: A, X, Y
.proc state_game_redraw
    lda #>BG_NT_ADDR
    jsr clear_nametable

    lda #<str_game1
    sta ptr0
    lda #>str_game1
    sta ptr0+1
    lda #>(BG_NT_ADDR + 2*32 + 14)
    ldy #<(BG_NT_ADDR + 2*32 + 14)
    jsr draw_string

    lda #<str_game2
    sta ptr0
    lda #>str_game2
    sta ptr0+1
    lda #>(BG_NT_ADDR + 28*32 + 2)
    ldy #<(BG_NT_ADDR + 28*32 + 2)
    jsr draw_string

    lda #<str_game3
    sta ptr0
    lda #>str_game3
    sta ptr0+1
    lda #>(BG_NT_ADDR + 29*32 + 2)
    ldy #<(BG_NT_ADDR + 29*32 + 2)
    jsr draw_string
    rts
.endproc

; 破壊: A, X, Y
.proc state_game_enter
    lda #STATE_GAME
    sta game_state
    lda #SAMPLE_START_X
    sta sample_x
    lda #SAMPLE_START_Y
    sta sample_y

    jsr ppu_rendering_off
    jsr vram_queue_clear
    jsr state_game_redraw
    ; 遷移中は描画を止めたまま画面を描き替えた。状態を変えた直後に
    ; build_oamでシャドウOAMへスプライトを反映し、次のvblank開始に同期して
    ; OAM転送をしてから描画を再開する。画面の途中で再開すると、走査済みの
    ; 行は空白で残りの行だけが新画面になる部分フレームが出てちらつく。
    ; また転送を省くと、PPU側のOAMは前状態の内容のままで新スプライトが
    ; 1フレーム遅れて現れる(ポーズ復帰と同経路)。
    jsr build_oam
    jsr ppu_wait_vblank_start
    jsr ppu_oam_dma
    jsr ppu_rendering_on
    rts
.endproc

; 破壊: A, X, Y (遷移先のループへ制御を移すため戻らない)
.proc state_game_loop
@frame:
    jsr common_init

    lda pad1_pressed
    and #BTN_START
    beq @chkSelect
    jsr state_pause_enter
    jsr common_close
    jmp state_pause_loop
@chkSelect:
    lda pad1_pressed
    and #BTN_SELECT
    beq @move
    jsr state_title_enter
    jsr common_close
    jmp state_title_loop
@move:
    lda pad1
    and #BTN_UP
    beq @chkDown
    lda sample_y
    cmp #SAMPLE_MIN_Y
    beq @chkDown
    dec sample_y
@chkDown:
    lda pad1
    and #BTN_DOWN
    beq @chkLeft
    lda sample_y
    cmp #SAMPLE_MAX_Y
    beq @chkLeft
    inc sample_y
@chkLeft:
    lda pad1
    and #BTN_LEFT
    beq @chkRight
    lda sample_x
    cmp #SAMPLE_MIN_X
    beq @chkRight
    dec sample_x
@chkRight:
    lda pad1
    and #BTN_RIGHT
    beq @chkA
    lda sample_x
    cmp #SAMPLE_MAX_X
    beq @chkA
    inc sample_x
@chkA:
    lda pad1_pressed
    and #BTN_A
    beq @chkB
    lda #<sfx_beep_desc
    ldy #>sfx_beep_desc
    jsr sound_play_sfx
    lda #NOISE_EXPLODE_SM
    jsr noise_play
@chkB:
    lda pad1_pressed
    and #BTN_B
    beq @scroll
    ; サンプル: 自機の位置の背景タイルへ '*' をキュー経由で書く
    lda sample_y
    lsr a
    lsr a
    lsr a
    sta vram_queue_calc_row
    lda sample_x
    lsr a
    lsr a
    lsr a
    sta vram_queue_calc_col
    lda vram_queue_calc_row
    lsr a
    lsr a
    lsr a
    clc
    adc #>BG_NT_ADDR
    sta vram_queue_put_hi
    lda vram_queue_calc_row
    and #7
    asl a
    asl a
    asl a
    asl a
    asl a
    clc
    adc vram_queue_calc_col
    sta vram_queue_put_lo
    lda #'*'
    sta vram_queue_put_tile
    jsr vram_queue_put
@scroll:
@draw:
    jsr build_oam
    jsr common_close
    jmp @frame
.endproc
