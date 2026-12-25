; ============================================================
; ram.inc - RAM変数の参照宣言と説明 (実体はram.sで.resにより確保)
; ============================================================

; ---- ゼロページ ----

; ---- 状態・同期 ----
.importzp game_state ; 現在の状態(STATE_TITLE等)
.importzp frame_counter ; NMIが正常に入場するたびに+1するフレーム数(8bitで周回)
.importzp lag_count ; 処理落ちカウンタ。処理落ちのたびに+1、正常フレームで表示後に0へ
.importzp sync_flags ; bit0=nmiready, bit1=cpuready, bit2=cpudone (constants.inc参照)

; ---- 入力 ----
.importzp pad1 ; 現在の押下状態(ビットはBTN_*)
.importzp pad1_prev ; 直前フレームのpad1
.importzp pad1_pressed ; 今フレームで新たに押されたビット(押した瞬間のみ1)

; ---- 共有スクラッチ ----
.importzp ptr0           ; +0/+1 16bitスクラッチポインタ(例外として共有)

; ---- 用途専用変数(doc/CONVENTIONS.md) ----
.importzp spawn_x ; 生成専用: 生成位置X
.importzp spawn_y ; 生成専用: 生成位置Y
.importzp spawn_vx ; 生成専用: 初期速度X(符号付き)
.importzp spawn_vy ; 生成専用: 初期速度Y(符号付き)
.importzp spawn_tile ; 生成専用: スプライトタイル番号
.importzp spawn_type ; アイテム生成の引数: アイテム種別
.importzp boss_damage_amount ; boss_damage専用: ダメージ量の保持
.importzp boss_loop_index ; boss.s専用: ループ添字の退避
.importzp boss_spawn_x ; boss.s専用: 敵・弾の生成位置Xの保持
.importzp draw_loop_index ; draw.s専用: ループ添字の退避
.importzp draw_sprite_x ; draw.s専用: スプライトX座標の保持
.importzp aimed_abs_dx ; eb_spawn_aimed専用: 自機とのX距離の絶対値
.importzp aimed_sign_x ; eb_spawn_aimed専用: X方向の符号
.importzp aimed_sign_y ; eb_spawn_aimed専用: Y方向の符号
.importzp eb_calc_v ; 敵弾速度計算専用: 計算中の値
.importzp eb_calc_int ; 敵弾速度計算専用: 整数部
.importzp eb_calc_frac ; 敵弾速度計算専用: 小数部
.importzp en_loop_index ; 敵処理専用: ループ添字の退避
.importzp collision_loop_index ; 当たり判定専用: ループ添字の退避
.importzp it_saved_index ; アイテム取得処理専用: 添字の退避
.importzp hud_bar_filled ; ボスHPバー描画専用: 塗りつぶし文字数
.importzp hud_bar_lo ; ボスHPバー描画専用: 計算値の下位byte
.importzp hud_bar_hi ; ボスHPバー描画専用: 計算値の上位byte
.importzp hud_bar2_lo ; ボスHPバー描画専用: 中間値の下位byte
.importzp hud_bar2_hi ; ボスHPバー描画専用: 中間値の上位byte
.importzp score_add_value ; score_add専用: 加算値の保持
.importzp score_add_hundreds ; score_add専用: 百の位
.importzp scroll_row_num ; スクロール行生成専用: 対象行番号(0..29)
.importzp scroll_wall_width ; スクロール行生成専用: 左右の壁の幅
.importzp scroll_addr_hi ; スクロール行転送専用: 転送先アドレス上位byte
.importzp scroll_addr_lo ; スクロール行転送専用: 転送先アドレス下位byte
.importzp scroll_init_row ; scroll_init_playfield専用: 初期化中の行番号
.importzp scroll_prev_coarse_y ; スクロール更新専用: 更新前のcoarse_y(0..29)
.importzp scroll_gen_count ; スクロール行生成専用: 生成カウンタ
.importzp wave_next_wait ; ウェーブ制御専用: 次ウェーブまでの待ち時間
.importzp wave_enemy_type ; ウェーブ制御専用: 出現させる敵種別
.importzp wave_spawn_x ; ウェーブ制御専用: 出現位置X
.importzp wave_spawn_count ; ウェーブ制御専用: 出現させる数
.importzp ppu_bg_color_value ; ppu_set_bg_color専用: 背景色の保持

; ---- PPU転送・文字列描画 ----
.importzp clear_nametable_page ; clear_nametable専用: 引数(対象ページ上位byte)
.importzp draw_string_addr_hi ; draw_string専用: 引数(アドレス上位byte)

