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

; ---- GLYPH DEPTHS ----
player_x: .res 1
player_y: .res 1
player_hp: .res 1
player_max_hp: .res 1
player_atk: .res 1
player_def: .res 1
player_level: .res 1
player_xp: .res 1
player_gold_lo: .res 1
player_gold_hi: .res 1
player_potions: .res 1
depth: .res 1
turn_lo: .res 1
turn_hi: .res 1
score_lo: .res 1
score_hi: .res 1
hiscore_lo: .res 1
hiscore_hi: .res 1
difficulty: .res 1
seed_lo: .res 1
seed_hi: .res 1
game_over_flag: .res 1
clear_flag: .res 1
msg_id: .res 1
msg_fresh: .res 1
hud_dirty: .res 1
full_redraw: .res 1
menu_sel: .res 1
help_from_title: .res 1
calc_x: .res 1
calc_y: .res 1
calc_dx: .res 1
calc_dy: .res 1
calc_i: .res 1
calc_j: .res 1
calc_k: .res 1
calc_tmp: .res 1
calc_tmp2: .res 1
map_ptr: .res 2
room_count: .res 1
stairs_x: .res 1
stairs_y: .res 1
amulet_x: .res 1
amulet_y: .res 1
boss_index: .res 1
old_player_x: .res 1
old_player_y: .res 1
target_x: .res 1
target_y: .res 1
rng_mod_tmp: .res 1
hud_busy: .res 1
bit_byte: .res 1
bit_mask: .res 1
bfs_nx: .res 1
bfs_ny: .res 1
move_timer: .res 1
noise_timer: .res 1
noise_type: .res 1
.exportzp noise_timer, noise_type
.exportzp move_timer
.exportzp bfs_nx, bfs_ny
.exportzp bit_byte, bit_mask
.exportzp hud_busy
bfs_head: .res 1
bfs_tail: .res 1
bfs_dir: .res 1
bfs_dist_cur: .res 1
.exportzp bfs_head, bfs_tail, bfs_dir, bfs_dist_cur
hud_value_lo: .res 1
hud_value_hi: .res 1
hud_digit: .res 1
.exportzp hud_value_lo, hud_value_hi, hud_digit
; ---- 賢い敵1体のA*探索 ----
smart_index: .res 1
smart_scan_i: .res 1
smart_scan_dx: .res 1
smart_scan_dy: .res 1
smart_scan_dist: .res 1
smart_best_dist: .res 1
astar_open_lo: .res ASTAR_OPEN_MAX
astar_open_hi: .res ASTAR_OPEN_MAX
astar_open_count: .res 1
astar_cur_x: .res 1
astar_cur_y: .res 1
astar_cur_g: .res 1
astar_next_x: .res 1
astar_next_y: .res 1
astar_next_g: .res 1
astar_best_pos: .res 1
astar_best_f: .res 1
astar_dir: .res 1
astar_entry_x: .res 1
astar_entry_y: .res 1
astar_entry_g: .res 1
astar_entry_h: .res 1
astar_entry_f: .res 1
astar_scan_pos: .res 1
astar_parent_dir: .res 1
astar_cell: .res 1
astar_path_steps: .res 1
.exportzp smart_index, smart_scan_i, smart_scan_dx, smart_scan_dy, smart_scan_dist, smart_best_dist
.exportzp astar_open_lo, astar_open_hi, astar_open_count
.exportzp astar_cur_x, astar_cur_y, astar_cur_g, astar_next_x, astar_next_y, astar_next_g
.exportzp astar_best_pos, astar_best_f, astar_dir
.exportzp astar_entry_x, astar_entry_y, astar_entry_g, astar_entry_h, astar_entry_f
.exportzp astar_scan_pos, astar_parent_dir, astar_cell, astar_path_steps
.exportzp player_x, player_y, player_hp, player_max_hp, player_atk, player_def
.exportzp player_level, player_xp, player_gold_lo, player_gold_hi, player_potions, depth
.exportzp turn_lo, turn_hi, score_lo, score_hi, hiscore_lo, hiscore_hi
.exportzp difficulty, seed_lo, seed_hi, game_over_flag, clear_flag, msg_id, msg_fresh
.exportzp hud_dirty, full_redraw, menu_sel, help_from_title, calc_x, calc_y
.exportzp calc_dx, calc_dy, calc_i, calc_j, calc_k, calc_tmp
.exportzp calc_tmp2, map_ptr, room_count, stairs_x, stairs_y, amulet_x
.exportzp amulet_y, boss_index, old_player_x, old_player_y, target_x, target_y
.exportzp rng_mod_tmp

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
bgm_transpose:  .res 1  ; BGM移調量(半音)。ノート番号から引く。DQ1式の階層低下用
bgm_title_ptr:  .res 2
sfx_title_ptr:  .res 2
sfx_priority:   .res 1
sound_desc_ptr: .res 2
sound_score_lo: .res 1
.exportzp bgm_transpose, bgm_title_ptr, sfx_title_ptr, sfx_priority, sound_desc_ptr, sound_score_lo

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

