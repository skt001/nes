; ============================================================
; ram.inc - RAM変数の参照宣言と説明 (実体はram.sで.resにより確保)
; アドレスはリンカ(ld65)が自動的に、重複なく割り当てる。
; 各変数の意味はこのファイルが持つ(ram.sには書かない)。
; 見出しと並び順はram.sと同じ。
;
; 「〜専用」と書いた変数は、その手続き(またはファイル)だけが使う。
; 引数として渡す変数は、呼び出し側が書き、専用の手続きが読む。
; ============================================================

; ---- ゼロページ ----

; ---- 状態・同期 ----
.importzp game_state     ; 現在の状態(STATE_TITLE等)
.importzp frame_counter  ; NMIが正常に入場するたびに+1するフレーム数(8bitで周回)
.importzp lag_count      ; 処理落ちカウンタ。処理落ち(NMIの早期終了)のたびに+1、正常に入場したフレームで表示後に0へ
.importzp sync_flags     ; bit0=nmiready, bit1=cpuready, bit2=cpudone (constants.inc参照)

; ---- 入力 ----
.importzp pad1          ; 現在の押下状態(ビットはBTN_*)
.importzp pad1_prev     ; 直前フレームのpad1
.importzp pad1_pressed  ; 今フレームで新たに押されたビット(押した瞬間のみ1)

; ---- GLYPH DEPTHS ----
.importzp player_x
.importzp player_y
.importzp player_dir            ; 向き (0=北 1=東 2=南 3=西。dungeon用)
.import view_wall, view_pass, seg_x0, seg_x1, seg_y0, seg_y1    ; 3D表示用(dungeon)
.import view_d, view_s, view_i, view_w, view_y, fr_x0, fr_x1, fr_y0, fr_y1, fr_tile  ; 3D表示用(dungeon)
.import backdrop_tmp          ; 背景色一時退避(ppu.s, NMI専用)
.import ent_tmp               ; 共通枠ビット合成用一時変数(rogue_common.inc)
.import pickup_tmp            ; アイテム種別一時退避(rogue_turn.inc)
.import stairs_ptr_save       ; ptr0一時退避(src_dungeon/rogue_draw.inc)
.importzp player_hp
.importzp player_max_hp
.importzp player_atk
.importzp player_def
.importzp player_level
.importzp player_xp
.importzp player_gold_lo
.importzp player_gold_hi
.importzp player_potions
.importzp depth
.importzp turn_lo
.importzp turn_hi
.importzp score_lo
.importzp score_hi
.importzp hiscore_lo
.importzp hiscore_hi
.importzp difficulty
.importzp seed_lo
.importzp seed_hi
.importzp game_over_flag
.importzp clear_flag
.importzp msg_id, msg_fresh
.importzp hud_dirty
.importzp full_redraw
.importzp menu_sel
.importzp help_from_title
.importzp calc_x
.importzp calc_y
.importzp calc_dx
.importzp calc_dy
.importzp calc_i
.importzp calc_j
.importzp calc_k
.importzp calc_tmp
.importzp calc_tmp2
.importzp map_ptr
.importzp room_count
.importzp stairs_x
.importzp stairs_y
.importzp amulet_x
.importzp amulet_y
.importzp boss_index
.importzp old_player_x
.importzp old_player_y
.importzp target_x
.importzp target_y
.importzp rng_mod_tmp
.importzp hud_busy
.importzp bit_byte, bit_mask
.importzp bfs_nx, bfs_ny
.importzp move_timer
.importzp noise_timer, noise_type
.importzp bfs_head, bfs_tail, bfs_dir, bfs_dist_cur
; 賢い敵1体のA*探索。open listは1件2byteで、X座標5bit、Y座標5bit、g値6bitを詰める。
; 親方向と訪問済み・確定済みはmap_tilesの上位bitへセル注釈として持つ。
.importzp smart_index       ; 賢い敵の添字。$FFなら未選択
.importzp smart_scan_i      ; smart_select専用: 走査中の敵添字
.importzp smart_scan_dx     ; smart_measure専用: プレイヤーとのX距離
.importzp smart_scan_dy     ; smart_measure専用: プレイヤーとのY距離
.importzp smart_scan_dist   ; smart_measure専用: マンハッタン距離
.importzp smart_best_dist   ; smart_select専用: 候補の最短マンハッタン距離
.importzp astar_open_lo     ; A* open list下位byte列
.importzp astar_open_hi     ; A* open list上位byte列
.importzp astar_open_count  ; A* open listの件数
.importzp astar_cur_x       ; A*で展開中のセルX
.importzp astar_cur_y       ; A*で展開中のセルY
.importzp astar_cur_g       ; A*で展開中のセルまでの歩数
.importzp astar_next_x      ; A*で調べている隣接セルX
.importzp astar_next_y      ; A*で調べている隣接セルY
.importzp astar_next_g      ; A*で調べている隣接セルまでの歩数
.importzp astar_best_pos    ; astar_pop_best専用: 最小f値のopen list位置
.importzp astar_best_f      ; astar_pop_best専用: 最小f値
.importzp astar_dir         ; A*で調べている方向
.importzp astar_entry_x     ; open list項目をほどいたX座標
.importzp astar_entry_y     ; open list項目をほどいたY座標
.importzp astar_entry_g     ; open list項目をほどいたg値
.importzp astar_entry_h     ; astar_pop_best専用: 項目の推定残り歩数
.importzp astar_entry_f     ; astar_pop_best専用: 項目のf値
.importzp astar_scan_pos    ; open list走査位置
.importzp astar_parent_dir  ; 隣接セルから親セルへ戻る方向
.importzp astar_cell        ; 調べているmap_tilesの生の値
.importzp astar_path_steps  ; 経路復元で戻った歩数

