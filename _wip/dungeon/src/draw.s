; ============================================================
; draw.s - 描画処理
;
; build_oam: 毎フレーム、シャドウOAM($0200-$02FF)を組み立てる。
;   - まず全64枚を画面外(Y=$F0)にして隠す
;   - ゲーム中は視錐台のセルのアイテムとFOEを文字スプライトで置く
;     (1マス先3セル、2マス先5セル。同じ文字タイルの繰り返しで巨大化し、
;      真正面4x4、1マス先左右と2マス先正面2x2、2マス先左右1x1。
;      距離で縦の帯を分け、同じ走査線は最大8枚)
; ============================================================

.include "constants.inc"
.include "ram.inc"


.export build_oam
.export oam_put_sprite
.import en_char_tbl, en_pal_tbl, it_char_tbl, bit_test
.import view_cell

.segment "CODE"

; ------------------------------------------------------------
; oam_put_sprite
;   数字座標のスプライトを1枚書く。
;   in:  A = x座標(ピクセル), X = y座標(OAM Y。そのまま書く),
;        Y = タイル番号
;        oam_index = OAM_BUF 内オフセット (slot*4)。書き込み後 +4 する。
;        oam_put_attr = 属性(パレット番号など)。
;   破壊: A, Y
; ------------------------------------------------------------
.proc oam_put_sprite
    sty oam_put_tile         ; タイル番号を退避
    sta oam_put_x            ; x座標を退避(HI側の書き込みでAが壊れるため)

    txa                      ; Y座標としてそのまま書く
    ldy oam_index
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
; build_oam - シャドウOAMを組み立てる
;   ゲーム中以外は全て隠す。ゲーム中は3D視界内のアイテムとFOEを
;   置く。FOEは種族パレットで色分けし、被弾直後は黄色に光る。
;   ドラゴン以外のFOEは1pxの横揺れで生きている感じを出す
;   (横揺れは走査線の枚数を変えない)。
; 破壊: A, X, Y, calc_x, calc_y, ptr0
; ------------------------------------------------------------
.proc build_oam
    lda #0
    sta oam_index

    ; 全64枚を画面外(Y=$F0)にする。タイル・属性・Xは0でよい。
    lda #$F0
    ldx #64
    ldy oam_index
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
    dex
    bne @hideLoop

    lda game_state
    cmp #STATE_GAME
    beq @game
    cmp #STATE_MAP
    bne @hide
    jmp @compass
@hide:
    rts
@game:
    ; 被弾フラッシュの残り時間を進める
    lda hit_flash_timer
    beq @cells
    dec hit_flash_timer
    bne @cells
    lda #$FF
    sta hit_flash_index
@cells:
    ; 視錐台のセル (1マス先3セル、2マス先5セル) の
    ; アイテムとFOEをスプライトで置く。同じ走査線は最大8枚。
    ldx #0
@cellLoop:
    stx seg_y0
    lda spr_cells,x
    sta view_d
    inx
    lda spr_cells,x
    sta view_s
    inx
    stx seg_y1
    jsr view_cell
    lda calc_x
    cmp #MAP_W
    bcs @nextCell
    lda calc_y
    cmp #MAP_H
    bcs @nextCell
    lda calc_x
    sta seg_x0
    lda calc_y
    sta seg_x1
    lda #<map_visible
    sta ptr0
    lda #>map_visible
    sta ptr0+1
    jsr bit_test
    beq @nextCell
    ; 共通枠を走査する。前半がFOEなのでFOEが優先される
    lda #0
    sta spr_i
@entLoop:
    ldx spr_i
    ENT_TEST_EMPTY
    beq @entNext
    ENT_LOAD_X
    cmp seg_x0
    bne @entNext
    ENT_LOAD_Y
    cmp seg_x1
    bne @entNext
    jsr put_ent_sprite
    jmp @nextCell