; ---- GLYPH DEPTHS 3D表示(dungeon)用 ZP ----
; 末尾に配置し、既存(rogue)変数のZPアドレスを変えない。
player_dir: .res 1      ; 向き (0=北 1=東 2=南 3=西)
.exportzp player_dir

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

; ---- GLYPH DEPTHS (BSS) ----
.segment "BSS"
hud_num_buf:  .res 48
.export hud_num_buf
map_tiles:    .res MAP_W*MAP_H
map_explored: .res (MAP_W*MAP_H+7)/8
map_visible:  .res (MAP_W*MAP_H+7)/8
map_old_visible: .res (MAP_W*MAP_H+7)/8
room_x:  .res MAX_ROOMS
room_y:  .res MAX_ROOMS
room_w:  .res MAX_ROOMS
room_h:  .res MAX_ROOMS
room_cx: .res MAX_ROOMS
room_cy: .res MAX_ROOMS
ent_x:    .res MAX_ENTITIES
ent_y:    .res MAX_ENTITIES
en_hp:    .res MAX_ENEMIES
bfs_x:    .res 48
bfs_y:    .res 48
bfs_dist: .res 64
.export map_tiles, map_explored, map_visible, map_old_visible
.export room_x, room_y, room_w, room_h, room_cx, room_cy
.export ent_x, ent_y, en_hp
repop_timer:     .res 1
repop_try:       .res 1
hit_flash_index: .res 1
hit_flash_timer: .res 1
spr_i:           .res 1
.export repop_timer, repop_try, hit_flash_index, hit_flash_timer, spr_i
.export bfs_x, bfs_y, bfs_dist

; ---- GLYPH DEPTHS 3D表示(dungeon)用 BSS ----
; 末尾に配置し、既存(rogue)変数のBSSアドレスを変えない。
view_d:    .res 1
view_s:    .res 1
view_i:    .res 1
view_w:    .res 1
view_y:    .res 1
fr_x0:     .res 1
fr_x1:     .res 1
fr_y0:     .res 1
fr_y1:     .res 1
fr_tile:   .res 1
view_wall: .res 1
view_pass: .res 1
seg_x0:    .res 1
seg_x1:    .res 1
seg_y0:    .res 1
seg_y1:    .res 1
.export view_wall, view_pass, seg_x0, seg_x1, seg_y0, seg_y1
.export view_d, view_s, view_i, view_w, view_y, fr_x0, fr_x1, fr_y0, fr_y1, fr_tile

; ---- PHA/PLA置換用の専用一時変数 (BSS) ----
backdrop_tmp:      .res 1  ; 背景色一時退避(ppu.s, NMI専用)
ent_tmp:           .res 1  ; 共通枠ビット合成用(rogue_common.inc)
pickup_tmp:        .res 1  ; アイテム種別一時退避(rogue_turn.inc)
stairs_ptr_save:   .res 2  ; ptr0一時退避(src_dungeon/rogue_draw.inc)
noise_volume:      .res 1  ; 現在のノイズ音量(noise_sfx.s)
noise_volume_init: .res 1  ; 再生開始時のノイズ音量(noise_sfx.s)
noise_fade_acc:    .res 1  ; 直線減衰の誤差蓄積(noise_sfx.s)
.export backdrop_tmp, ent_tmp, pickup_tmp, stairs_ptr_save
.export noise_volume, noise_volume_init, noise_fade_acc
