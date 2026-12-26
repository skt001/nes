; ============================================================
; ppu.s - PPU初期化・補助処理
;
;   - load_palettes: パレット全32byteを書き込む
;   - ppu_rendering_off / ppu_rendering_on: 描画とNMI生成の切り替え
;   - ppu_scroll_reset: 固定スクロール(0,0)とアドレスラッチを戻す
;   - ppu_wait_vblank_start: 次のvblank開始へ同期する
;   - ppu_oam_dma: シャドウOAMをPPUのOAMへ転送する
;   - clear_nametable: ネームテーブル1ページを空白で埋める
;   - ppu_write_attr_table: 属性テーブル64byteを書き込む
;
; 背景は $2000 側1ページを固定スクロール(0,0)で使う。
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
.export ppu_write_attr_table

.segment "RODATA"
    ; 全パレットを黒+白×3に統一。同梱 ascii.chr の印字可能ASCII
    ; ($20-$7E)は plane0 == plane1 で画素値は0と3だけのため、
    ; 前景色は各組のエントリ3、背景はエントリ0である。
    ; エントリ1〜3を同色で埋めておくと、tools/gen_ascii_chr.py の
    ; 再生成品(plane1=0、画素値1)でも同じ色で描かれる。
    ; カラー化の例(shooter基準): エントリ0=背景、エントリ1〜3=同色の
    ; 前景色として、BG0=白 / BG1=暗青 / BG2=シアン / BG3=オレンジ、
    ; SPR0=アイスシアン / SPR1=黄 / SPR2=赤 / SPR3=緑。
    ; ($0F=黒、$30=白)
palette_data:
    ; 背景パレット4組
    .byte $0F,$30,$30,$30   ; BG0: 白(HUD・壁・最下段ブロック)
    .byte $0F,$16,$16,$16   ; BG1: 赤(ブロック上段・強調文字)
    .byte $0F,$28,$28,$28   ; BG2: 金(ブロック2段目・タイトルアクセント)
    .byte $0F,$2C,$2C,$2C   ; BG3: シアン(ブロック3段目・枠装飾)
    ; スプライトパレット4組
    .byte $0F,$3C,$3C,$3C   ; SPR0: アイスシアン(パドル・Sアイテム)
    .byte $0F,$30,$30,$30   ; SPR1: 白(ボール)
    .byte $0F,$2A,$2A,$2A   ; SPR2: ネオングリーン(W/Lアイテム)
    .byte $0F,$27,$27,$27   ; SPR3: オレンジ($アイテム・ヒットスパーク)

.segment "CODE"

; 破壊: A, X
.proc load_palettes
    lda PPUSTATUS       ; アドレスラッチをリセット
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

; 固定スクロール(0,0)へ戻す。アドレスラッチを戻し(PPUSTATUS読み出し)、
; 背景ページ選択を合わせてからPPUSCROLLへ0を2回書く。
; PPUCTRLをPPUSCROLLより先に書くこと(2回目のPPUSCROLL書き込みで
; 内部レジスタへのコピーが効くため、NT選択ビットまで先に揃える。
; PPUCTRL_BG_PAGEはNMI有効込みの値である)。
; 描画再開前(ppu_rendering_on)と、毎NMIの最後のPPU操作として呼ぶこと。
; 破壊: A
.proc ppu_scroll_reset
    lda PPUSTATUS       ; アドレスラッチをリセット
    lda #PPUCTRL_BG_PAGE
    sta PPUCTRL
    lda #$00
    sta PPUSCROLL
    sta PPUSCROLL
    rts
.endproc

; 背景・スプライトの描画を止め、NMI生成も止める(ネームテーブル書き込み中に
; NMIがOAMDMA/PPUSCROLLを操作して衝突する余地をなくすため)
; 破壊: A
.proc ppu_rendering_off
    lda #$00
    sta PPUMASK
    lda #PPUCTRL_NMI_OFF
    sta PPUCTRL
    rts