; ---- 共有スクラッチポインタ ----
.importzp ptr0  ; +0/+1 - 16bit スクラッチポインタ(下位/上位)

; ---- PPU転送・文字列描画 ----
.importzp clear_nametable_page  ; clear_nametable専用: 引数(対象ページ上位byte)
.importzp draw_string_addr_hi   ; draw_string専用: 引数(アドレス上位byte)

; ---- 描画(OAM構築) ----
.importzp oam_index     ; OAM_BUF内の次の書き込みオフセット(slot*4)。1枚書くごとに+4
.importzp oam_put_tile  ; oam_put_sprite専用: タイル番号退避
.importzp oam_put_x     ; oam_put_sprite専用: 引数(x座標)の保持
.importzp oam_put_attr  ; oam_put_sprite引数: 属性(パレット等)

; ---- サウンドエンジン: BGM 1ch(snd_1ch.s) ----
.importzp snd1ch_play_ptr_lo  ; snd1ch_play専用: 引数(ポインタ下位byte)の保持
.importzp snd1ch_ptr          ; +0/+1 - 再生中の譜面への16bitポインタ
.importzp snd1ch_pos          ; 譜面内の現在の読み取り位置(snd1ch_ptr+1が指すページ内のオフセット)
.importzp snd1ch_base_hi      ; 再生中の譜面の先頭アドレスの上位byte(ループで先頭ページへ戻るために保持)
.importzp snd1ch_tick         ; 次の音まで残りフレーム数
.importzp snd1ch_note_ticks   ; 1音あたりのフレーム数(呼び出し側が譜面と同時に設定する可変テンポ)
.importzp snd1ch_suppress     ; 0以外の間、譜面は進めるがAPUレジスタへ書かない
.importzp snd1ch_active       ; 0以外の間、動作中(譜面を処理する)。0ならupdateは何もしない
.importzp snd1ch_connected    ; 1=接続状態が有効(STX以降ETXまで)、0=無効
.importzp snd1ch_prev_note    ; 接続状態での直前の音(0=未定義。どの音も0にはならない)

; ---- サウンドエンジン: BGM 2ch(snd_2ch.s) ----
.importzp snd2ch_play_ptr_lo  ; snd2ch_play専用: 引数(ポインタ下位byte)の保持
.importzp snd2ch_ptr          ; +0/+1 - 再生中の譜面への16bitポインタ
.importzp snd2ch_pos          ; 譜面内の現在の読み取り位置(snd2ch_ptr+1が指すページ内のオフセット)
.importzp snd2ch_base_hi      ; 再生中の譜面の先頭アドレスの上位byte(ループで先頭ページへ戻るために保持)
.importzp snd2ch_tick         ; 次の音まで残りフレーム数
.importzp snd2ch_note_ticks   ; 1音あたりのフレーム数(呼び出し側が譜面と同時に設定する可変テンポ)
.importzp snd2ch_suppress     ; 0以外の間、譜面は進めるがAPUレジスタへ書かない(SFXがPulse2を使っている間)
.importzp snd2ch_active       ; 0以外の間、動作中(譜面を処理する)。0ならupdateは何もしない
.importzp snd2ch_connected    ; 1=接続状態が有効(STX以降ETXまで)、0=無効
.importzp snd2ch_prev_note    ; 接続状態での直前の音(0=未定義。どの音も0にはならない)

