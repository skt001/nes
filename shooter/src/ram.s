; ============================================================
; ram.s - RAM変数の実体 (.res による確保、アドレスはld65が自動割当)
; ============================================================

.include "constants.inc"

.segment "ZEROPAGE"

; ---- 状態・同期 ----
game_state:    .res 1
frame_counter: .res 1
lag_count:     .res 1
sync_flags:    .res 1
.exportzp game_state, frame_counter, lag_count, sync_flags

; ---- 入力 ----
pad1:         .res 1
pad1_prev:    .res 1
pad1_pressed: .res 1
.exportzp pad1, pad1_prev, pad1_pressed

; ---- 共有スクラッチ ----
ptr0: .res 2
spawn_x: .res 1
spawn_y: .res 1
spawn_vx: .res 1
spawn_vy: .res 1
spawn_tile: .res 1
spawn_type: .res 1
boss_damage_amount: .res 1
boss_loop_index: .res 1
boss_spawn_x: .res 1
draw_loop_index: .res 1
draw_sprite_x: .res 1
aimed_abs_dx: .res 1
aimed_sign_x: .res 1
aimed_sign_y: .res 1
eb_calc_v: .res 1
eb_calc_int: .res 1
eb_calc_frac: .res 1
en_loop_index: .res 1
collision_loop_index: .res 1
it_saved_index: .res 1
hud_bar_filled: .res 1
hud_bar_lo: .res 1
hud_bar_hi: .res 1
hud_bar2_lo: .res 1
hud_bar2_hi: .res 1
score_add_value: .res 1
score_add_hundreds: .res 1
scroll_row_num: .res 1
scroll_wall_width: .res 1
scroll_addr_hi: .res 1
scroll_addr_lo: .res 1
scroll_init_row: .res 1
scroll_prev_coarse_y: .res 1
scroll_gen_count: .res 1
wave_next_wait: .res 1
wave_enemy_type: .res 1
wave_spawn_x: .res 1
wave_spawn_count: .res 1
ppu_bg_color_value: .res 1
.exportzp ptr0
.exportzp spawn_x, spawn_y, spawn_vx, spawn_vy, spawn_tile, spawn_type
.exportzp boss_damage_amount, boss_loop_index, boss_spawn_x, draw_loop_index, draw_sprite_x, aimed_abs_dx
.exportzp aimed_sign_x, aimed_sign_y, eb_calc_v, eb_calc_int, eb_calc_frac, en_loop_index
.exportzp collision_loop_index, it_saved_index, hud_bar_filled, hud_bar_lo, hud_bar_hi, hud_bar2_lo
.exportzp hud_bar2_hi, score_add_value, score_add_hundreds, scroll_row_num, scroll_wall_width, scroll_addr_hi
.exportzp scroll_addr_lo, scroll_init_row, scroll_prev_coarse_y, scroll_gen_count, wave_next_wait, wave_enemy_type
.exportzp wave_spawn_x, wave_spawn_count, ppu_bg_color_value

; ---- PPU転送・文字列描画 ----
clear_nametable_page: .res 1
draw_string_addr_hi:  .res 1
.exportzp clear_nametable_page, draw_string_addr_hi

; ---- 描画(OAM構築) ----
oam_index:    .res 1
oam_put_tile: .res 1
oam_put_x:    .res 1
oam_put_attr: .res 1
.exportzp oam_index, oam_put_tile, oam_put_x, oam_put_attr

; ---- 乱数 ----
rng_index256:  .res 1
rng_index255:  .res 1
rng_value256:  .res 1
rng_init_seed: .res 1
.exportzp rng_index256, rng_index255, rng_value256, rng_init_seed

; ---- スクロール ----
scroll_y:           .res 1
scroll_sub:         .res 1
scroll_speed:       .res 1
scroll_row_pending: .res 1
scroll_row_target:  .res 1
.exportzp scroll_y, scroll_sub, scroll_speed, scroll_row_pending, scroll_row_target

; ---- ゲーム進行・HUD ----
game_phase:      .res 1
stage_num:       .res 1
stage_disp:      .res 1
loop_count:      .res 1
stage_timer_lo:  .res 1
stage_timer_hi:  .res 1
phase_timer:     .res 1
hud_dirty:       .res 1
boss_hud_dirty:  .res 1
flash_timer:     .res 1
sfx_priority:        .res 1
bgm_title_ptr:   .res 2
sfx_title_ptr:   .res 2
sound_desc_ptr:  .res 2
sound_score_lo:  .res 1
abs_diff_b:      .res 1
.exportzp bgm_title_ptr, sfx_title_ptr, sound_desc_ptr, sound_score_lo, abs_diff_b
.exportzp game_phase, stage_num, stage_disp, loop_count
.exportzp stage_timer_lo, stage_timer_hi, phase_timer
.exportzp hud_dirty, boss_hud_dirty, flash_timer, sfx_priority

; ---- プレイヤー ----
player_x:       .res 1
player_y:       .res 1
player_lives:   .res 1
player_bombs:   .res 1
player_power:   .res 1
player_fire_cd: .res 1
player_invuln:  .res 1
player_alive:   .res 1
.exportzp player_x, player_y, player_lives, player_bombs
.exportzp player_power, player_fire_cd, player_invuln, player_alive

; ---- ボス ----
boss_active:   .res 1
boss_type:     .res 1
boss_x:        .res 1
boss_y:        .res 1
boss_vx:       .res 1
boss_hp:       .res 1
boss_max_hp:   .res 1
boss_timer:    .res 1
boss_fire_cd:  .res 1
boss_flash:    .res 1
boss_phase:    .res 1
boss_target_y: .res 1
.exportzp boss_active, boss_type, boss_x, boss_y, boss_vx
.exportzp boss_hp, boss_max_hp, boss_timer, boss_fire_cd
.exportzp boss_flash, boss_phase, boss_target_y

