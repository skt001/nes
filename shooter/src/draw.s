; ============================================================
; draw.s - シャドウOAM構築 (64スロット厳密管理)
;   Slot 0     : Sprite 0 (HUD分割アンカー X=0, Y=7, tile='_')
;   Slots 1-3  : プレイヤー ('A' + 噴射 + 強化ウィング)
;   Slots 4-15 : 自機弾 (12)
;   Slots 16-23: 敵 (8)
;   Slots 24-31: ボス (最大8: 上段5 + 下段3)
;   Slots 32-47: 敵弾 (16)
;   Slots 48-55: 爆発 (8)
;   Slots 56-59: アイテム (4)
; ============================================================

.include "constants.inc"
.include "ram.inc"

.export build_oam
.export oam_put_sprite
.export oam_put_sprite_attr

.segment "RODATA"
; ボス外形 (5x2, 3種)
; Row 0: 5タイル, Row 1: 3タイル(オフセット X+8, Y+8)
boss_row0_0: .byte "<M#M>"
boss_row1_0: .byte  "vOv"

boss_row0_1: .byte "(W@W)"
boss_row1_1: .byte  "/X", $5C

boss_row0_2: .byte "[H#H]"
boss_row1_2: .byte  "VMV"

ex_tiles:
    .byte '*', '#', '.'

.segment "CODE"

; ------------------------------------------------------------
; oam_put_sprite - 属性0固定でスプライト1枚を書き込む
;   in: A=x, X=y, Y=tile
; ------------------------------------------------------------
; 破壊: A
.proc oam_put_sprite
    sty oam_put_tile
    sta oam_put_x
    lda #0
    sta oam_put_attr
    jmp oam_put_commit
.endproc

; ------------------------------------------------------------
; oam_put_sprite_attr - パレット属性付きでスプライト1枚を書き込む
;   in: A=x, X=y, Y=tile, oam_put_attr=attr
; ------------------------------------------------------------
; 破壊: なし
.proc oam_put_sprite_attr
    sty oam_put_tile
    sta oam_put_x
    jmp oam_put_commit
.endproc

; 破壊: A, Y
.proc oam_put_commit
    ldy oam_index
    txa
    sta OAM_BUF+0,y
    lda oam_put_tile
    sta OAM_BUF+1,y
    lda oam_put_attr
    sta OAM_BUF+2,y
    lda oam_put_x
    sta OAM_BUF+3,y
    lda oam_index
    clc
    adc #4
    sta oam_index
    rts
.endproc

; ------------------------------------------------------------
; build_oam - 現在の game_state に応じてシャドウOAM全体を構築
; ------------------------------------------------------------
; 破壊: A, X, Y
.proc build_oam
    ; まず全64枚を画面外(Y=$F0)へ隠す
    lda #$F0
    ldy #0
@hideLoop:
    sta OAM_BUF+0,y
    lda #0
    sta OAM_BUF+1,y
    sta OAM_BUF+2,y
    sta OAM_BUF+3,y
    lda #$F0
    iny
    iny
    iny
    iny
    bne @hideLoop

    lda #0
    sta oam_index

    ; ゲーム / ポーズ / タイトル / コンフィグ時のみスプライトを描く
    lda game_state
    cmp #STATE_TITLE
    beq @drawTitleCursor
    cmp #STATE_CONFIG
    beq @drawConfigCursor
    cmp #STATE_GAME
    beq @drawPlay
    cmp #STATE_PAUSE
    beq @drawPlay
    rts

@drawTitleCursor:
    ; タイトル画面の選択カーソル '>' と '<' (黄/シアン白の点滅で常時視認可能)
    lda frame_counter
    and #$10
    beq @tPalCyan
    lda #1                  ; 黄
    jmp @tPalSet
@tPalCyan:
    lda #0                  ; アイスシアン
@tPalSet:
    sta oam_put_attr
    lda title_menu_sel
    bne @tCfg
    ldx #143                ; row 18 ("START GAME") -> OAM Y = 18*8 - 1 = 143
    jmp @tPut
@tCfg:
    ldx #159                ; row 20 ("CONFIG")     -> OAM Y = 20*8 - 1 = 159
@tPut:
    stx draw_loop_index
    lda #72                 ; col 9
    ldy #'>'
    jsr oam_put_sprite_attr
    lda #176                ; col 22
    ldx draw_loop_index
    ldy #'<'
    jsr oam_put_sprite_attr
@titleDone:
    rts

@drawConfigCursor:
    ; コンフィグ画面の選択カーソル '>' (黄/シアン白の点滅で常時視認可能)
    lda frame_counter
    and #$10
    beq @cPalCyan
    lda #1
    jmp @cPalSet
