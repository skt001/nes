; ============================================================
; main.s - 起動処理とメインループへの入口
; 初期化の後、タイトル状態のループ(state_title.s)へ制御を移す。
; 以降のフレーム処理は、ステートごとのループ(state_*.s)が持つ。
; ステート遷移は、遷移先の初期化(state_*_enter)の後に、遷移先の
; ループへ制御を移すことで行う。フレーム同期の手順は frame.s。
; ============================================================

.include "constants.inc"
.include "ram.inc"

.import load_palettes
.import build_oam
.import sound_init
.import rng_init
.import state_title_enter, state_title_loop

.export main

.segment "CODE"

; 破壊: A, X, Y (ステートのループへ制御を移すため戻らない)
.proc main
    jsr load_palettes
    jsr sound_init
    lda frame_counter
    jsr rng_init

    lda #STATE_TITLE
    sta game_state

    jsr build_oam          ; PPUMASK有効化前にOAMを全非表示にしておく

    ; 同期フラグ初期化: nmiready=1, cpuready=0, cpudone=1
    ; 初回NMIのみ入場を許可し、CPU側は初回NMI完了まで待機する
    lda #SYNC_FLAGS_INIT
    sta sync_flags

    lda #PPUCTRL_NMI_ON
    sta PPUCTRL             ; NMI生成を有効化

    jsr state_title_enter   ; タイトル文字列を書き、描画を有効化する

    jmp state_title_loop
.endproc
