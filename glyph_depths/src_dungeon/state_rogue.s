; ============================================================
; state_rogue.s - GLYPH DEPTHS (3D一人称) の状態遷移
; タイトル / ヘルプ / マップ / ゲーム / ステータス(ポーズ) / 終了
; ============================================================

.include "constants.inc"
.include "ram.inc"

.import common_init, common_close
.import ppu_rendering_off, ppu_rendering_on, clear_nametable, ppu_write_attr_table
.import ppu_wait_vblank_start, ppu_oam_dma
.import draw_string, build_oam
.import sound_play_bgm, sound_stop_bgm, sound_play_sfx
.import bgm_title_desc, bgm_dungeon_desc, bgm_boss_desc, bgm_end_desc
.import sfx_cursor_desc, sfx_pickup_desc
.import rng_init
.import rogue_new_game, rogue_draw_screen, rogue_draw_map, compute_visible
.import hud_prepare
.import rogue_try_move, rogue_wait_turn, rogue_use_potion
.import rogue_descend_check

.export state_title_enter, state_title_loop

.segment "RODATA"

.macro STR name, text
name: .byte text, 0
.endmacro

STR str_rule,   "========================"
STR str_title1, "G L Y P H  D E P T H S"
STR str_title2, "3D FIRST-PERSON DUNGEON"
STR str_menu0,  "NORMAL"
STR str_menu1,  "HARD"
STR str_menu2,  "HOW TO PLAY"
STR str_cursor, ">"
STR str_title3, "FIND THE AMULET ON DEPTH 5."
STR str_title4, "THE DRAGON GUARDS IT."
STR str_title5, "A / START TO SELECT"
STR str_help1,  "HOW TO PLAY"
STR str_help2,  "@ IS YOU.  # WALL  . FLOOR"
STR str_help3,  ", CORRIDOR  > STAIRS DOWN"
STR str_help4,  "r g s o T D ARE FOES."
STR str_help5,  "BUMP A FOE TO ATTACK IT."
STR str_help6,  "! POTION  ? BLAST SCROLL"
STR str_help7,  "/ SWORD   ] ARMOR"
STR str_help8,  "$ GOLD    * GEM    & AMULET"
STR str_help9,  "UP/DN MOVE L/R TURN"
STR str_help10, "A WAIT / DESCEND STAIRS"
STR str_help11, "B DRINK POTION"
STR str_help12, "START STATUS   SELECT MAP"
STR str_help13, "PRESS ANY BUTTON"
STR str_status, "STATUS"
STR str_pause1, "START RETURN TO GAME"
STR str_pause2, "SELECT GIVE UP TO TITLE"
STR str_dead,   "YOU DIED IN THE DEPTHS."
STR str_clear,  "YOU CLAIMED THE AMULET!"
STR str_end1,   "PRESS START"
STR str_depth,  "DEPTH REACHED"
STR str_level,  "LEVEL"

; タイトル属性テーブル (2x2タイル境界整列)
title_attr_table:
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行0-3
    .byte $00,$A5,$A5,$A5,$A5,$A5,$A5,$00   ; 行4-7
    .byte $00,$05,$05,$05,$05,$05,$05,$00   ; 行8-11
    .byte $00,$00,$80,$00,$00,$00,$00,$00   ; 行12-15
    .byte $00,$00,$88,$00,$00,$00,$00,$00   ; 行16-19
    .byte $A0,$A0,$A0,$A0,$A0,$A0,$A0,$A0   ; 行20-23
    .byte $00,$0F,$0F,$0F,$0F,$0F,$0F,$00   ; 行24-27
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行28-31

; ヘルプ属性テーブル (2x2タイル境界整列)
help_attr_table:
    .byte $00,$50,$5A,$5A,$5A,$5A,$50,$00   ; 行0-3  上=HOW TO PLAY(BG2 列8-23)/LAG(BG0) 下=罫線(BG1)
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行4-7
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行8-11
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行12-15
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行16-19
    .byte $55,$55,$55,$55,$55,$55,$55,$55   ; 行20-23
    .byte $55,$55,$55,$55,$55,$55,$55,$55   ; 行24-27
    .byte $AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA   ; 行28-29