@cPalCyan:
    lda #0
@cPalSet:
    sta oam_put_attr
    lda cfg_menu_sel
    beq @cLives
    cmp #1
    beq @cBombs
    ldx #143                ; row 18 ("BACK TO TITLE")
    jmp @cPut
@cLives:
    ldx #103                ; row 13 ("LIVES")
    jmp @cPut
@cBombs:
    ldx #119                ; row 15 ("BOMBS")
@cPut:
    lda #40                 ; col 5
    ldy #'>'
    jsr oam_put_sprite_attr
@cfgDone:
    rts

@drawPlay:
    ; Slot 0: Sprite 0 アンカー (走査線14の '_' と重複)
    lda #0
    sta oam_put_attr
    lda #SPR0_X
    ldx #SPR0_Y
    ldy #SPR0_TILE
    jsr oam_put_sprite_attr

    ; ---- プレイヤー (最大3枚) ----
    lda player_alive
    beq @skipPlayer
    ; 無敵時間中は2フレームごとに点滅
    lda player_invuln
    beq @drawShip
    and #2
    bne @skipPlayer
@drawShip:
    lda #0                  ; SPR0: アイスシアン
    sta oam_put_attr
    lda player_x
    ldx player_y
    ldy #PLAYER_TILE
    jsr oam_put_sprite_attr

    ; 噴射炎 (SPR1: 黄)
    lda player_y
    cmp #224
    bcs @skipFlame
    lda #1
    sta oam_put_attr
    lda frame_counter
    and #2
    beq @flameA
    ldy #':'
    jmp @flamePut
@flameA:
    ldy #'.'
@flamePut:
    lda player_y
    clc
    adc #7
    tax
    lda player_x
    jsr oam_put_sprite_attr
@skipFlame:
    ; パワーLv3時はサイド光輪表示
    lda player_power
    cmp #3
    bcc @skipPlayer
    lda #1
    sta oam_put_attr
    lda player_x
    cmp #8
    bcc @skipPlayer
    sec
    sbc #6
    ldx player_y
    ldy #'.'
    jsr oam_put_sprite_attr
    lda player_x
    cmp #242
    bcs @skipPlayer
    clc
    adc #6
    ldx player_y
    ldy #'.'
    jsr oam_put_sprite_attr
@skipPlayer:

    ; ---- 自機弾 (SPR1: 黄) ----
    lda #(4*4)
    sta oam_index
    lda #1
    sta oam_put_attr
    ldx #0
@pbLoop:
    lda pb_active,x
    beq @pbNext
    stx draw_loop_index
    lda pb_x,x
    ldy pb_tile,x
    sta draw_sprite_x
    lda pb_y,x
    tax
    lda draw_sprite_x
    jsr oam_put_sprite_attr
    ldx draw_loop_index
@pbNext:
    inx
    cpx #MAX_PBULLETS
    bne @pbLoop

    ; ---- 敵 (最大8枚) ----
    lda #(16*4)
    sta oam_index
    ldx #0
@enLoop:
    lda en_active,x
    beq @enNext
    stx draw_loop_index
    ; フラッシュ中は SPR1(黄)
    lda en_flash,x
    beq @enNormPal
    lda #1
    sta oam_put_attr
    jmp @enGlyph
@enNormPal:
    lda en_type,x
    cmp #EN_CRUISER
    beq @enGreen
    cmp #EN_ASTEROID
    beq @enYellow
    lda #2                  ; SPR2: 赤
    sta oam_put_attr
    jmp @enGlyph
@enGreen:
    lda #3
    sta oam_put_attr
    jmp @enGlyph
@enYellow:
    lda #1
    sta oam_put_attr
@enGlyph:
    lda en_type,x
    beq @gScout
    cmp #EN_DART
    beq @gDart
    cmp #EN_SPINNER
    beq @gSpin
    cmp #EN_CRUISER
    beq @gCruiser
    ldy #'O'
    jmp @enDraw
@gScout:
    ldy #'v'
    jmp @enDraw
@gDart:
    ldy #'Y'
    jmp @enDraw
@gSpin:
    lda frame_counter
    and #4
    beq @gSpinA
    ldy #'X'
    jmp @enDraw
@gSpinA:
    ldy #'+'
    jmp @enDraw
@gCruiser:
    ldy #'W'
@enDraw:
    lda en_x,x
    sta draw_sprite_x
    lda en_y,x
    tax
    lda draw_sprite_x
    jsr oam_put_sprite_attr
    ldx draw_loop_index
@enNext:
    inx
    cpx #MAX_ENEMIES
    bne @enLoop

    ; ---- ボス (最大8枚: 上段5 + 下段3) ----
    lda boss_active
    bne @doBoss
    jmp @skipBoss
