; ============================================================
; hud.s - 固定HUD ($2000 行0・行1) と ボスHPバー
;   行0: "000000 H000000 S1 L3 B2   LAG 00"
;   行1: "________________________________" (走査線14でSprite0 Hit)
;        ボス戦中は中央(列8..23)に "BOSS ==========" 等を表示
; ============================================================

.include "constants.inc"
.include "ram.inc"

.export hud_init_nt
.export hud_update_vblank
.export hud_boss_bar_vblank
.export hud_draw_pause_bar
.export hud_restore_row0

.segment "RODATA"
str_hud_pause:
    .byte "PAUSED ST:GO SEL:TITLE    ", 0
str_boss_lbl:
    .byte "BOSS ", 0

.segment "CODE"

; 描画OFF状態で $2000 の HUD 行0・行1 と属性を設定する
; 破壊: A, X
.proc hud_init_nt
    ; 行1を '_' で埋める (Sprite 0 アンカー)
    lda PPUSTATUS
    lda #>(BG_NT_ADDR + HUD_DIV_ROW*32)
    sta PPUADDR
    lda #<(BG_NT_ADDR + HUD_DIV_ROW*32)
    sta PPUADDR
    lda #SPR0_TILE
    ldx #32
@div:
    sta PPUDATA
    dex
    bne @div

    ; 属性テーブル先頭8byte: 行0-1はBG2(シアン) → 上象限=BG0(白), 下象限=BG2(シアン) = %10100000 = $A0
    lda PPUSTATUS
    lda #>(BG_NT_ADDR + $03C0)
    sta PPUADDR
    lda #<(BG_NT_ADDR + $03C0)
    sta PPUADDR
    lda #$A0
    ldx #8
@attr:
    sta PPUDATA
    dex
    bne @attr

    jsr hud_write_row0_raw
    rts
.endproc

; 行0のスコア等を書き込む (描画OFF or VBlank中に呼ぶこと)
; 破壊: A, X
.proc hud_write_row0_raw
    lda PPUSTATUS
    lda #>BG_NT_ADDR
    sta PPUADDR
    lda #$00
    sta PPUADDR

    ; cols 0..5: score_bcd
    ldx #0
@sc:
    lda score_bcd,x
    clc
    adc #'0'
    sta PPUDATA
    inx
    cpx #6
    bne @sc

    ; col 6: ' ', col 7: 'H'
    lda #' '
    sta PPUDATA
    lda #'H'
    sta PPUDATA

    ; cols 8..13: hiscore_bcd
    ldx #0
@hi:
    lda hiscore_bcd,x
    clc
    adc #'0'
    sta PPUDATA
    inx
    cpx #6
    bne @hi

    ; col 14: ' ', cols 15..16: "S" + stage
    lda #' '
    sta PPUDATA
    lda #'S'
    sta PPUDATA
    lda stage_disp
    cmp #10
    bcc @st1
    sbc #10
    clc
    adc #'A' - 0      ; 10以降はA..
    jmp @stOut
@st1:
    clc
    adc #'0'
@stOut:
    sta PPUDATA

    ; col 17: ' ', cols 18..19: "L" + lives
    lda #' '
    sta PPUDATA
    lda #'L'
    sta PPUDATA
    lda player_lives
    clc
    adc #'0'
    sta PPUDATA

    ; col 20: ' ', cols 21..22: "B" + bombs
    lda #' '
    sta PPUDATA
    lda #'B'
    sta PPUDATA
    lda player_bombs
    clc
    adc #'0'
    sta PPUDATA

    ; cols 23..25: 空白 (26..31 は lag_disp_update)
    lda #' '
    sta PPUDATA
    sta PPUDATA
    sta PPUDATA
    rts
.endproc

; NMIから呼ぶ: hud_dirty != 0 のときだけ行0を更新
; 破壊: A, X
.proc hud_update_vblank
    lda hud_dirty
    beq @done
    lda #0
    sta hud_dirty
    jsr hud_write_row0_raw
@done:
    rts
.endproc

