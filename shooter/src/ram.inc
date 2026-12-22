; ============================================================
; ram.inc - RAM変数の参照宣言と説明 (実体はram.sで.resにより確保)
; ============================================================

; ---- ゼロページ ----

; ---- 状態・同期 ----
.importzp game_state
.importzp frame_counter
.importzp lag_count
.importzp sync_flags

; ---- 入力 ----
.importzp pad1
.importzp pad1_prev
.importzp pad1_pressed

; ---- 共有スクラッチ ----
.importzp ptr0           ; +0/+1 16bitスクラッチポインタ(例外として共有)

; ---- 用途専用変数(doc/CONVENTIONS.md) ----
.importzp spawn_x
.importzp spawn_y
.importzp spawn_vx
.importzp spawn_vy
.importzp spawn_tile
.importzp spawn_type
.importzp boss_damage_amount
.importzp boss_loop_index
.importzp boss_spawn_x
.importzp draw_loop_index
.importzp draw_sprite_x
.importzp aimed_abs_dx
.importzp aimed_sign_x
.importzp aimed_sign_y
.importzp eb_calc_v
.importzp eb_calc_int
.importzp eb_calc_frac
.importzp en_loop_index
.importzp collision_loop_index
.importzp it_saved_index
.importzp hud_bar_filled
.importzp hud_bar_lo
.importzp hud_bar_hi
.importzp hud_bar2_lo
.importzp hud_bar2_hi
.importzp score_add_value
.importzp score_add_hundreds
.importzp scroll_row_num
.importzp scroll_wall_width
.importzp scroll_addr_hi
.importzp scroll_addr_lo
.importzp scroll_init_row
.importzp scroll_prev_coarse_y
.importzp scroll_gen_count
.importzp wave_next_wait
.importzp wave_enemy_type
.importzp wave_spawn_x
.importzp wave_spawn_count
.importzp ppu_bg_color_value

; ---- PPU転送・文字列描画 ----
.importzp clear_nametable_page
.importzp draw_string_addr_hi

; ---- 描画(OAM構築) ----
.importzp oam_index
.importzp oam_put_tile
.importzp oam_put_x
.importzp oam_put_attr

; ---- 乱数 ----
.importzp rng_index256, rng_index255, rng_value256, rng_init_seed

; ---- スクロール ----
.importzp scroll_y
.importzp scroll_sub
.importzp scroll_speed
.importzp scroll_row_pending   ; bit7=1でVBlank中にrow_bufを転送
.importzp scroll_row_target    ; 転送先ネームテーブル行(0..29)

; ---- ゲーム進行・HUD ----
.importzp game_phase           ; PHASE_PLAY / WARNING / BOSS / CLEAR
.importzp stage_num            ; 0=Stage1, 1=Stage2, 2=Stage3
.importzp stage_disp           ; 表示用ステージ番号(1..99)
.importzp loop_count           ; 周回数(0=1周目, 1=2周目...)
.importzp stage_timer_lo
.importzp stage_timer_hi
.importzp phase_timer
.importzp hud_dirty            ; 非0でNMI中にHUD行0を更新
.importzp boss_hud_dirty       ; 非0でNMI中にHUD行1のボスバーを更新
.importzp flash_timer          ; 画面フラッシュ残りフレーム
.importzp bgm_title_ptr    ; +0/+1 - 再生中BGMのタイトル文字列へのポインタ
.importzp sfx_title_ptr    ; +0/+1 - 再生中SFXのタイトル文字列へのポインタ
.importzp sound_desc_ptr   ; sound_play_*専用: 譜面記述子へのポインタ(+0/+1)
.importzp sound_score_lo   ; sound_play_*専用: 譜面アドレス下位byteの保持
.importzp abs_diff_b       ; abs_diff専用: 引数(減数)
.importzp sfx_priority             ; 現在のPulse2 SFX優先度(0=なし, 1=shot, 2=hit, 3=important)

; ---- プレイヤー ----
.importzp player_x
.importzp player_y
.importzp player_lives
.importzp player_bombs
.importzp player_power
.importzp player_fire_cd
.importzp player_invuln
.importzp player_alive

; ---- ボス ----
.importzp boss_active
.importzp boss_type            ; 0/1/2
.importzp boss_x               ; 左上X(幅40px → 0..215)
.importzp boss_y               ; 左上Y(高16px → 16..180)
.importzp boss_vx              ; 符号付き速度
.importzp boss_hp
.importzp boss_max_hp
.importzp boss_timer
.importzp boss_fire_cd
.importzp boss_flash
.importzp boss_phase
.importzp boss_target_y

; ---- ノイズSFX ----
.importzp noise_timer
.importzp noise_type

; ---- 敵ウェーブ制御 ----
.importzp wave_idx
.importzp wave_wait

; ---- タイトル・コンフィグ・ゲームオーバー ----
.importzp title_menu_sel
.importzp cfg_menu_sel
.importzp cfg_dirty
.importzp config_lives
.importzp config_bombs
.importzp go_wait
.importzp new_record

; ---- サウンドエンジン: BGM 1ch(snd_1ch.s) ----
.importzp snd1ch_play_ptr_lo
.importzp snd1ch_ptr
.importzp snd1ch_pos
.importzp snd1ch_base_hi
.importzp snd1ch_tick
.importzp snd1ch_note_ticks
.importzp snd1ch_suppress
.importzp snd1ch_active
.importzp snd1ch_connected
.importzp snd1ch_prev_note

; ---- サウンドエンジン: BGM 2ch(snd_2ch.s) ----
.importzp snd2ch_play_ptr_lo
.importzp snd2ch_ptr
.importzp snd2ch_pos
.importzp snd2ch_base_hi
.importzp snd2ch_tick
.importzp snd2ch_note_ticks
.importzp snd2ch_suppress
.importzp snd2ch_active
.importzp snd2ch_connected
.importzp snd2ch_prev_note

; ---- サウンドエンジン: SFX(sfx.s) ----
.importzp sfx_play_ptr_lo
.importzp sfx_ptr
.importzp sfx_pos
.importzp sfx_base_hi
.importzp sfx_tick
.importzp sfx_note_ticks
.importzp sfx_suppress
.importzp sfx_active
.importzp sfx_connected
.importzp sfx_prev_note

; ---- シャドウOAM ($0200-$02FF) ----
.import OAM_BUF

; ---- 一般RAM (BSS) ----
; スコア (6桁 unpacked BCD: [0]=十万の位 .. [5]=一の位)
.import score_bcd
.import hiscore_bcd

; スクロール行バッファ
.import scroll_row_tiles
.import scroll_row_attrs

; 自機弾プール (MAX_PBULLETS=12)
.import pb_active, pb_x, pb_y, pb_vx, pb_vy, pb_tile

; 敵プール (MAX_ENEMIES=8)
.import en_active, en_type, en_x, en_y, en_vx, en_vy, en_hp, en_timer, en_flash, en_phase

; 敵弾プール (MAX_EBULLETS=16) - 4.4固定小数点速度
.import eb_active, eb_x, eb_y, eb_x_frac, eb_y_frac, eb_vx, eb_vy, eb_tile

; 爆発プール (MAX_EXPLOSIONS=8)
.import ex_active, ex_x, ex_y, ex_timer

; アイテムプール (MAX_ITEMS=4)
.import it_active, it_type, it_x, it_y, it_timer
