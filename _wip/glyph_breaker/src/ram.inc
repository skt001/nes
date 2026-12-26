; ============================================================
; ram.inc - RAM変数の参照宣言と説明 (実体はram.s)
; ============================================================

; ---- 状態・同期 ----
.importzp game_state     ; 現在の状態(STATE_*)
.importzp frame_counter  ; NMI通常入場ごとに+1
.importzp lag_count      ; 処理落ちカウンタ
.importzp sync_flags     ; NMI/CPU同期フラグ

; ---- 入力 ----
.importzp pad1           ; 現在の押下状態
.importzp pad1_prev      ; 直前フレームのpad1
.importzp pad1_pressed   ; 新規押下ビット

; ---- 共有スクラッチポインタ ----
.importzp ptr0           ; +0/+1 文字列描画・データ読込用ポインタ

; ---- PPU転送・文字列描画 ----
.importzp clear_nametable_page ; clear_nametable専用
.importzp draw_string_addr_hi  ; draw_string専用

; ---- 描画(OAM構築) ----
.importzp oam_index      ; OAM_BUF書き込みオフセット
.importzp oam_put_tile   ; oam_put_sprite専用
.importzp oam_put_x      ; oam_put_sprite専用
.importzp oam_put_attr   ; oam_put_sprite_attr専用: スプライト属性
.importzp draw_pad_x     ; build_oam専用: パドル描画X
.importzp draw_pad_cnt   ; build_oam専用: パドル残りタイル数

; ---- ゲーム進行・スコア ----
.importzp score_lo       ; スコア下位byte (0..65535)
.importzp score_hi       ; スコア上位byte
.importzp hiscore_lo     ; ハイスコア下位byte
.importzp hiscore_hi     ; ハイスコア上位byte
.importzp stage_num      ; 表示用ステージ番号 (1始まり)
.importzp stage_idx      ; ステージデータ添字 (0..NUM_STAGES-1)
.importzp stage_speed    ; ステージ速度段階 (0..3)
.importzp lives          ; 残機 (0..MAX_LIVES)
.importzp combo          ; 連続ブロック破壊倍率 (1..MAX_COMBO)
.importzp bricks_left    ; 残りブロック数
.importzp hud_dirty      ; bit0=スコア/HI, bit1=BRK/COMBO, bit2=LIVES
.importzp hud_copy_idx   ; hud_queue_flush専用: num_bufコピー添字
.importzp title_blink_idx ; state_title_loop専用: 点滅文字列コピー添字
.importzp score_add_lo   ; add_score専用: 加算額下位byte
.importzp score_add_hi   ; add_score専用: 加算額上位byte
.importzp add_score_loop ; add_score専用: コンボ加算カウンタ
.importzp state_timer    ; 演出/遷移用タイマー

; ---- パドル・ボール ----
.importzp paddle_x       ; パドル左端X座標
.importzp paddle_w       ; パドル幅(32 or 48)
.importzp paddle_tiles   ; パドルタイル数(4 or 6)
.importzp paddle_max_x   ; パドル右端上限X(208 or 192)
.importzp wide_timer     ; ワイドパドル残りティック(4フレーム単位)
.importzp ball_stuck     ; 1=パドル上に固定(発射待ち), 0=飛行中
.importzp ball_x_lo      ; ボールX小数部
.importzp ball_x_hi      ; ボールX整数部
.importzp ball_y_lo      ; ボールY小数部
.importzp ball_y_hi      ; ボールY整数部
.importzp ball_vx_lo     ; ボールX速度小数部(符号付き8.8)
.importzp ball_vx_hi     ; ボールX速度整数部(符号付き8.8)
.importzp ball_vy_lo     ; ボールY速度小数部(符号付き8.8)
.importzp ball_vy_hi     ; ボールY速度整数部(符号付き8.8)
.importzp ball_speed_lvl ; ボール速度レベル(0..4)
.importzp ball_old_x     ; ボール移動前X退避
.importzp ball_old_y     ; ボール移動前Y退避
.importzp paddle_hit_dx  ; パドル衝突オフセット計算用

; ---- ブロック処理 ----
.importzp brick_px       ; check_brick専用: 判定ピクセルX
.importzp brick_py       ; check_brick専用: 判定ピクセルY
.importzp brick_row      ; check_brick専用: 行(0..7)
.importzp brick_col      ; check_brick専用: 列(0..11)
.importzp brick_idx      ; check_brick専用: bricks[]添字
.importzp brick_hp       ; check_brick専用: ヒット後HP
.importzp brick_nt_hi    ; check_brick専用: タイルPPUアドレス上位
.importzp brick_nt_lo    ; check_brick専用: タイルPPUアドレス下位
.importzp stage_draw_r   ; stage_load_and_draw専用: 行ループ
.importzp stage_draw_c   ; stage_load_and_draw専用: 列ループ
.importzp stage_draw_i   ; stage_load_and_draw専用: 配列添字

; ---- パワーアップ・エフェクト ----
.importzp pwr_active     ; 0=なし, PWR_*=落下中種別
.importzp pwr_x          ; パワーアップX座標
.importzp pwr_y          ; パワーアップY座標
.importzp spark_timer    ; ヒットスパーク残りフレーム
.importzp spark_x        ; ヒットスパークX
.importzp spark_y        ; ヒットスパークY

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

; ---- サウンドエンジン: DTMF(dtmf.s) ----
.importzp dtmf_play_ptr_lo
.importzp dtmf_ptr
.importzp dtmf_pos
.importzp dtmf_tick
.importzp dtmf_active
.importzp dtmf_sounding

; ---- サウンドエンジン: モールス(morse.s) ----
.importzp morse_play_ptr_lo
.importzp morse_ptr
.importzp morse_pos
.importzp morse_tick
.importzp morse_suppress
.importzp morse_active
.importzp morse_sounding
.importzp morse_code
.importzp morse_count

; ---- サウンド窓口(sound.s) ----
.importzp bgm_title_ptr
.importzp sfx_title_ptr
.importzp dtmf_title_ptr
.importzp morse_title_ptr
.importzp sfx_priority
.importzp noise_timer
.importzp noise_type
.importzp noise_volume
.importzp noise_volume_init
.importzp noise_fade_acc
.importzp sound_desc_ptr
.importzp sound_score_lo

; ---- 数値変換(num.s) ----
.importzp num_value_lo
.importzp num_value_hi
.importzp num_digit

; ---- math.s / vram_queue.s ----
.importzp abs_diff_b
.importzp vram_queue_count
.importzp vram_queue_put_hi
.importzp vram_queue_put_lo
.importzp vram_queue_put_tile

; ---- 乱数生成(rng.s) ----
.importzp rng_index256
.importzp rng_index255
.importzp rng_value256
.importzp rng_init_seed

; ---- シャドウOAM ----
.import OAM_BUF

; ---- 一般RAM(BSS) ----
.import vram_queue_hi
.import vram_queue_lo
.import vram_queue_tile
.import num_buf
.import bricks