; ポーズ属性テーブル (2x2タイル境界整列)
pause_attr_table:
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行0-3
    .byte $00,$A5,$A5,$A5,$A5,$A5,$A5,$00   ; 行4-7
    .byte $00,$05,$05,$05,$05,$05,$05,$00   ; 行8-11
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行12-15
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行16-19
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行20-23
    .byte $00,$05,$05,$05,$05,$05,$05,$00   ; 行24-27
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行28-31

; エンディング(クリア)属性テーブル
end_clear_attr:
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行0-3
    .byte $00,$50,$50,$50,$50,$50,$50,$00   ; 行4-7
    .byte $00,$5A,$5A,$5A,$5A,$5A,$5A,$00   ; 行8-11
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行12-15
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行16-19
    .byte $00,$00,$0A,$0A,$0A,$0A,$00,$00   ; 行20-23
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行24-27
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行28-31

; エンディング(死亡)属性テーブル
end_dead_attr:
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行0-3
    .byte $00,$50,$50,$50,$50,$50,$50,$00   ; 行4-7
    .byte $00,$5F,$5F,$5F,$5F,$5F,$5F,$00   ; 行8-11
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行12-15
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行16-19
    .byte $00,$00,$0A,$0A,$0A,$0A,$00,$00   ; 行20-23
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行24-27
    .byte $00,$00,$00,$00,$00,$00,$00,$00   ; 行28-31

; 文字列描画マクロ: 行, 列, ラベル
.macro DRAW row, col, label
    lda #<label
    sta ptr0
    lda #>label
    sta ptr0+1
    lda #>(BG_NT_ADDR + row*32 + col)
    ldy #<(BG_NT_ADDR + row*32 + col)
    jsr draw_string
.endmacro

.segment "CODE"

; ------------------------------------------------------------
; タイトル
; ------------------------------------------------------------
.proc state_title_enter
    lda #STATE_TITLE
    sta game_state
    lda #0
    sta menu_sel
    jsr ppu_rendering_off
    lda #>BG_NT_ADDR
    jsr clear_nametable
    lda #<title_attr_table
    sta ptr0
    lda #>title_attr_table
    sta ptr0+1
    jsr ppu_write_attr_table
    DRAW  4,  4, str_rule
    DRAW  6,  5, str_title1
    DRAW  8,  4, str_rule
    DRAW 10,  4, str_title2
    DRAW 14, 13, str_menu0
    DRAW 16, 13, str_menu1
    DRAW 18, 13, str_menu2
    DRAW 22,  2, str_title3
    DRAW 24,  5, str_title4
    DRAW 27,  6, str_title5
    jsr draw_cursor
    jsr build_oam
    jsr ppu_wait_vblank_start
    jsr ppu_oam_dma
    jsr ppu_rendering_on
    lda #<bgm_title_desc
    ldy #>bgm_title_desc
    jsr sound_play_bgm
    rts
.endproc

; draw_cursor - メニューカーソルを描く (描画OFF前提)。破壊: A, X, Y
.proc draw_cursor
    lda #' '
    sta calc_tmp
    lda #14
    sta calc_y
@clear:
    lda calc_y
    lsr a
    lsr a
    lsr a
    clc
    adc #>BG_NT_ADDR
    sta target_x
    lda PPUSTATUS
    lda target_x
    sta PPUADDR
    lda calc_y
    asl a
    asl a
    asl a
    asl a
    asl a
    clc
    adc #11
    sta PPUADDR
    lda calc_tmp
    sta PPUDATA
    lda calc_y
    clc
    adc #2
    sta calc_y
    cmp #20
    bcc @clear
    lda menu_sel
    asl a
    clc
    adc #14
    sta calc_y
    lda calc_y
    lsr a
    lsr a
    lsr a
    clc
    adc #>BG_NT_ADDR
    sta target_x
    lda PPUSTATUS
    lda target_x
    sta PPUADDR
    lda calc_y
    asl a
    asl a
    asl a
    asl a
    asl a
    clc
    adc #11
    sta PPUADDR
    lda #'>'
    sta PPUDATA
    rts
.endproc

.proc state_title_loop
@loop:
    jsr common_init
    lda pad1_pressed
    and #BTN_UP
    beq @notUp
    lda menu_sel
    beq @wrapUp
    dec menu_sel
    jmp @redraw
@wrapUp:
    lda #2
    sta menu_sel
    jmp @redraw
@notUp:
    lda pad1_pressed
    and #BTN_DOWN
    beq @notDown
    inc menu_sel
    lda menu_sel
    cmp #3
    bcc @redraw
    lda #0
    sta menu_sel