; NMIから呼ぶ: boss_hud_dirty != 0 のときだけ行1中央(cols 8..23)を更新
; cols 0..7 と 24..31 は '_' のままなので Sprite 0 hit (X=0) に一切影響しない。
; 破壊: A, X
.proc hud_boss_bar_vblank
    lda boss_hud_dirty
    bne @dirty
    rts
@dirty:
    lda #0
    sta boss_hud_dirty

    lda PPUSTATUS
    lda #>(BG_NT_ADDR + HUD_DIV_ROW*32 + 8)
    sta PPUADDR
    lda #<(BG_NT_ADDR + HUD_DIV_ROW*32 + 8)
    sta PPUADDR

    lda boss_active
    bne @drawBar

    ; ボス非表示時は '_' で戻す
    lda #SPR0_TILE
    ldx #16
@clr:
    sta PPUDATA
    dex
    bne @clr
    rts

@drawBar:
    ; "BOSS " (5文字)
    ldx #0
@lbl:
    lda str_boss_lbl,x
    beq @bar
    sta PPUDATA
    inx
    bne @lbl

@bar:
    ; 残り11マス: boss_hp / boss_max_hp を 0..10 マスに変換
    ; 簡易計算: (boss_hp * 10) >= boss_max_hp * k となる k (0..10) を計算せず
    ; 10段階: filled = (boss_hp * 10 + boss_max_hp - 1) / boss_max_hp
    lda #0
    sta hud_bar_filled          ; filled count
    lda boss_hp
    beq @drawLoop
    ; hud_bar_lo:hud_bar_hi = boss_hp * 10 (16bit)
    lda boss_hp
    sta hud_bar_lo
    lda #0
    sta hud_bar_hi
    ; *2
    asl hud_bar_lo
    rol hud_bar_hi
    lda hud_bar_lo
    sta hud_bar2_lo
    lda hud_bar_hi
    sta hud_bar2_hi          ; hud_bar2_lo:4 = hp*2
    ; *8
    asl hud_bar_lo
    rol hud_bar_hi
    asl hud_bar_lo
    rol hud_bar_hi
    ; hud_bar_lo:2 += hud_bar2_lo:4 => hp*10
    lda hud_bar_lo
    clc
    adc hud_bar2_lo
    sta hud_bar_lo
    lda hud_bar_hi
    adc hud_bar2_hi
    sta hud_bar_hi
    ; 繰り返し減算で / boss_max_hp
@div:
    lda hud_bar_hi
    bne @sub
    lda hud_bar_lo
    cmp boss_max_hp
    bcc @divDone
@sub:
    lda hud_bar_lo
    sec
    sbc boss_max_hp
    sta hud_bar_lo
    lda hud_bar_hi
    sbc #0
    sta hud_bar_hi
    inc hud_bar_filled
    lda hud_bar_filled
    cmp #10
    bcc @div
@divDone:
    ; HP>0 なら最低1マス表示
    lda hud_bar_filled
    bne @drawLoop
    inc hud_bar_filled

@drawLoop:
    ldx #0
@bloop:
    cpx hud_bar_filled
    bcs @empty
    lda #'='
    jmp @put
@empty:
    lda #'-'
@put:
    sta PPUDATA
    inx
    cpx #10
    bne @bloop
    ; 末尾1文字 '_'
    lda #SPR0_TILE
    sta PPUDATA
@done:
    rts
.endproc

; ポーズ中に行0へ PAUSED メッセージを表示 (描画OFF時)
; 破壊: A, X
.proc hud_draw_pause_bar
    lda PPUSTATUS
    lda #>BG_NT_ADDR
    sta PPUADDR
    lda #$00
    sta PPUADDR
    ldx #0
@loop:
    lda str_hud_pause,x
    beq @done
    sta PPUDATA
    inx
    bne @loop
@done:
    rts
.endproc

; ポーズ解除時に行0をHUDへ戻す (描画OFF時)
; 破壊: A, X
.proc hud_restore_row0
    jsr hud_write_row0_raw
    rts
.endproc