@doBoss:
    lda #(24*4)
    sta oam_index
    lda boss_flash
    beq @bPalNorm
    lda #1                  ; 被弾フラッシュ: 黄
    jmp @bPalSet
@bPalNorm:
    lda boss_type
    beq @bPal0
    cmp #1
    beq @bPal1
    lda #0                  ; Stage3: シアン白
    jmp @bPalSet
@bPal0:
    lda #2                  ; Stage1: 赤
    jmp @bPalSet
@bPal1:
    lda #3                  ; Stage2: 緑
@bPalSet:
    sta oam_put_attr

    ; 上段5タイル
    ldx #0
@bRow0:
    stx draw_loop_index
    lda boss_type
    beq @br0_0
    cmp #1
    beq @br0_1
    ldy boss_row0_2,x
    jmp @br0_go
@br0_0:
    ldy boss_row0_0,x
    jmp @br0_go
@br0_1:
    ldy boss_row0_1,x
@br0_go:
    txa
    asl a
    asl a
    asl a                   ; *8
    clc
    adc boss_x
    ldx boss_y
    jsr oam_put_sprite_attr
    ldx draw_loop_index
    inx
    cpx #5
    bne @bRow0

    ; 下段3タイル (Y+8, X+8..24)
    ldx #0
@bRow1:
    stx draw_loop_index
    lda boss_type
    beq @br1_0
    cmp #1
    beq @br1_1
    ldy boss_row1_2,x
    jmp @br1_go
@br1_0:
    ldy boss_row1_0,x
    jmp @br1_go
@br1_1:
    ldy boss_row1_1,x
@br1_go:
    txa
    asl a
    asl a
    asl a
    clc
    adc #8
    adc boss_x
    sta draw_sprite_x
    lda boss_y
    clc
    adc #8
    tax
    lda draw_sprite_x
    jsr oam_put_sprite_attr
    ldx draw_loop_index
    inx
    cpx #3
    bne @bRow1
@skipBoss:

    ; ---- 敵弾 (最大16枚, SPR2赤 / 点滅SPR1黄) ----
    lda #(32*4)
    sta oam_index
    ldx #0
@ebLoop:
    lda eb_active,x
    beq @ebNext
    stx draw_loop_index
    lda frame_counter
    and #4
    beq @ebRed
    lda #1
    jmp @ebPal
@ebRed:
    lda #2
@ebPal:
    sta oam_put_attr
    lda eb_x,x
    ldy eb_tile,x
    sta draw_sprite_x
    lda eb_y,x
    tax
    lda draw_sprite_x
    jsr oam_put_sprite_attr
    ldx draw_loop_index
@ebNext:
    inx
    cpx #MAX_EBULLETS
    bne @ebLoop

    ; ---- 爆発 (最大8枚, SPR1黄) ----
    lda #(48*4)
    sta oam_index
    lda #1
    sta oam_put_attr
    ldx #0
@exLoop:
    lda ex_active,x
    beq @exNext
    stx draw_loop_index
    lda ex_timer,x
    lsr a
    lsr a                   ; 0..2
    cmp #3
    bcc @exOk
    lda #2
@exOk:
    tay
    lda ex_tiles,y
    tay
    lda ex_x,x
    sta draw_sprite_x
    lda ex_y,x
    tax
    lda draw_sprite_x
    jsr oam_put_sprite_attr
    ldx draw_loop_index
@exNext:
    inx
    cpx #MAX_EXPLOSIONS
    bne @exLoop

    ; ---- アイテム (最大4枚) ----
    lda #(56*4)
    sta oam_index
    ldx #0
@itLoop:
    lda it_active,x
    beq @itNext
    stx draw_loop_index
    ; 点滅で視認性アップ
    lda frame_counter
    and #4
    bne @itFlash
    lda it_type,x
    beq @itPalP
    lda #3                  ; B/H: 緑
    jmp @itPalSet
@itPalP:
    lda #1                  ; P: 黄
    jmp @itPalSet
@itFlash:
    lda #0                  ; 白シアン点滅
@itPalSet:
    sta oam_put_attr
    lda it_type,x
    beq @itChP
    cmp #IT_BOMB
    beq @itChB
    ldy #'H'
    jmp @itDraw
@itChP:
    ldy #'P'
    jmp @itDraw
@itChB:
    ldy #'B'
@itDraw:
    lda it_x,x
    sta draw_sprite_x
    lda it_y,x
    tax
    lda draw_sprite_x
    jsr oam_put_sprite_attr
    ldx draw_loop_index
@itNext:
    inx
    cpx #MAX_ITEMS
    bne @itLoop
    rts
.endproc