@redraw:
    lda #<sfx_cursor_desc
    ldy #>sfx_cursor_desc
    jsr sound_play_sfx
    jsr ppu_rendering_off
    jsr draw_cursor
    jsr ppu_rendering_on
@notDown:
    lda pad1_pressed
    and #(BTN_A | BTN_START)
    beq @close
    lda #<sfx_pickup_desc
    ldy #>sfx_pickup_desc
    jsr sound_play_sfx
    lda menu_sel
    cmp #2
    beq @help
    sta difficulty
    ; シードは開始時刻のフレームカウンタ
    lda frame_counter
    sta seed_lo
    eor #$A5
    sta seed_hi
    lda seed_lo
    jsr rng_init
    jsr rogue_new_game
    jsr enter_game
    jsr common_close
    jmp state_game_loop
@help:
    lda #1
    sta help_from_title
    jsr enter_help
    jsr common_close
    jmp state_help_loop
@close:
    jsr build_oam
    jsr common_close
    jmp @loop
.endproc

; ------------------------------------------------------------
; ヘルプ
; ------------------------------------------------------------
.proc enter_help
    lda #STATE_HELP
    sta game_state
    jsr ppu_rendering_off
    lda #>BG_NT_ADDR
    jsr clear_nametable
    lda #<help_attr_table
    sta ptr0
    lda #>help_attr_table
    sta ptr0+1
    jsr ppu_write_attr_table
    DRAW  1, 10, str_help1
    DRAW  3,  4, str_rule
    DRAW  5,  2, str_help2
    DRAW  7,  2, str_help3
    DRAW  9,  2, str_help4
    DRAW 11,  2, str_help5
    DRAW 13,  2, str_help6
    DRAW 15,  2, str_help7
    DRAW 17,  2, str_help8
    DRAW 20,  2, str_help9
    DRAW 22,  2, str_help10
    DRAW 24,  2, str_help11
    DRAW 26,  2, str_help12
    DRAW 28,  8, str_help13
    jsr build_oam
    jsr ppu_wait_vblank_start
    jsr ppu_oam_dma
    jsr ppu_rendering_on
    rts
.endproc

.proc state_help_loop
@loop:
    jsr common_init
    lda pad1_pressed
    beq @close
    lda help_from_title
    beq @backGame
    jsr state_title_enter
    jsr common_close
    jmp state_title_loop
@backGame:
    jsr enter_game_redraw
    jsr common_close
    jmp state_game_loop
@close:
    jsr build_oam
    jsr common_close
    jmp @loop
.endproc

; ------------------------------------------------------------
; マップ (SELECT、ターン消費なし、任意のボタンで戻る)
; ------------------------------------------------------------
.proc enter_map
    lda #STATE_MAP
    sta game_state
    jsr ppu_rendering_off
    jsr rogue_draw_map
    jsr build_oam
    jsr ppu_wait_vblank_start
    jsr ppu_oam_dma
    jsr ppu_rendering_on
    rts
.endproc

.proc state_map_loop
@loop:
    jsr common_init
    lda pad1_pressed
    beq @close
    jsr enter_game_redraw
    jsr common_close
    jmp state_game_loop
@close:
    jsr build_oam
    jsr common_close
    jmp @loop
.endproc

; ------------------------------------------------------------
; ゲーム
; ------------------------------------------------------------
.proc enter_game
    lda #STATE_GAME
    sta game_state
    jsr ppu_rendering_off
    jsr rogue_draw_screen
    jsr build_oam
    jsr ppu_wait_vblank_start
    jsr ppu_oam_dma
    jsr ppu_rendering_on
    lda depth
    cmp #5
    bcs @boss
    lda #<bgm_dungeon_desc
    ldy #>bgm_dungeon_desc
    jsr sound_play_bgm
    ; DQ1式: 1階降りるごとに短3度(3半音)低く、テンポも1tick遅く
    lda depth
    sec
    sbc #1
    sta bgm_transpose
    asl a
    clc
    adc bgm_transpose   ; (depth-1)*3
    sta bgm_transpose
    lda depth
    clc
    adc #8              ; 9+(depth-1)
    sta snd1ch_note_ticks
    sta snd2ch_note_ticks
    rts
@boss:
    lda #<bgm_boss_desc
    ldy #>bgm_boss_desc
    jsr sound_play_bgm
    rts