; ---- サウンドエンジン: SFX(sfx.s) ----
.importzp sfx_play_ptr_lo  ; sfx_play専用: 引数(ポインタ下位byte)の保持
.importzp sfx_ptr          ; +0/+1 - 再生中の譜面への16bitポインタ
.importzp sfx_pos          ; 譜面内の現在の読み取り位置(sfx_ptr+1が指すページ内のオフセット)
.importzp sfx_base_hi      ; 再生中の譜面の先頭アドレスの上位byte(ループで先頭ページへ戻るために保持)
.importzp sfx_tick         ; 次の音まで残りフレーム数
.importzp sfx_note_ticks   ; 1音あたりのフレーム数(呼び出し側が譜面と同時に設定する可変テンポ)
.importzp sfx_suppress     ; 0以外の間、譜面は進めるがAPUレジスタへ書かない
.importzp sfx_active       ; 0以外の間、動作中(譜面を処理する)。0ならupdateは何もしない(SFXがPulse2を使っている間)
.importzp sfx_connected    ; 1=接続状態が有効(STX以降ETXまで)、0=無効
.importzp sfx_prev_note    ; 接続状態での直前の音(0=未定義。どの音も0にはならない)

; ---- サウンド窓口(sound.s) ----
.importzp bgm_transpose    ; BGM移調量(半音)。snd1ch/snd2chがノート番号から引く
.importzp bgm_title_ptr    ; +0/+1 - 再生中BGMのタイトル文字列へのポインタ
.importzp sfx_title_ptr    ; +0/+1 - 再生中SFXのタイトル文字列へのポインタ
.importzp sfx_priority     ; 再生中SFXの優先度(大きいほど強い。停止中は0)
.importzp sound_desc_ptr   ; sound_play_*専用: 譜面記述子へのポインタ(+0/+1)
.importzp sound_score_lo   ; sound_play_*専用: 譜面アドレス下位byteの保持

; ---- math.s / vram_queue.s ----
.importzp abs_diff_b       ; abs_diff専用: 引数(減数)
.importzp vram_queue_count ; キューに積まれている書き込み数
.importzp vram_queue_put_hi ; vram_queue_put引数: PPUアドレス上位byte
.importzp vram_queue_put_lo ; vram_queue_put引数: PPUアドレス下位byte
.importzp vram_queue_put_tile ; vram_queue_put引数: 書くタイル

; ---- シャドウOAM (64枚 x 4byte、$xx00に整列した専用セグメント。ram.s参照) ----
; NMIハンドラ内でOAMDMAによりPPU本体のOAMへ転送される。
.import OAM_BUF

; 乱数生成(rng.s)。RND_256/RND_255テーブルを使用。
.importzp rng_index256   ; RND_256側の読み取り位置
.importzp rng_index255   ; RND_255側の読み取り位置
.importzp rng_value256   ; rng_next専用: value256の一時退避
.importzp rng_init_seed  ; rng_init専用: 引数(シード)の一時退避

; ---- 一般RAM(BSS) ----
.import vram_queue_hi      ; キュー本体: PPUアドレス上位byteの列
.import vram_queue_lo      ; キュー本体: PPUアドレス下位byteの列
.import vram_queue_tile    ; キュー本体: タイルの列

; ---- GLYPH DEPTHS (BSS) ----
.import map_tiles, map_explored, map_visible, map_old_visible
.importzp hud_value_lo, hud_value_hi, hud_digit
.import room_x, room_y, room_w, room_h, room_cx, room_cy
.import ent_x, ent_y, en_hp
.import bfs_x, bfs_y, bfs_dist
.import repop_timer     ; 次のリポップ判定までのターン数
.import repop_try       ; repop_check専用: 配置試行の残り回数
.import hit_flash_index ; 被弾フラッシュ中の敵添字($FFならなし)
.import hit_flash_timer ; 被弾フラッシュの残りフレーム数
.import spr_i           ; build_oam専用: 走査中の敵添字

.import hud_num_buf
