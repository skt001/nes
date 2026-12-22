; ============================================================
; nmi.s - NMIハンドラ
; 毎フレーム(vblank)ごとに呼ばれる。
;   正常入場時: OAM転送 → 画面フラッシュ → (STATE_GAME時) スクロール行・HUD・ボスバー →
;               lag表示 → sound_update / noise_update → frame_counter →
;               ppu_scroll_reset → sync更新
;   処理落ち時: lag_count++ → ppu_scroll_reset (syncは触らない)
; ============================================================

.include "constants.inc"
.include "ram.inc"

.import sound_update
.import noise_update
.import lag_disp_update
.import ppu_scroll_reset
.import ppu_set_bg_color
.import scroll_flush_row_vblank
.import hud_update_vblank
.import hud_boss_bar_vblank
.import config_update_vblank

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

    ; 画面フラッシュ (ボム・ボス撃破)
    lda flash_timer
    beq @noFlash
    dec flash_timer
    lda flash_timer
    and #1
    beq @flashDark
    lda #$06                ; ドラマチックな深紅フラッシュ(文字・弾の視認性を維持)
    jmp @setBg
@flashDark:
    lda #$0F                ; 通常黒
@setBg:
    jsr ppu_set_bg_color
@noFlash:

    ; ゲーム画面 / コンフィグ画面のVBlank部分更新
    lda game_state
    cmp #STATE_GAME
    beq @gameVram
    cmp #STATE_CONFIG
    bne @skipGameVram
    jsr config_update_vblank
    jmp @skipGameVram
@gameVram:
    jsr scroll_flush_row_vblank
    jsr hud_update_vblank
    jsr hud_boss_bar_vblank
@skipGameVram:

    jsr lag_disp_update
    lda #0
    sta lag_count

    jsr sound_update
    jsr noise_update

    inc frame_counter

    jsr ppu_scroll_reset       ; 最後のPPU操作としてスクロールを戻す
    lda #SYNC_FLAGS_NMI_DONE
    sta sync_flags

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