.endproc

.proc enter_game_redraw
    lda #STATE_GAME
    sta game_state
    jsr ppu_rendering_off
    jsr rogue_draw_screen
    jsr build_oam
    jsr ppu_wait_vblank_start
    jsr ppu_oam_dma
    jsr ppu_rendering_on
    rts
.endproc

.proc state_game_loop
@loop:
    jsr common_init
    ; 終了判定
    lda game_over_flag
    beq @notOver
    jmp @toEnd
@notOver:
    lda clear_flag
    beq @notClear
    jmp @toEnd
@notClear:
    lda hud_dirty
    cmp #1
    bne @noPrep
    jsr hud_prepare
@noPrep:
    ; 全画面再描画が必要なら描き直す
    lda full_redraw
    beq @input
    jsr enter_game_redraw
@input:
    lda pad1_pressed
    and #BTN_START
    beq @notStart
    jsr enter_pause
    jsr common_close
    jmp state_pause_loop
@notStart:
    lda pad1_pressed
    and #BTN_SELECT
    beq @notSelect
    jsr enter_map
    jsr common_close
    jmp state_map_loop
@notSelect:
    lda pad1_pressed
    and #BTN_B
    beq @notB
    jsr rogue_use_potion
    jmp @afterTurn
@notB:
    lda pad1_pressed
    and #BTN_A
    beq @move
    jsr rogue_descend_check
    bne @descended
    jsr rogue_wait_turn
    jmp @afterTurn
@descended:
    jsr enter_game
    jmp @afterTurn
@move:
    ; 旋回 (ターン消費なし)
    lda pad1_pressed
    and #BTN_LEFT
    beq @notTurnL
    lda player_dir
    sec
    sbc #1
    and #3
    sta player_dir
    jsr compute_visible
    lda #1
    sta full_redraw
    jmp @close
@notTurnL:
    lda pad1_pressed
    and #BTN_RIGHT
    beq @notTurnR
    lda player_dir
    clc
    adc #1
    and #3
    sta player_dir
    jsr compute_visible
    lda #1
    sta full_redraw
    jmp @close
@notTurnR:
    ; 前進/後退 (押した瞬間、または保持で繰り返し)
    lda pad1
    and #(BTN_UP | BTN_DOWN)
    beq @noDir
    lda pad1_pressed
    and #(BTN_UP | BTN_DOWN)
    beq @held
    lda #14
    sta move_timer
    jmp @doMove
@held:
    lda move_timer
    beq @repeat
    dec move_timer
    jmp @close
@repeat:
    lda #7
    sta move_timer
@doMove:
    lda #0
    sta calc_dx
    sta calc_dy
    lda player_dir
    cmp #0
    bne @dir1
    lda #$FF
    sta calc_dy
    jmp @backChk
@dir1:
    cmp #1
    bne @dir2
    lda #1
    sta calc_dx
    jmp @backChk
@dir2:
    cmp #2
    bne @dir3
    lda #1
    sta calc_dy
    jmp @backChk
@dir3:
    lda #$FF
    sta calc_dx
@backChk:
    lda pad1
    and #BTN_DOWN
    beq @fwd
    lda calc_dx
    eor #$FF
    clc
    adc #1
    sta calc_dx
    lda calc_dy
    eor #$FF
    clc
    adc #1
    sta calc_dy
@fwd:
    jsr rogue_try_move
    jmp @afterTurn
@noDir:
    lda #0
    sta move_timer
    jmp @close
@afterTurn:
    lda game_over_flag
    bne @toEnd
    lda clear_flag
    bne @toEnd
@close:
    jsr build_oam
    jsr common_close
    jmp @loop
@toEnd:
    jsr enter_end
    jsr common_close
    jmp state_end_loop
.endproc

