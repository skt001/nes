; ============================================================
; ppu.s - PPU初期化・補助処理 (4+4カラーパレット対応)
; ============================================================

.include "constants.inc"
.include "ram.inc"

.export load_palettes
.export ppu_rendering_off
.export ppu_rendering_on
.export ppu_scroll_reset
.export ppu_wait_vblank_start
.export ppu_oam_dma
.export clear_nametable
.export ppu_set_bg_color

.segment "RODATA"
    ; ascii.chr は画素値3を使うため、各パレットのエントリ0(背景)と
    ; エントリ3(前景色)が使われる。エントリ1・2も同色で埋めてある
    ; (chr再生成品でも安全にするため)。
palette_data:
    ; 背景パレット4組
    .byte $0F,$30,$30,$30   ; BG0: 白(HUD文字・タイトル・明るい星)
    .byte $0F,$11,$11,$11   ; BG1: 濃い青(背景の遠い星・宇宙の奥行き)
    .byte $0F,$2C,$2C,$2C   ; BG2: シアン(HUD区切り・要塞レール・アクセント文字)
    .byte $0F,$27,$27,$27   ; BG3: オレンジ(小惑星壁・警告表示)
    ; スプライトパレット4組
    .byte $0F,$3C,$3C,$3C   ; SPR0: アイスシアン(自機・Sprite0)
    .byte $0F,$28,$28,$28   ; SPR1: イエロー(自機弾・爆発・パワー・ヒットフラッシュ)
    .byte $0F,$16,$16,$16   ; SPR2: レッド(敵・敵弾)
    .byte $0F,$2A,$2A,$2A   ; SPR3: ネオングリーン(ボム/1UP・ボス装飾)

.segment "CODE"

; 破壊: A, X
.proc load_palettes
    lda PPUSTATUS
    lda #$3F
    sta PPUADDR
    lda #$00
    sta PPUADDR

    ldx #0
@loop:
    lda palette_data,x
    sta PPUDATA
    inx
    cpx #32
    bne @loop
    rts
.endproc

; 背景色($3F00)だけを変更する(ボム・ボス撃破の画面フラッシュ用)。vblank中に呼ぶこと。
; in: A = NES色番号
; 破壊: A
.proc ppu_set_bg_color
    sta ppu_bg_color_value
    lda PPUSTATUS
    lda #$3F
    sta PPUADDR
    lda #$00
    sta PPUADDR
    lda ppu_bg_color_value
    sta PPUDATA
    rts
.endproc

; 固定スクロール(0,0)へ戻す。
; 破壊: A
.proc ppu_scroll_reset
    lda PPUSTATUS
    lda #PPUCTRL_BG_PAGE
    sta PPUCTRL
    lda #$00
    sta PPUSCROLL
    sta PPUSCROLL
    rts
.endproc

; 破壊: A
.proc ppu_rendering_off
    lda #$00
    sta PPUMASK
    lda #PPUCTRL_NMI_OFF
    sta PPUCTRL
    rts
.endproc

; 破壊: A
.proc ppu_rendering_on
    lda sync_flags
    ora #SYNC_NMIREADY
    sta sync_flags
    jsr ppu_scroll_reset
    lda #%00011110
    sta PPUMASK
    rts
.endproc

; 破壊: なし
.proc ppu_wait_vblank_start
@wait1:
    bit PPUSTATUS
    bpl @wait1
@wait2:
    bit PPUSTATUS
    bpl @wait2
    rts
.endproc

; 破壊: A
.proc ppu_oam_dma
    lda #$00
    sta OAMADDR
    lda #>OAM_BUF
    sta OAMDMA
    rts
.endproc

; in: A = 対象ページの上位byte($20 / $24)
; 破壊: A, X, Y
.proc clear_nametable
    sta clear_nametable_page
    lda PPUSTATUS
    lda clear_nametable_page
    sta PPUADDR
    lda #$00
    sta PPUADDR

    lda #TILE_BLANK
    ldy #3
@tileOuter:
    ldx #0
@tileInner:
    sta PPUDATA
    inx
    bne @tileInner
    dey
    bne @tileOuter
    ldx #192
@tileRest:
    sta PPUDATA
    dex
    bne @tileRest

    lda #$00
    ldx #64
@attr:
    sta PPUDATA
    dex
    bne @attr
    rts
.endproc