.endproc

; 背景・スプライトの描画を再開する
; 描画OFF中にPPUアドレスが進んだままPPUMASKを有効化すると、再開した
; 残り画面がスクロールしたまま表示されてちらつく。そのため、
; 有効化の前に必ずスクロールを戻す(ppu_scroll_resetがPPUCTRLも書くので、
; この時点でNMI生成も再有効化される)。
; NMIを再有効化する前に nmiready を立て、次のNMIが入場できるようにする。
; (レンダリング停止中はNMI自体が止まっているため、同期フラグは
;  CPU側がフレーム末尾で cpudone を立てた後に次NMIが消費する)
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

; 次のvblank開始へ同期する。PPUSTATUSの読み出しはvblankフラグを消すため、
; 1回目の待ちで現在のvblank(画面の途中ではないが開始から時間がたっている
; 場合がある)へ同期し、2回目の待ちで必ず次のvblank開始へ同期する。
; これにより、呼び出し完了直後にはOAM転送と描画再開を行えるだけの
; vblank時間が丸ごと残る。遷移で描画を再開するときに使うこと
; (画面の途中で描画を再開すると、走査済みの行は空白で残りの行だけが
; 新画面になる部分フレームが出てちらつく)ので、描画OFFのまま呼ぶこと。
; 破壊: なし(フラグのみ)
.proc ppu_wait_vblank_start
@wait1:
    bit PPUSTATUS
    bpl @wait1              ; 1回目: 現在のvblankフラグが立つまで待つ(読み出しで消える)
@wait2:
    bit PPUSTATUS
    bpl @wait2              ; 2回目: フラグが再び立つ(=次のvblank開始)まで待つ
    rts
.endproc

; シャドウOAM(OAM_BUF)をPPUのOAMへ転送する(NMI内の転送と同じ手順)。
; 遷移では build_oam の後に ppu_wait_vblank_start で同期し、これを呼んでから
; ppu_rendering_on で描画を再開すること。シャドウの再構築だけではPPU側の
; OAMは旧状態のまま次回転送まで残るため、先に転送しておく必要がある。
; 転送中はCPUが止まる(513サイクル)。
; 破壊: A
.proc ppu_oam_dma
    lda #$00
    sta OAMADDR
    lda #>OAM_BUF
    sta OAMDMA
    rts
.endproc

; ネームテーブル1ページ分(960タイル+属性テーブル64byte=1024byte)を
; クリアする。タイル部分は空白タイル(TILE_BLANK)、属性テーブルは0(全象限が
; パレット0番)で埋める。呼び出し側で ppu_rendering_off 済みであること。
; in: A = 対象ページの上位byte(BG_NT_ADDR>>8 = $20)
; 破壊: A, X, Y
.proc clear_nametable
    sta clear_nametable_page
    lda PPUSTATUS
    lda clear_nametable_page
    sta PPUADDR
    lda #$00
    sta PPUADDR

    ; タイル部分(960byte = 3 x 256 + 192)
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

    ; 属性テーブル(64byte)
    lda #$00
    ldx #64
@attr:
    sta PPUDATA
    dex
    bne @attr
    rts
.endproc

; 属性テーブル(BG_ATTR_ADDRから64byte)を書き込む。色分けは
; 2x2タイル単位で、1byteが4象限分のパレット番号(各2bit)を持つ。
; 呼び出し側で ppu_rendering_off 済みであること。
; in: ptr0/ptr0+1 = 64byteの属性データへのポインタ
; 破壊: A, Y
.proc ppu_write_attr_table
    lda PPUSTATUS       ; アドレスラッチをリセット
    lda #>BG_ATTR_ADDR
    sta PPUADDR
    lda #<BG_ATTR_ADDR
    sta PPUADDR
    ldy #0
@loop:
    lda (ptr0),y
    sta PPUDATA
    iny
    cpy #64
    bne @loop
    rts
.endproc
