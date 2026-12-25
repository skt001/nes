; ============================================================
; draw.s - 描画処理
;
; build_oam: 毎フレーム、シャドウOAM($0200-$02FF)を組み立てる。
;   - まず全64枚を画面外(Y=$F0)にして隠す
;   - ゲーム中はプレイヤーと視界内の敵を文字スプライトで置く
;     (敵上限7+プレイヤー=8枚で、1走査線8枚の制限に収まる)
; ============================================================

.include "constants.inc"
.include "ram.inc"


.export build_oam
.export oam_put_sprite
.import en_char_tbl, en_pal_tbl, bit_test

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
;   ゲーム中以外は全て隠す。ゲーム中はプレイヤー(@)と視界内の
;   敵を置く。敵は種族パレットで色分けし、被弾直後は黄色に光る。
;   ドラゴン以外の敵は1pxの上下動で生きている感じを出す。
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
    rts
@game:
    ; 被弾フラッシュの残り時間を進める
    lda hit_flash_timer
    beq @player
    dec hit_flash_timer
    bne @player
    lda #$FF
    sta hit_flash_index
@player:
    ; プレイヤー: パレット0(黄色)の@
    lda #0
    sta oam_index
    sta oam_put_attr
    lda player_x
    clc
    adc #MAP_X0
    asl a
    asl a
    asl a
    ldx player_y
    ; XレジスタへピクセルY-1を作るため、いったんcalc_yへ逃がす
    sta calc_x
    txa
    clc
    adc #MAP_Y0
    asl a
    asl a
    asl a
    sec
    sbc #1
    tax
    lda calc_x
    ldy #'@'
    jsr oam_put_sprite

    ; 敵: 視界内のものだけ
    lda #0
    sta spr_i
@enLoop:
    jsr build_oam_enemy
    inc spr_i
    lda spr_i
    cmp #MAX_ENEMIES
    bcc @enLoop
    rts
.endproc

; build_oam_enemy - spr_i の敵が見えていればスプライトを1枚置く
; 破壊: A, X, Y, calc_x, calc_y, ptr0
.proc build_oam_enemy

    ldx spr_i
    ENT_TEST_EMPTY
    bne @active
    jmp @done
@active:
    ENT_LOAD_X
    sta calc_x
    ENT_LOAD_Y
    sta calc_y
    lda #<map_visible
    sta ptr0
    lda #>map_visible
    sta ptr0+1
    jsr bit_test
    beq @done
    ldx spr_i
    ENT_LOAD_FOE_TYPE
    tay
    lda en_pal_tbl,y
    sta oam_put_attr
    ; 被弾フラッシュ中はパレット0(黄色)
    lda hit_flash_timer
    beq @attrDone
    lda spr_i
    cmp hit_flash_index
    bne @attrDone
    lda #0
    sta oam_put_attr
@attrDone:
    ldx spr_i
    ENT_LOAD_X
    clc
    adc #MAP_X0
    asl a
    asl a
    asl a
    sta calc_x          ; ピクセルX
    ENT_LOAD_Y
    clc
    adc #MAP_Y0
    asl a
    asl a
    asl a
    sec
    sbc #1
    sta calc_y          ; ピクセルY-1
    ; ドラゴン以外は上下動 (16フレーム周期、添字で位相をずらす)
    ldx spr_i
    ENT_LOAD_FOE_TYPE
    cmp #EN_DRAGON
    beq @noBob
    lda frame_counter
    lsr a
    lsr a
    lsr a
    lsr a
    clc
    adc spr_i
    and #1
    clc
    adc calc_y
    sta calc_y
@noBob:
    ldx spr_i
    ENT_LOAD_FOE_TYPE
    tay
    lda en_char_tbl,y
    tay
    ldx calc_y
    lda calc_x
    jsr oam_put_sprite
@done:
    rts
.endproc
