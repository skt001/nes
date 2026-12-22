; ============================================================
; scroll.s - 縦スクロール背景エンジン ($2400) + Sprite 0 分割
;
; 方式:
;   - NMI末尾で固定HUD ($2000, scroll=0,0) を設定して復帰
;   - 可視フレーム中、scroll_split_wait で走査線14の Sprite 0 Hit を待ち、
;     Loopy 4書き込み ($2006/$2005/$2005/$2006) で $2400 / Y=scroll_y に切替
;   - プレイフィールド高224px < ネームテーブル高240px の2行余白を使い、
;     8pxスクロールごとに非表示行1行(32タイル+属性8byte)をVBlank転送する
; ============================================================

.include "constants.inc"
.include "ram.inc"

.import rng_next

.export scroll_init_playfield
.export scroll_update_cpu
.export scroll_flush_row_vblank
.export scroll_split_wait

.segment "RODATA"
star_chars:
    .byte '.', '.', '.', '.', ',', ' ', ' ', '+'
attr_row_hi_tbl:
    .byte $27, $27, $27, $27, $27, $27, $27, $27
attr_row_lo_tbl:
    .byte $C0, $C8, $D0, $D8, $E0, $E8, $F0, $F8

.segment "CODE"

; ------------------------------------------------------------
; build_row_data - 現在の stage_num に応じて scroll_row_tiles(32) /
;                  scroll_row_attrs(8) を生成する
;   in: A = 対象行番号(0..29)
;   破壊: A, X, Y
; ------------------------------------------------------------
.proc build_row_data
    sta scroll_row_num                ; 行番号(0..29)

    ; まず空白で埋める
    lda #' '
    ldx #31
@clr:
    sta scroll_row_tiles,x
    dex
    bpl @clr

    lda stage_num
    beq @stage0
    cmp #1
    beq @stage1
    jmp @stage2

; ---- Stage 0: STARFIELD ----
@stage0:
    ; 属性: 全体を落ち着いた深い青(BG1)にし、明るいスプライト/HUDを際立たせる
    ldx #7
    lda #$55
@s0attr:
    sta scroll_row_attrs,x
    dex
    bpl @s0attr

@s0stars:
    ; 1行に1個の控えめな星(時々2個)で敵弾の視認性を確保
    jsr rng_next
    and #$1F
    tax
    jsr rng_next
    and #$07
    tay
    lda star_chars,y
    sta scroll_row_tiles,x

    jsr rng_next
    and #$03
    bne @s0done
    jsr rng_next
    and #$1F
    tax
    lda #'.'
    sta scroll_row_tiles,x
@s0done:
    rts

; ---- Stage 1: ASTEROID BELT ----
@stage1:
    ; 属性: 左右端(byte0/7)=BG3(オレンジ $FF), 内側=BG1(青 $55)
    lda #$FF
    sta scroll_row_attrs+0
    sta scroll_row_attrs+7
    lda #$55
    ldx #6
@s1attr:
    sta scroll_row_attrs,x
    dex
    bne @s1attr

    ; 左右の岩礁壁 (波打つ幅 1..3)
    lda scroll_row_num
    and #3
    tax                     ; 0..3
    ; 左壁: col 0..scroll_wall_width
    stx scroll_wall_width
    cpx #3
    bne @s1wOk
    lda #1
    sta scroll_wall_width
@s1wOk:
    ldx #0
@s1left:
    lda #'#'
    cpx scroll_wall_width
    bne @s1lput
    lda #':'
@s1lput:
    sta scroll_row_tiles,x
    inx
    cpx scroll_wall_width
    bcc @s1left
    beq @s1left

    ; 右壁: col (31-scroll_wall_width)..31
    lda #31
    sec
    sbc scroll_wall_width
    tax
@s1right:
    lda #'#'
    cpx #31
    beq @s1rput
    lda #':'
@s1rput:
    sta scroll_row_tiles,x
    inx
    cpx #32
    bne @s1right

    ; 内側に小石・星を2個
    lda #2
    sta scroll_gen_count
@s1mid:
    jsr rng_next
    and #$17                ; 0..23
    clc
    adc #4                  ; 4..27
    tax
    jsr rng_next
    and #$07
    bne @s1dot
    lda #'o'
    jmp @s1mput
@s1dot:
    lda #'.'
@s1mput:
    sta scroll_row_tiles,x
    dec scroll_gen_count
    bne @s1mid
    rts

; ---- Stage 2: ORBITAL CITADEL ----
@stage2:
    ; 属性: 左右端(byte0/7)=BG2(シアン $AA), 内側=BG1(青 $55)
    lda #$AA
    sta scroll_row_attrs+0
    sta scroll_row_attrs+7
    lda #$55
    ldx #6
@s2attr:
    sta scroll_row_attrs,x
    dex
    bne @s2attr

    ; 左右の金属レール
    lda scroll_row_num
    and #3
    bne @s2rail
    lda #'+'
    sta scroll_row_tiles+1
    sta scroll_row_tiles+30
    lda #'='
    sta scroll_row_tiles+0
    sta scroll_row_tiles+2
    sta scroll_row_tiles+29
    sta scroll_row_tiles+31
    ; デッキ横梁
    lda #'-'
    ldx #6
@s2beam:
    sta scroll_row_tiles,x
    inx
    cpx #26
    bne @s2beam
    rts