@entNext:
    inc spr_i
    lda spr_i
    cmp #MAX_ENTITIES
    bcc @entLoop
@nextCell:
    ldx seg_y1
    inx
    inx
    inx
    cpx #40
    bcc @cellLoop
@compass:
    ; コンパスのNだけ赤いスプライト (パレット3)。
    ; コンパスは向いている方を上に回すので、Nの位置は向きで変わる。
    ; 視界より下の帯なので走査線上限には触らない。
    lda #0
    sec
    sbc player_dir
    and #3                  ; Nのスロット (0=上 1=右 2=下 3=左)
    asl a
    tax
    lda compass_pos,x
    sta fr_x0
    lda compass_pos+1,x
    sta fr_y0
    lda #3
    sta oam_put_attr
    ldy #'N'
    ldx fr_y0
    dex
    lda fr_x0
    jsr oam_put_sprite
    rts
.endproc

; put_ent_sprite - spr_i の枠を seg_y0 のセルの位置へ置く
; 破壊: A, X, Y
.proc put_ent_sprite
    lda spr_i
    cmp #ENT_ITEM0
    bcs @item
    ldx spr_i
    ENT_LOAD_FOE_TYPE
    tay
    lda en_char_tbl,y
    sta fr_tile
    lda en_pal_tbl,y
    sta oam_put_attr
    ; 被弾フラッシュ中はパレット0(黄色)
    lda hit_flash_timer
    beq @pos
    lda spr_i
    cmp hit_flash_index
    bne @pos
    lda #0
    sta oam_put_attr
    jmp @pos
@item:
    ldx spr_i
    ENT_LOAD_ITEM_TYPE
    tay
    lda it_char_tbl,y
    sta fr_tile
    lda #0
    sta oam_put_attr
@pos:
    ldx seg_y0
    lda spr_cells+2,x
    sta fr_x0
    lda spr_cells+3,x
    sta fr_y0
    lda spr_cells+4,x
    sta fr_x1               ; 一辺の枚数 (1, 2, 4)
    ; FOE (ドラゴン以外) は1pxの横揺れ。塊全体を一緒にずらす
    lda spr_i
    cmp #ENT_ITEM0
    bcs @put
    ldx spr_i
    ENT_LOAD_FOE_TYPE
    cmp #EN_DRAGON
    beq @put
    lda frame_counter
    lsr a
    lsr a
    lsr a
    lsr a
    clc
    adc spr_i
    and #1
    clc
    adc fr_x0
    sta fr_x0
@put:
    lda #0
    sta view_w              ; 行
@row:
    lda #0
    sta view_i              ; 列
@col:
    lda view_w
    asl a
    asl a
    asl a
    clc
    adc fr_y0
    tax
    dex                     ; OAM Y は表示位置-1
    lda view_i
    asl a
    asl a
    asl a
    clc
    adc fr_x0
    ldy fr_tile
    jsr oam_put_sprite
    inc view_i
    lda view_i
    cmp fr_x1
    bcc @col
    inc view_w
    lda view_w
    cmp fr_x1
    bcc @row
    rts
.endproc

.segment "RODATA"
; d, s, ピクセルX, ピクセルY(上端), 一辺の枚数。
; 中心は投影 u=16+7s/d。縦は距離で帯を分ける
; (2マス先は y96-111、1マス先は y112-143) ので、
; 同じ走査線は1マス先の帯で正面4+左右2+2=8枚が最大。
spr_cells:
    .byte 2,$FE,68,104,1
    .byte 2,$FF,96,104,1
    .byte 2,$00,120,96,2
    .byte 2,$01,152,104,1
    .byte 2,$02,180,104,1
    .byte 1,$FF,64,120,2
    .byte 1,$00,112,112,4
    .byte 1,$01,176,120,2
; コンパスNの位置 (ピクセルX, Y)。上、右、下、左
compass_pos:
    .byte 232,208
    .byte 240,216
    .byte 232,224
    .byte 224,216