; ------------------------------------------------------------
; ステータス (ポーズ)
; ------------------------------------------------------------
.proc enter_pause
    lda #STATE_PAUSE
    sta game_state
    jsr ppu_rendering_off
    lda #>BG_NT_ADDR
    jsr clear_nametable
    lda #<pause_attr_table
    sta ptr0
    lda #>pause_attr_table
    sta ptr0+1
    jsr ppu_write_attr_table
    DRAW  4,  4, str_rule
    DRAW  6, 13, str_status
    DRAW  8,  4, str_rule
    DRAW 12,  7, str_depth
    DRAW 14,  7, str_level
    DRAW 20,  6, str_pause1
    DRAW 22,  4, str_pause2
    DRAW 24,  4, str_rule
    ; 数値 (depth / level) を直接書く
    lda PPUSTATUS
    lda #>(BG_NT_ADDR + 12*32 + 23)
    sta PPUADDR
    lda #<(BG_NT_ADDR + 12*32 + 23)
    sta PPUADDR
    lda depth
    clc
    adc #'0'
    sta PPUDATA
    lda PPUSTATUS
    lda #>(BG_NT_ADDR + 14*32 + 23)
    sta PPUADDR
    lda #<(BG_NT_ADDR + 14*32 + 23)
    sta PPUADDR
    lda player_level
    cmp #10
    bcc @oneDigit
    lda #'1'
    sta PPUDATA
    lda player_level
    sec
    sbc #10
    clc
    adc #'0'
    sta PPUDATA
    jmp @done
@oneDigit:
    clc
    adc #'0'
    sta PPUDATA
@done:
    jsr build_oam
    jsr ppu_wait_vblank_start
    jsr ppu_oam_dma
    jsr ppu_rendering_on
    rts
.endproc

.proc state_pause_loop
@loop:
    jsr common_init
    lda pad1_pressed
    and #BTN_START
    beq @notStart
    jsr enter_game_redraw
    jsr common_close
    jmp state_game_loop
@notStart:
    lda pad1_pressed
    and #BTN_SELECT
    beq @close
    jsr state_title_enter
    jsr common_close
    jmp state_title_loop
@close:
    jsr build_oam
    jsr common_close
    jmp @loop
.endproc

; ------------------------------------------------------------
; 終了
; ------------------------------------------------------------
.proc enter_end
    lda #STATE_END
    sta game_state
    ; ハイスコア更新
    lda score_hi
    cmp hiscore_hi
    bcc @draw
    bne @update
    lda score_lo
    cmp hiscore_lo
    bcc @draw
@update:
    lda score_lo
    sta hiscore_lo
    lda score_hi
    sta hiscore_hi
@draw:
    jsr ppu_rendering_off
    lda #>BG_NT_ADDR
    jsr clear_nametable
    lda clear_flag
    beq @dead
    lda #<end_clear_attr
    sta ptr0
    lda #>end_clear_attr
    sta ptr0+1
    jsr ppu_write_attr_table
    DRAW  6,  4, str_rule
    DRAW  8,  4, str_clear
    DRAW 10,  4, str_rule
    jmp @rest
@dead:
    lda #<end_dead_attr
    sta ptr0
    lda #>end_dead_attr
    sta ptr0+1
    jsr ppu_write_attr_table
    DRAW  6,  4, str_rule
    DRAW  8,  4, str_dead
    DRAW 10,  4, str_rule
@rest:
    DRAW 14,  7, str_depth
    DRAW 16,  7, str_level
    DRAW 20, 10, str_end1
    lda PPUSTATUS
    lda #>(BG_NT_ADDR + 14*32 + 23)
    sta PPUADDR
    lda #<(BG_NT_ADDR + 14*32 + 23)
    sta PPUADDR
    lda depth
    clc
    adc #'0'
    sta PPUDATA
    lda PPUSTATUS
    lda #>(BG_NT_ADDR + 16*32 + 23)
    sta PPUADDR
    lda #<(BG_NT_ADDR + 16*32 + 23)
    sta PPUADDR
    lda player_level
    cmp #10
    bcc @oneDigit
    lda #'1'
    sta PPUDATA
    lda player_level
    sec
    sbc #10
    clc
    adc #'0'
    sta PPUDATA
    jmp @done
@oneDigit:
    clc
    adc #'0'
    sta PPUDATA
@done:
    jsr build_oam
    jsr ppu_wait_vblank_start
    jsr ppu_oam_dma
    jsr ppu_rendering_on
    lda #<bgm_end_desc
    ldy #>bgm_end_desc
    jsr sound_play_bgm
    rts
.endproc

.proc state_end_loop
@loop:
    jsr common_init
    lda pad1_pressed
    and #(BTN_A | BTN_START)
    beq @close
    jsr state_title_enter
    jsr common_close
    jmp state_title_loop
@close:
    jsr build_oam
    jsr common_close
    jmp @loop
.endproc
