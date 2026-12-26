; ============================================================
; nmi.s - NMIハンドラ
; 毎フレーム(vblank)ごとに呼ばれる。
;
; NMI/CPU フレーム同期(sync_flags):
;   入場条件は nmiready=1 かつ cpudone=1。満たさない場合は処理落ち扱い。
;   入場後に nmiready を消費し、処理完了時に
;   nmiready=1 / cpuready=1 / cpudone=0 を1命令で一括ストアする。
;   NMIは1フレーム以内に必ず完了する前提(超過は動作保証外)。
;
;   処理落ち時:
;     - lag_count を +1（$FFで頭打ち）。累計しない（正常入場で0へ）
;     - sound / frame_counter は進めない
;     - sync は触らない（CPU側の未完了を維持）
;     - スクロール位置だけは戻す（画面のずれを残さない）
;
;   正常入場後に lag を表示し、直後に lag_count を 0 へ戻す。
;   正常入場時の処理は、OAM転送、処理落ち表示、sound_update、
;   frame_counter、固定スクロールの設定、sync 更新である。
;   固定スクロールの設定は最後のPPU操作として行い、PPUアドレスを
;   進める処理落ち表示の影響を残さない。
; ============================================================

.include "constants.inc"
.include "ram.inc"

.import sound_update
.import noise_update
.import lag_disp_update
.import ppu_scroll_reset
.import vram_queue_flush
.import rogue_flush_hud
.import backdrop_update
.importzp hud_dirty
.importzp vram_queue_count

.export nmi
.export irq

.segment "CODE"

.proc nmi
    pha
    txa
    pha
    tya
    pha

    lda sync_flags
    and #(SYNC_NMIREADY | SYNC_CPUDONE)
    cmp #(SYNC_NMIREADY | SYNC_CPUDONE)
    beq @nmiEnter
    jmp @earlyExit
@nmiEnter:
    lda sync_flags
    and #($FF ^ SYNC_NMIREADY)
    sta sync_flags

    lda #$00
    sta OAMADDR
    lda #>OAM_BUF
    sta OAMDMA

    jsr lag_disp_update
    lda #0
    sta lag_count

    lda vram_queue_count
    beq @noQueue
    jsr vram_queue_flush
    jmp @flushDone
@noQueue:
    lda hud_dirty
    beq @flushDone
    jsr rogue_flush_hud
@flushDone:

    jsr sound_update
    jsr noise_update

    inc frame_counter

    lda #SYNC_FLAGS_NMI_DONE
    sta sync_flags

    jsr backdrop_update
    jsr ppu_scroll_reset       ; 最後のPPU操作としてスクロールを戻す

    pla
    tay
    pla
    tax
    pla
    rti

; ------------------------------------------------------------
; 処理落ち: lag を覚え、スクロール位置だけ戻す。sound / frame_counter / sync は触らない
; ------------------------------------------------------------
@earlyExit:
    lda lag_count
    cmp #$FF
    beq @lagFull
    clc
    adc #1
    sta lag_count
@lagFull:
    jsr ppu_scroll_reset       ; 処理落ち時もスクロール位置だけは戻す(syncは触らない)
    pla
    tay
    pla
    tax
    pla
    rti
.endproc

.proc irq
    rti
.endproc