; ---- 描画(OAM構築) ----
.importzp oam_index ; OAM_BUF内の次の書き込みオフセット(slot*4)。1枚書くごとに+4
.importzp oam_put_tile ; oam_put_sprite専用: タイル番号退避
.importzp oam_put_x ; oam_put_sprite専用: 引数(x座標)の保持
.importzp oam_put_attr ; oam_put_sprite引数: 属性(スプライトパレット番号)

; ---- 乱数 ----
.importzp rng_index256 ; 乱数専用: 256周期テーブルの添字
.importzp rng_index255 ; 乱数専用: 255周期テーブルの添字
.importzp rng_value256 ; 乱数専用: 256周期側の値の退避
.importzp rng_init_seed ; rng_init専用: シード値の退避

; ---- スクロール ----
.importzp scroll_y ; 縦スクロール量(0..239)
.importzp scroll_sub ; スクロールの小数部
.importzp scroll_speed ; スクロール速度
.importzp scroll_row_pending   ; bit7=1でVBlank中にrow_bufを転送
.importzp scroll_row_target    ; 転送先ネームテーブル行(0..29)

; ---- ゲーム進行・HUD ----
.importzp game_phase           ; PHASE_PLAY / WARNING / BOSS / CLEAR
.importzp stage_num            ; 0=Stage1, 1=Stage2, 2=Stage3
.importzp stage_disp           ; 表示用ステージ番号(1..99)
.importzp loop_count           ; 周回数(0=1周目, 1=2周目...)
.importzp stage_timer_lo ; ステージ経過時間の下位byte
.importzp stage_timer_hi ; ステージ経過時間の上位byte
.importzp phase_timer ; フェーズ遷移までの残りフレーム数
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
.importzp player_x ; 自機X座標
.importzp player_y ; 自機Y座標
.importzp player_lives ; 自機の残機数
.importzp player_bombs ; ボム在庫数
.importzp player_power ; パワーレベル
.importzp player_fire_cd ; ショット発射のクールダウン残りフレーム
.importzp player_invuln ; 無敵残りフレーム数
.importzp player_alive ; 自機生存フラグ(0=撃墜中)

; ---- ボス ----
.importzp boss_active ; ボス出現中フラグ
.importzp boss_type            ; 0/1/2
.importzp boss_x               ; 左上X(幅40px → 0..215)
.importzp boss_y               ; 左上Y(高16px → 16..180)
.importzp boss_vx              ; 符号付き速度
.importzp boss_hp ; ボスの現在HP
.importzp boss_max_hp ; ボスの最大HP
.importzp boss_timer ; ボス出現からの経過フレーム数
.importzp boss_fire_cd ; ボス射撃のクールダウン残りフレーム
.importzp boss_flash ; ボス被弾フラッシュ残りフレーム
.importzp boss_phase ; ボスの攻撃パターン段階
.importzp boss_target_y ; ボス進入時の目標Y座標

; ---- ノイズSFX ----
.importzp noise_timer ; ノイズSFXの残りフレーム数
.importzp noise_type ; 再生中のノイズSFX種別

; ---- 敵ウェーブ制御 ----
.importzp wave_idx ; 現在のウェーブ番号
.importzp wave_wait ; 次ウェーブ出現までの待ちフレーム数

; ---- タイトル・コンフィグ・ゲームオーバー ----
.importzp title_menu_sel ; タイトルメニューの選択項目
.importzp cfg_menu_sel ; コンフィグメニューの選択項目
.importzp cfg_dirty ; 非0でNMI中にコンフィグ表示を更新
.importzp config_lives ; コンフィグ設定: 初期残機数
.importzp config_bombs ; コンフィグ設定: 初期ボム数
.importzp go_wait ; ゲームオーバー画面の入力待ちフレーム数
.importzp new_record ; ハイスコア更新フラグ

; ---- サウンドエンジン: BGM 1ch(snd_1ch.s) ----
.importzp snd1ch_play_ptr_lo ; snd1ch_play専用: 引数(ポインタ下位byte)の保持
.importzp snd1ch_ptr ; +0/+1 - 再生中の譜面への16bitポインタ
.importzp snd1ch_pos ; 譜面内の現在の読み取り位置
.importzp snd1ch_base_hi ; 譜面先頭アドレスの上位byte(ループ用)
.importzp snd1ch_tick ; 次の音まで残りフレーム数
.importzp snd1ch_note_ticks ; 1音あたりのフレーム数(テンポ)
.importzp snd1ch_suppress ; 0以外の間、譜面は進めるがAPUへ書かない
.importzp snd1ch_active ; 0以外の間、動作中
.importzp snd1ch_connected ; 1=接続状態が有効(STX以降ETXまで)
.importzp snd1ch_prev_note ; 接続状態での直前の音(0=未定義)

