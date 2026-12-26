; ============================================================
; ppu.s - PPU初期化・補助処理
;
;   - load_palettes: パレット全32byteを書き込む
;   - ppu_rendering_off / ppu_rendering_on: 描画とNMI生成の切り替え
;   - ppu_scroll_reset: 固定スクロール(0,0)とアドレスラッチを戻す
;   - ppu_wait_vblank_start: 次のvblank開始へ同期する
;   - ppu_oam_dma: シャドウOAMをPPUのOAMへ転送する
;   - clear_nametable: ネームテーブル1ページを空白で埋める
;   - set_attr_game: ゲーム画面の属性テーブル(UI/ダンジョン/メッセージの色分け)
;   - backdrop_update: 背景色(フロアごと、瀕死時はオレンジに明滅)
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
.export set_attr_game, backdrop_update, ppu_write_attr_table

.segment "RODATA"
    ; ascii.chr は画素値3を使うため、各組ともエントリ1-3に同じ色を入れる。
    ; エントリ0は画面全体で共有される背景色で、backdrop_updateが
    ; 毎フレーム上書きする。
    ; BG:
    ;   0: 白($30) — UI・ステータス・操作案内・メニュー
    ;   1: アイスシアン($3C) — マップ/3D視界・罫線・見出し
    ;   2: ゴールド($38) — メッセージログ・タイトルロゴ・クリア見出し
    ;   3: コーラルレッド($26) — 死亡見出し・警告強調
palette_data:
    .byte $0F,$30,$30,$30
    .byte $0F,$3C,$3C,$3C
    .byte $0F,$38,$38,$38
    .byte $0F,$26,$26,$26
    ; スプライト: 0=プレイヤー/被弾フラッシュ(淡黄) 1=rat,goblin(緑)
    ;             2=skeleton,orc(青緑) 3=troll,dragon/コンパスN(赤)
    .byte $0F,$38,$38,$38
    .byte $0F,$2A,$2A,$2A
    .byte $0F,$2C,$2C,$2C
    .byte $0F,$26,$26,$26

    ; ゲーム画面の属性テーブル。レイアウトは属性境界(2x2タイル)に整列:
    ;   行0-1   UI(BG0 白)
    ;   行2-21  列2-29 マップ/3D視界(BG1 アイスシアン)
    ;   行22-23 区切り帯(BG0 白 / 区切り線)
    ;   行24-25 メッセージ(BG2 ゴールド)
    ;   行26-29 下部ステータス・操作説明(BG0 白)
attr_game:
    .byte $40,$50,$50,$50,$50,$50,$50,$10   ; 行0-3
    .byte $44,$55,$55,$55,$55,$55,$55,$11   ; 行4-7
    .byte $44,$55,$55,$55,$55,$55,$55,$11   ; 行8-11
    .byte $44,$55,$55,$55,$55,$55,$55,$11   ; 行12-15
    .byte $44,$55,$55,$55,$55,$55,$55,$11   ; 行16-19
    .byte $04,$05,$05,$05,$05,$05,$05,$01   ; 行20-23
    .byte $0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A   ; 行24-27 (上=BG2金 下=BG0白)
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行28-29 (BG0白)

    ; フロアごとの背景色。洞窟の茶から深部ほど赤紫へ、5階は赤茶。
floor_backdrop:
    .byte $07,$06,$05,$04,$06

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

; set_attr_game - ゲーム画面の属性テーブルを書く。描画OFFで呼ぶこと。
; 破壊: A, X
.proc set_attr_game
    lda PPUSTATUS
    lda #>(BG_NT_ADDR + 960)
    sta PPUADDR
    lda #<(BG_NT_ADDR + 960)
    sta PPUADDR
    ldx #0
@loop:
    lda attr_game,x
    sta PPUDATA
    inx
    cpx #64
    bne @loop
    rts
.endproc

; backdrop_update - 背景色($3F00)を書く。NMIのvblank中で呼び、
; 直後にppu_scroll_resetでアドレスラッチとスクロールを戻すこと。
; タイトル/終了は黒、ゲーム中はフロア色、HPが最大の1/4以下なら
; オレンジとフロア色を16フレーム周期で明滅させる。文字は白のまま。
; 破壊: A, X
.proc backdrop_update
    lda game_state
    cmp #STATE_TITLE
    beq @black
    cmp #STATE_END
    beq @black
    ldx depth
    beq @black
    cpx #6
    bcs @black
    lda game_state
    cmp #STATE_GAME
    bne @floor
    lda player_hp
    asl a
    asl a
    cmp player_max_hp
    bcs @floor
    lda frame_counter
    and #$10
    beq @floor
    lda #$16            ; 暗いオレンジ
    jmp @write
@floor:
    lda floor_backdrop-1,x
    jmp @write
@black:
    lda #$0F
@write:
    sta backdrop_tmp
    lda PPUSTATUS
    lda #$3F
    sta PPUADDR
    lda #$00
    sta PPUADDR
    lda backdrop_tmp
    sta PPUDATA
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

; ppu_write_attr_table - 属性テーブル64byteを書く。描画OFFで呼ぶこと。
; in: ptr0 = 64byte表へのポインタ
; 破壊: A, Y
.proc ppu_write_attr_table
    lda PPUSTATUS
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