; ---- ノイズSFX ----
noise_timer: .res 1
noise_type:  .res 1
.exportzp noise_timer, noise_type

; ---- 敵ウェーブ制御 ----
wave_idx:  .res 1
wave_wait: .res 1
.exportzp wave_idx, wave_wait

; ---- タイトル・コンフィグ・ゲームオーバー ----
title_menu_sel:    .res 1
cfg_menu_sel:      .res 1
cfg_dirty:         .res 1
config_lives:      .res 1
config_bombs:      .res 1
go_wait:           .res 1
new_record:        .res 1
.exportzp title_menu_sel, cfg_menu_sel, cfg_dirty
.exportzp config_lives, config_bombs, go_wait, new_record

; ---- サウンドエンジン: BGM 1ch(snd_1ch.s) ----
snd1ch_play_ptr_lo: .res 1
snd1ch_ptr:         .res 2
snd1ch_pos:         .res 1
snd1ch_base_hi:     .res 1
snd1ch_tick:        .res 1
snd1ch_note_ticks:  .res 1
snd1ch_suppress:    .res 1
snd1ch_active:      .res 1
snd1ch_connected:   .res 1
snd1ch_prev_note:   .res 1
.exportzp snd1ch_play_ptr_lo, snd1ch_ptr, snd1ch_pos, snd1ch_base_hi, snd1ch_tick
.exportzp snd1ch_note_ticks, snd1ch_suppress, snd1ch_active, snd1ch_connected, snd1ch_prev_note

; ---- サウンドエンジン: BGM 2ch(snd_2ch.s) ----
snd2ch_play_ptr_lo: .res 1
snd2ch_ptr:         .res 2
snd2ch_pos:         .res 1
snd2ch_base_hi:     .res 1
snd2ch_tick:        .res 1
snd2ch_note_ticks:  .res 1
snd2ch_suppress:    .res 1
snd2ch_active:      .res 1
snd2ch_connected:   .res 1
snd2ch_prev_note:   .res 1
.exportzp snd2ch_play_ptr_lo, snd2ch_ptr, snd2ch_pos, snd2ch_base_hi, snd2ch_tick
.exportzp snd2ch_note_ticks, snd2ch_suppress, snd2ch_active, snd2ch_connected, snd2ch_prev_note

; ---- サウンドエンジン: SFX(sfx.s) ----
sfx_play_ptr_lo: .res 1
sfx_ptr:         .res 2
sfx_pos:         .res 1
sfx_base_hi:     .res 1
sfx_tick:        .res 1
sfx_note_ticks:  .res 1
sfx_suppress:    .res 1
sfx_active:      .res 1
sfx_connected:   .res 1
sfx_prev_note:   .res 1
.exportzp sfx_play_ptr_lo, sfx_ptr, sfx_pos, sfx_base_hi, sfx_tick, sfx_note_ticks, sfx_suppress
.exportzp sfx_active, sfx_connected, sfx_prev_note

; ---- シャドウOAM ----
.segment "OAM_BUF_SEG"
OAM_BUF: .res 256
.export OAM_BUF

; ---- 一般RAM ----
.segment "BSS"

score_bcd:   .res 6
hiscore_bcd: .res 6
.export score_bcd, hiscore_bcd

scroll_row_tiles: .res 32
scroll_row_attrs: .res 8
.export scroll_row_tiles, scroll_row_attrs

pb_active: .res MAX_PBULLETS
pb_x:      .res MAX_PBULLETS
pb_y:      .res MAX_PBULLETS
pb_vx:     .res MAX_PBULLETS
pb_vy:     .res MAX_PBULLETS
pb_tile:   .res MAX_PBULLETS
.export pb_active, pb_x, pb_y, pb_vx, pb_vy, pb_tile

en_active: .res MAX_ENEMIES
en_type:   .res MAX_ENEMIES
en_x:      .res MAX_ENEMIES
en_y:      .res MAX_ENEMIES
en_vx:     .res MAX_ENEMIES
en_vy:     .res MAX_ENEMIES
en_hp:     .res MAX_ENEMIES
en_timer:  .res MAX_ENEMIES
en_flash:  .res MAX_ENEMIES
en_phase:  .res MAX_ENEMIES
.export en_active, en_type, en_x, en_y, en_vx, en_vy, en_hp, en_timer, en_flash, en_phase

eb_active: .res MAX_EBULLETS
eb_x:      .res MAX_EBULLETS
eb_y:      .res MAX_EBULLETS
eb_x_frac: .res MAX_EBULLETS
eb_y_frac: .res MAX_EBULLETS
eb_vx:     .res MAX_EBULLETS
eb_vy:     .res MAX_EBULLETS
eb_tile:   .res MAX_EBULLETS
.export eb_active, eb_x, eb_y, eb_x_frac, eb_y_frac, eb_vx, eb_vy, eb_tile

ex_active: .res MAX_EXPLOSIONS
ex_x:      .res MAX_EXPLOSIONS
ex_y:      .res MAX_EXPLOSIONS
ex_timer:  .res MAX_EXPLOSIONS
.export ex_active, ex_x, ex_y, ex_timer

it_active: .res MAX_ITEMS
it_type:   .res MAX_ITEMS
it_x:      .res MAX_ITEMS
it_y:      .res MAX_ITEMS
it_timer:  .res MAX_ITEMS
.export it_active, it_type, it_x, it_y, it_timer