; ---- サウンドエンジン: BGM 2ch(snd_2ch.s) ----
.importzp snd2ch_play_ptr_lo ; snd2ch_play専用: 引数(ポインタ下位byte)の保持
.importzp snd2ch_ptr ; +0/+1 - 再生中の譜面への16bitポインタ
.importzp snd2ch_pos ; 譜面内の現在の読み取り位置
.importzp snd2ch_base_hi ; 譜面先頭アドレスの上位byte(ループ用)
.importzp snd2ch_tick ; 次の音まで残りフレーム数
.importzp snd2ch_note_ticks ; 1音あたりのフレーム数(テンポ)
.importzp snd2ch_suppress ; 0以外の間、譜面は進めるがAPUへ書かない
.importzp snd2ch_active ; 0以外の間、動作中
.importzp snd2ch_connected ; 1=接続状態が有効(STX以降ETXまで)
.importzp snd2ch_prev_note ; 接続状態での直前の音(0=未定義)

; ---- サウンドエンジン: SFX(sfx.s) ----
.importzp sfx_play_ptr_lo ; sfx_play専用: 引数(ポインタ下位byte)の保持
.importzp sfx_ptr ; +0/+1 - 再生中の譜面への16bitポインタ
.importzp sfx_pos ; 譜面内の現在の読み取り位置
.importzp sfx_base_hi ; 譜面先頭アドレスの上位byte(ループ用)
.importzp sfx_tick ; 次の音まで残りフレーム数
.importzp sfx_note_ticks ; 1音あたりのフレーム数(テンポ)
.importzp sfx_suppress ; 0以外の間、譜面は進めるがAPUへ書かない
.importzp sfx_active ; 0以外の間、動作中
.importzp sfx_connected ; 1=接続状態が有効(STX以降ETXまで)
.importzp sfx_prev_note ; 接続状態での直前の音(0=未定義)

; ---- シャドウOAM ($0200-$02FF) ----
.import OAM_BUF ; シャドウOAM(64枚×4byte)

; ---- 一般RAM (BSS) ----
; スコア (6桁 unpacked BCD: [0]=十万の位 .. [5]=一の位)
.import score_bcd ; スコア(6桁unpacked BCD)
.import hiscore_bcd ; ハイスコア(6桁unpacked BCD)

; スクロール行バッファ
.import scroll_row_tiles ; スクロール行バッファ: タイル列
.import scroll_row_attrs ; スクロール行バッファ: 属性列

; 自機弾プール (MAX_PBULLETS=12)
.import pb_active ; 自機弾プール: 有効フラグ
.import pb_x ; 自機弾プール: X座標
.import pb_y ; 自機弾プール: Y座標
.import pb_vx ; 自機弾プール: 速度X
.import pb_vy ; 自機弾プール: 速度Y
.import pb_tile ; 自機弾プール: タイル番号

; 敵プール (MAX_ENEMIES=8)
.import en_active ; 敵プール: 有効フラグ
.import en_type ; 敵プール: 敵種別
.import en_x ; 敵プール: X座標
.import en_y ; 敵プール: Y座標
.import en_vx ; 敵プール: 速度X
.import en_vy ; 敵プール: 速度Y
.import en_hp ; 敵プール: HP
.import en_timer ; 敵プール: 出現からの経過フレーム数
.import en_flash ; 敵プール: 被弾フラッシュ残りフレーム
.import en_phase ; 敵プール: 行動段階

; 敵弾プール (MAX_EBULLETS=16) - 4.4固定小数点速度
.import eb_active ; 敵弾プール: 有効フラグ
.import eb_x ; 敵弾プール: X座標
.import eb_y ; 敵弾プール: Y座標
.import eb_x_frac ; 敵弾プール: X座標の小数部
.import eb_y_frac ; 敵弾プール: Y座標の小数部
.import eb_vx ; 敵弾プール: 速度X(4.4固定小数点)
.import eb_vy ; 敵弾プール: 速度Y(4.4固定小数点)
.import eb_tile ; 敵弾プール: タイル番号

; 爆発プール (MAX_EXPLOSIONS=8)
.import ex_active ; 爆発プール: 有効フラグ
.import ex_x ; 爆発プール: X座標
.import ex_y ; 爆発プール: Y座標
.import ex_timer ; 爆発プール: 経過フレーム数

; アイテムプール (MAX_ITEMS=4)
.import it_active ; アイテムプール: 有効フラグ
.import it_type ; アイテムプール: アイテム種別
.import it_x ; アイテムプール: X座標
.import it_y ; アイテムプール: Y座標
.import it_timer ; アイテムプール: 経過フレーム数
