; ============================================================
; ram.s - RAM変数の実体 (.res による確保)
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

; ---- 共有スクラッチポインタ ----
ptr0: .res 2
.exportzp ptr0

; ---- PPU転送・文字列描画 ----
clear_nametable_page: .res 1
draw_string_addr_hi:  .res 1
.exportzp clear_nametable_page, draw_string_addr_hi

; ---- 描画(OAM構築) ----
oam_index:    .res 1
oam_put_tile: .res 1
oam_put_x:    .res 1
oam_put_attr: .res 1
draw_pad_x:   .res 1
draw_pad_cnt: .res 1
.exportzp oam_index, oam_put_tile, oam_put_x, oam_put_attr
.exportzp draw_pad_x, draw_pad_cnt

; ---- ゲーム進行・スコア ----
score_lo:       .res 1
score_hi:       .res 1
hiscore_lo:     .res 1
hiscore_hi:     .res 1
stage_num:      .res 1
stage_idx:      .res 1
stage_speed:    .res 1
lives:          .res 1
combo:          .res 1
bricks_left:    .res 1
hud_dirty:      .res 1
hud_copy_idx:   .res 1
title_blink_idx: .res 1
score_add_lo:   .res 1
score_add_hi:   .res 1
add_score_loop: .res 1
state_timer:    .res 1
.exportzp score_lo, score_hi, hiscore_lo, hiscore_hi
.exportzp stage_num, stage_idx, stage_speed, lives, combo
.exportzp bricks_left, hud_dirty, hud_copy_idx, title_blink_idx
.exportzp score_add_lo, score_add_hi, add_score_loop, state_timer

; ---- パドル・ボール ----
paddle_x:       .res 1
paddle_w:       .res 1
paddle_tiles:   .res 1
paddle_max_x:   .res 1
wide_timer:     .res 1
ball_stuck:     .res 1
ball_x_lo:      .res 1
ball_x_hi:      .res 1
ball_y_lo:      .res 1
ball_y_hi:      .res 1
ball_vx_lo:     .res 1
ball_vx_hi:     .res 1
ball_vy_lo:     .res 1
ball_vy_hi:     .res 1
ball_speed_lvl: .res 1
ball_old_x:     .res 1
ball_old_y:     .res 1
paddle_hit_dx:  .res 1
.exportzp paddle_x, paddle_w, paddle_tiles, paddle_max_x, wide_timer
.exportzp ball_stuck, ball_x_lo, ball_x_hi, ball_y_lo, ball_y_hi
.exportzp ball_vx_lo, ball_vx_hi, ball_vy_lo, ball_vy_hi
.exportzp ball_speed_lvl, ball_old_x, ball_old_y, paddle_hit_dx

; ---- ブロック処理 ----
brick_px:      .res 1
brick_py:      .res 1
brick_row:     .res 1
brick_col:     .res 1
brick_idx:     .res 1
brick_hp:      .res 1
brick_nt_hi:   .res 1
brick_nt_lo:   .res 1
stage_draw_r:  .res 1
stage_draw_c:  .res 1
stage_draw_i:  .res 1
.exportzp brick_px, brick_py, brick_row, brick_col, brick_idx, brick_hp
.exportzp brick_nt_hi, brick_nt_lo
.exportzp stage_draw_r, stage_draw_c, stage_draw_i

; ---- パワーアップ・エフェクト ----
pwr_active:  .res 1
pwr_x:       .res 1
pwr_y:       .res 1
spark_timer: .res 1
spark_x:     .res 1
spark_y:     .res 1
.exportzp pwr_active, pwr_x, pwr_y, spark_timer, spark_x, spark_y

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

; ---- サウンドエンジン: DTMF(dtmf.s) ----
dtmf_play_ptr_lo: .res 1
dtmf_ptr:         .res 2
dtmf_pos:         .res 1
dtmf_tick:        .res 1
dtmf_active:      .res 1
dtmf_sounding:    .res 1
.exportzp dtmf_play_ptr_lo, dtmf_ptr, dtmf_pos, dtmf_tick, dtmf_active, dtmf_sounding

; ---- サウンドエンジン: モールス(morse.s) ----
morse_play_ptr_lo: .res 1
morse_ptr:         .res 2
morse_pos:         .res 1
morse_tick:        .res 1
morse_suppress:    .res 1
morse_active:      .res 1
morse_sounding:    .res 1
morse_code:        .res 1
morse_count:       .res 1
.exportzp morse_play_ptr_lo, morse_ptr, morse_pos, morse_tick, morse_suppress
.exportzp morse_active, morse_sounding, morse_code, morse_count

; ---- サウンド窓口(sound.s) ----
bgm_title_ptr:     .res 2
sfx_title_ptr:     .res 2
dtmf_title_ptr:    .res 2
morse_title_ptr:   .res 2
sfx_priority:      .res 1
noise_timer:       .res 1
noise_type:        .res 1
noise_volume:      .res 1
noise_volume_init: .res 1
noise_fade_acc:    .res 1
sound_desc_ptr:    .res 2
sound_score_lo:    .res 1
.exportzp bgm_title_ptr, sfx_title_ptr, dtmf_title_ptr, morse_title_ptr
.exportzp sfx_priority, sound_desc_ptr, sound_score_lo
.exportzp noise_timer, noise_type, noise_volume, noise_volume_init, noise_fade_acc

; ---- 数値変換(num.s) ----
num_value_lo: .res 1
num_value_hi: .res 1
num_digit:    .res 1
.exportzp num_value_lo, num_value_hi, num_digit

; ---- math.s / vram_queue.s ----
abs_diff_b:          .res 1
vram_queue_count:    .res 1
vram_queue_put_hi:   .res 1
vram_queue_put_lo:   .res 1
vram_queue_put_tile: .res 1
.exportzp abs_diff_b
.exportzp vram_queue_count, vram_queue_put_hi, vram_queue_put_lo, vram_queue_put_tile

; ---- 乱数生成(rng.s) ----
rng_index256:  .res 1
rng_index255:  .res 1
rng_value256:  .res 1
rng_init_seed: .res 1
.exportzp rng_index256, rng_index255, rng_value256, rng_init_seed

; ---- シャドウOAM ----
.segment "OAM_BUF_SEG"
OAM_BUF: .res 256
.export OAM_BUF

; ---- 一般RAM ----
.segment "BSS"
vram_queue_hi:   .res VRAM_QUEUE_MAX
vram_queue_lo:   .res VRAM_QUEUE_MAX
vram_queue_tile: .res VRAM_QUEUE_MAX
num_buf:         .res 6
bricks:          .res BRICK_COUNT_MAX
.export vram_queue_hi, vram_queue_lo, vram_queue_tile
.export num_buf
.export bricks