@s2rail:
    lda #'|'
    sta scroll_row_tiles+0
    sta scroll_row_tiles+2
    sta scroll_row_tiles+29
    sta scroll_row_tiles+31
    ; 内側の点滅灯
    jsr rng_next
    and #$0F
    clc
    adc #8
    tax
    lda #'.'
    sta scroll_row_tiles,x
    rts
.endproc

; ------------------------------------------------------------
; write_row_to_ppu - scroll_row_tiles(32) と属性8byteを $2400 に書き込む
;   in: A = 対象行番号(0..29)
;   前提: 描画OFF または VBlank中
; ------------------------------------------------------------
; 破壊: A, X
.proc write_row_to_ppu
    sta scroll_row_num
    ; PPUADDR = $2400 + row * 32
    ; lo = (row << 5) & $FF, hi = $24 + (row >> 3)
    lda scroll_row_num
    lsr a
    lsr a
    lsr a
    clc
    adc #>PLAY_NT_ADDR
    sta scroll_addr_hi                ; hi
    lda scroll_row_num
    asl a
    asl a
    asl a
    asl a
    asl a
    sta scroll_addr_lo                ; lo

    lda PPUSTATUS
    lda scroll_addr_hi
    sta PPUADDR
    lda scroll_addr_lo
    sta PPUADDR

    ldx #0
@tiles:
    lda scroll_row_tiles,x
    sta PPUDATA
    inx
    cpx #32
    bne @tiles

    ; 属性行書き込み: row >> 2 (0..7)
    lda scroll_row_num
    lsr a
    lsr a
    tax
    lda PPUSTATUS
    lda attr_row_hi_tbl,x
    sta PPUADDR
    lda attr_row_lo_tbl,x
    sta PPUADDR
    ldx #0
@attrs:
    lda scroll_row_attrs,x
    sta PPUDATA
    inx
    cpx #8
    bne @attrs
    rts
.endproc

; ------------------------------------------------------------
; scroll_init_playfield - 描画OFF中に $2400 全30行を現在ステージ背景で初期化
; ------------------------------------------------------------
; 破壊: A, X, Y
.proc scroll_init_playfield
    lda #0
    sta scroll_y
    sta scroll_sub
    sta scroll_row_pending
    sta scroll_row_target
    lda #1
    sta scroll_speed

    lda #0
    sta scroll_init_row
@rowLoop:
    lda scroll_init_row
    jsr build_row_data
    lda scroll_init_row
    jsr write_row_to_ppu
    inc scroll_init_row
    lda scroll_init_row
    cmp #30
    bne @rowLoop
    rts
.endproc

; ------------------------------------------------------------
; scroll_update_cpu - 毎フレームCPU側でスクロールを進め、
;                     8px境界を跨いだら非表示行を生成して転送予約する
; ------------------------------------------------------------
; 破壊: A, X, Y
.proc scroll_update_cpu
    lda scroll_y
    lsr a
    lsr a
    lsr a
    sta scroll_prev_coarse_y                ; 更新前の coarse_y (0..29)

    ; scroll_y -= scroll_speed (mod 240)
    lda scroll_y
    sec
    sbc scroll_speed
    bcs @noWrap
    clc
    adc #240
@noWrap:
    sta scroll_y

    ; 新しい coarse_y を確認
    lsr a
    lsr a
    lsr a
    cmp scroll_prev_coarse_y
    beq @done               ; 同じ8px行の中

    ; 境界を跨いだ: 1つ上(非表示領域)の行を更新する
    sec
    sbc #1
    bcs @rowOk
    lda #29
@rowOk:
    sta scroll_row_target
    jsr build_row_data
    lda #$80
    sta scroll_row_pending
@done:
    rts
.endproc

; ------------------------------------------------------------
; scroll_flush_row_vblank - NMIから呼ぶ。予約があれば1行分を転送
; ------------------------------------------------------------
; 破壊: A, X
.proc scroll_flush_row_vblank
    lda scroll_row_pending
    beq @done
    lda #0
    sta scroll_row_pending
    lda scroll_row_target
    jsr write_row_to_ppu
@done:
    rts
.endproc

; ------------------------------------------------------------
; scroll_split_wait - Sprite 0 Hit を待って $2400 / Y=scroll_y に切替
;   STATE_GAME および STATE_PAUSE のフレーム先頭で呼ぶ。
;   ※実機・Mesen・FCEUX・nes_sim 準拠の Loopy 4書き込みシーケンス:
;       $2006 = $04 (NT=$2400)
;       $2005 = scroll_y
;       $2005 = $00 (X=0)
;       $2006 = (scroll_y & $F8) << 2
; ------------------------------------------------------------
; 破壊: A, X
.proc scroll_split_wait
    ; 前のフレームの Sprite 0 flag が残っていれば消えるまで待つ
@waitClear:
    bit PPUSTATUS
    bvs @waitClear

    ; 走査線14の Sprite 0 Hit を待つ
@waitHit:
    bit PPUSTATUS
    bvc @waitHit

    ; 短いHBlank待機
    ldx #8
@pad:
    dex
    bne @pad

    ; Loopy 4-write split (bit PPUSTATUS で w=0 済み)
    lda #$04                ; NT=1 ($2400)
    sta PPUADDR
    lda scroll_y            ; Y scroll (fine_y + coarse_y high)
    sta PPUSCROLL
    lda #$00                ; X scroll = 0
    sta PPUSCROLL
    lda scroll_y
    and #$F8
    asl a
    asl a                   ; (coarse_y low 3bit) << 5
    sta PPUADDR
    rts
.endproc
