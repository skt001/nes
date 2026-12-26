; ============================================================
; text.s - ネームテーブルへの文字列描画
;
; draw_string:
;   入力: A = 書き込み先PPUアドレス上位byte, Y = 下位byte
;         ptr0/ptr0+1 = 描画したいASCII文字列(0終端)へのポインタ
;   前提: 呼び出し時点でPPUMASKが描画OFF、またはvblank中であること
;         (このプロジェクトでは ppu_rendering_off でOFFにしてから呼ぶ)
;
;   タイル番号 = ASCIIコードそのものという規約(詳細はchars.s参照)
;   により、文字コードをそのままPPUDATAへ書く。変換テーブルは持たない。
;
; DRAW_STR label, row, col:
;   行・列を指定して文字列を描くマクロ。アドレスはコンパイル時式で
;   求めるため、RAMも追加コードも使わない。labelは0終端文字列の
;   ラベル、rowは0〜29、colは0〜31。前提と破壊はdraw_stringと同じ。
;   使用側で .include "text.inc" してから使う。
; ============================================================

.include "constants.inc"
.include "ram.inc"

.export draw_string

.segment "CODE"

; 破壊: A, Y
.proc draw_string
    sta draw_string_addr_hi   ; 上位byteを退避(次のPPUSTATUS読み出しでAが潰れるため)
    lda PPUSTATUS        ; アドレスラッチをリセット
    lda draw_string_addr_hi
    sta PPUADDR
    tya
    sta PPUADDR

    ldy #0
@loop:
    lda (ptr0),y
    beq @done
    sta PPUDATA
    iny
    bne @loop
@done:
    rts
.endproc
