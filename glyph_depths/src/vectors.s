; ============================================================
; vectors.s - 割り込みベクタ ($FFFA-$FFFF)
; ============================================================

.import nmi
.import reset
.import irq

.segment "VECTORS"
    .addr nmi      ; $FFFA/$FFFB - NMI
    .addr reset    ; $FFFC/$FFFD - RESET
    .addr irq      ; $FFFE/$FFFF - IRQ/BRK
