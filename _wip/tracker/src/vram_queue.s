; ============================================================
; vram_queue.s - VRAM転送キュー。不要ならこのファイルと呼び出しを消す。
;
; ゲーム側(CPU)はタイル書き込みをキューへ積むだけにし、実際の
; PPUDATA書き込みはNMIがvblank中に行う。変わった分だけを転送する
; dirty方式の一般形である。
;   vram_queue_put   : 1タイル分を積む(満杯なら捨ててA=0を返す)
;   vram_queue_flush : NMIから呼ぶ。積まれた分を全て書いて空にする
;   vram_queue_clear : 積まれた分を捨てる(状態遷移時など)
; 上限は config.inc の VRAM_QUEUE_MAX。1フレームで書ける量には
; vblank時間の制約があるため、上限は小さく保つこと。
; ============================================================

.include "constants.inc"
.include "ram.inc"

.export vram_queue_put
.export vram_queue_flush
.export vram_queue_clear

.segment "CODE"

; 破壊: A
.proc vram_queue_clear
    lda #0
    sta vram_queue_count
    rts
.endproc

; ------------------------------------------------------------
; vram_queue_put
;   in:  vram_queue_put_hi / vram_queue_put_lo = PPUアドレス
;        vram_queue_put_tile = 書くタイル
;   out: A = 1(積んだ) / 0(満杯で捨てた)
; 破壊: A, X
; ------------------------------------------------------------
.proc vram_queue_put
    ldx vram_queue_count
    cpx #VRAM_QUEUE_MAX
    bcs @full
    lda vram_queue_put_hi
    sta vram_queue_hi,x
    lda vram_queue_put_lo
    sta vram_queue_lo,x
    lda vram_queue_put_tile
    sta vram_queue_tile,x
    inc vram_queue_count
    lda #1
    rts
@full:
    lda #0
    rts
.endproc

; ------------------------------------------------------------
; vram_queue_flush - NMI(vblank中)から呼ぶ
; ラッチのリセットは最初の一回だけ。添字はXで回す
; 破壊: A, X
; ------------------------------------------------------------
.proc vram_queue_flush
    lda PPUSTATUS
    ldx #0
@loop:
    cpx vram_queue_count
    bcs @done
    lda vram_queue_hi,x
    sta PPUADDR
    lda vram_queue_lo,x
    sta PPUADDR
    lda vram_queue_tile,x
    sta PPUDATA
    inx
    jmp @loop
@done:
    lda #0
    sta vram_queue_count
    rts
.endproc
