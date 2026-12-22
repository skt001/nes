; ============================================================
; ram.s - RAM変数の実体 (.res による確保、アドレスはld65が自動割当)
;
; セグメント単位でld65に確保させることで、同一セグメント内で重複
; しないアドレスが保証される(手動で直接指定すると、変数を追加する
; たびに空きアドレスを目視で確認する必要があり、指定を誤ると別の
; 変数と同じアドレスに重なる。重なると片方の値が意図せずもう片方の
; 処理に使われる)。
;
; 各変数の意味・使い方はram.inc側に書く(説明の持ち主はram.incのみ)。
; ここでは実体の確保とexport/exportzpのみを行い、見出しと並び順は
; ram.incと同じにそろえる。変数を足すときは、この節に.resと
; exportzpを、ram.incの同じ節に宣言と説明を書く。
; ============================================================

.include "constants.inc"

; ---- ゼロページ ----
; ゼロページに置く理由がある変数(ptr0は(indirect),Yで使うため
; ゼロページ必須、それ以外は単に高速・省バイトなアドレッシングを
; 使うため)をここへ集める。exportzp/importzp で結ぶことで、参照側の
; ファイルでもゼロページ用の短い命令が生成される。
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

; ---- サンプル状態(state_game.s) ----
pd_axis_x: .res 1
pd_axis_y: .res 1
pd_dir: .res 1
pd_color_a: .res 1
pd_color_b: .res 1
pd_next_a: .res 1
pd_next_b: .res 1
pd_fall_timer: .res 1
pd_repeat: .res 1
pd_over: .res 1
pd_score_lo: .res 1
pd_score_hi: .res 1
pd_chain: .res 1
pd_erased: .res 1
pd_try_x: .res 1
pd_try_y: .res 1
pd_try_dir: .res 1
pd_sub_x: .res 1
pd_sub_y: .res 1
pd_cell_x: .res 1
pd_cell_y: .res 1
pd_group_color: .res 1
pd_group_count: .res 1
pd_stack_ptr: .res 1
pd_scan_i: .res 1
pd_grav_col: .res 1
pd_grav_row: .res 1
pd_grav_write: .res 1
pd_draw_i: .res 1
pd_score_work_lo: .res 1
pd_score_work_hi: .res 1
pd_digit: .res 1
.exportzp pd_axis_x, pd_axis_y, pd_dir, pd_color_a, pd_color_b, pd_next_a, pd_next_b, pd_fall_timer, pd_repeat, pd_over, pd_score_lo, pd_score_hi, pd_chain, pd_erased, pd_try_x, pd_try_y, pd_try_dir, pd_sub_x, pd_sub_y, pd_cell_x, pd_cell_y, pd_group_color, pd_group_count, pd_stack_ptr, pd_scan_i, pd_grav_col, pd_grav_row, pd_grav_write, pd_draw_i, pd_score_work_lo, pd_score_work_hi, pd_digit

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
.exportzp oam_index, oam_put_tile, oam_put_x, oam_put_attr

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

; ---- サウンド窓口(sound.s) ----
bgm_title_ptr:  .res 2
sfx_title_ptr:  .res 2
sfx_priority:   .res 1
noise_timer:    .res 1
noise_type:     .res 1
sound_desc_ptr: .res 2
sound_score_lo: .res 1
.exportzp bgm_title_ptr, sfx_title_ptr, sfx_priority, sound_desc_ptr, sound_score_lo
.exportzp noise_timer, noise_type

; ---- math.s / vram_queue.s ----
abs_diff_b: .res 1
.exportzp abs_diff_b
vram_queue_count:       .res 1
vram_queue_put_hi:      .res 1
vram_queue_put_lo:      .res 1
vram_queue_put_tile:    .res 1
.exportzp vram_queue_count, vram_queue_put_hi, vram_queue_put_lo, vram_queue_put_tile

; ---- 乱数生成(rng.s) ----
rng_index256:  .res 1
rng_index255:  .res 1
rng_value256:  .res 1
rng_init_seed: .res 1
.exportzp rng_index256, rng_index255, rng_value256, rng_init_seed

; ---- シャドウOAM ----
; OAMDMA(nmi.s)は書き込み先ページの上位byteしか指定しないため、
; $xx00に256byteぴったり収まる専用セグメント(nrom256.cfg参照)へ
; 固定で割り当てている。ここだけはld65の自動詰め込みの対象外。
.segment "OAM_BUF_SEG"
OAM_BUF: .res 256
.export OAM_BUF

; ---- 一般RAM ----
.segment "BSS"
vram_queue_hi:   .res VRAM_QUEUE_MAX
vram_queue_lo:   .res VRAM_QUEUE_MAX
vram_queue_tile: .res VRAM_QUEUE_MAX
.export vram_queue_hi, vram_queue_lo, vram_queue_tile

.segment "BSS"
pd_field: .res 72
pd_mark: .res 72
pd_stack: .res 72
.export pd_field, pd_mark, pd_stack
