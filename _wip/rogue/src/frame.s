; ============================================================
; frame.s - フレーム共通処理
; 各ステートのループ(state_*.s)が、毎フレームの前後で呼ぶ。
; NMI/CPU フレーム同期(sync_flags)のCPU側の手順をここに持つ。
;   common_init : CPU入場条件(cpuready=1 かつ cpudone=0)が揃うまで
;                 再評価を続け(揃わない間は処理落ち扱い)、入場したら
;                 cpuready を消費して、コントローラ入力を取得する。
;   common_close: 処理完了(cpudone=1)を立てる。
; NMI発生時は中断され、NMI終了後に中断地点から再開する
; (入場条件は入場時の一度限りの評価)。
; ============================================================

.include "constants.inc"
.include "ram.inc"

.import read_controller

.export common_init
.export common_close

.segment "CODE"

; 破壊: A, X (read_controller呼び出し分を含む)
.proc common_init
@wait:
    lda sync_flags
    and #(SYNC_CPUREADY | SYNC_CPUDONE)
    cmp #SYNC_CPUREADY
    bne @wait               ; 条件不成立 → 条件が揃うまで再評価する

    ; 入場したので cpuready を消費
    lda sync_flags
    and #($FF ^ SYNC_CPUREADY)
    sta sync_flags

    jsr read_controller
    rts
.endproc

; 破壊: A
.proc common_close
    lda sync_flags
    ora #SYNC_CPUDONE
    sta sync_flags
    rts
.endproc
