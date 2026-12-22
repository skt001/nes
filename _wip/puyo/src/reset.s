; ============================================================
; reset.s - RESETハンドラ(初期化処理)
; NESハードウェアの定石通りの初期化手順:
;   1. 割り込み禁止・BCDモード解除・APU/DMC割り込み無効化
;   2. スタック初期化
;   3. PPUの1回目のvblank待ち
;   4. 内部RAM($0000-$07FF)を全クリア
;   5. PPUの2回目のvblank待ち(PPUのウォームアップ完了)
;   6. main へジャンプ
; ============================================================

.include "constants.inc"

.import main
.export reset

.segment "CODE"

.proc reset
    sei
    cld
    ldx #$40
    stx JOYPAD2         ; APUのフレームIRQを無効化

    ldx #$FF
    txs                 ; スタックポインタ初期化
    inx                 ; X = 0

    stx PPUCTRL         ; NMI無効化
    stx PPUMASK         ; 描画無効化
    stx $4010           ; DMC IRQ無効化

vwait1:
    bit PPUSTATUS
    bpl vwait1          ; 1回目のvblankを待つ

    txa                 ; A = 0
clear_ram:
    sta $0000,x
    sta $0100,x
    sta $0200,x
    sta $0300,x
    sta $0400,x
    sta $0500,x
    sta $0600,x
    sta $0700,x
    inx
    bne clear_ram       ; $0000-$07FF を全て0クリア

vwait2:
    bit PPUSTATUS
    bpl vwait2          ; 2回目のvblankを待つ(PPU安定化待ち)

    jmp main
.endproc
