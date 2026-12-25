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

; ---- サンプル状態(state_game.s) ----
.importzp sample_x  ; サンプルスプライトのOAM X(左端。そのままOAMへ書く)
.importzp sample_y  ; サンプルスプライトのOAM Y(表示位置はY+1。そのままOAMへ書く)

; ---- 共有スクラッチポインタ ----
.importzp ptr0  ; +0/+1 - 16bit スクラッチポインタ(下位/上位)

; ---- PPU転送・文字列描画 ----
.importzp clear_nametable_page  ; clear_nametable専用: 引数(対象ページ上位byte)
.importzp draw_string_addr_hi   ; draw_string専用: 引数(アドレス上位byte)

; ---- 描画(OAM構築) ----
.importzp oam_index     ; OAM_BUF内の次の書き込みオフセット(slot*4)。1枚書くごとに+4
.importzp oam_put_tile  ; oam_put_sprite専用: タイル番号退避
.importzp oam_put_x     ; oam_put_sprite専用: 引数(x座標)の保持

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
.importzp sfx_active       ; 0以外の間、動作中(譜面を処理する)。0ならupdateは何もしない
.importzp sfx_connected    ; 1=接続状態が有効(STX以降ETXまで)、0=無効
.importzp sfx_prev_note    ; 接続状態での直前の音(0=未定義。どの音も0にはならない)

; ---- サウンドエンジン: DTMF(dtmf.s) ----
.importzp dtmf_play_ptr_lo  ; dtmf_play専用: 引数(ポインタ下位byte)の保持
.importzp dtmf_ptr          ; +0/+1 - 再生中の譜面への16bitポインタ
.importzp dtmf_pos          ; 譜面内の現在の読み取り位置(dtmf_ptr+1が指すページ内のオフセット)
.importzp dtmf_tick         ; 現在の区間(音・間隔・休止)の残りフレーム数
.importzp dtmf_active       ; 0以外の間、動作中(Pulse1とPulse2を使っている)。0ならupdateは何もしない
.importzp dtmf_sounding     ; 1=音を鳴らしている区間、0=無音の区間(間隔・休止・次の文字の読み取り待ち)

; ---- サウンドエンジン: モールス(morse.s) ----
.importzp morse_play_ptr_lo  ; morse_play専用: 引数(ポインタ下位byte)の保持
.importzp morse_ptr          ; +0/+1 - 再生中の譜面への16bitポインタ
.importzp morse_pos          ; 譜面内の現在の読み取り位置(morse_ptr+1が指すページ内のオフセット)
.importzp morse_tick         ; 現在の区間(音・符号間・文字間・単語間)の残りフレーム数
.importzp morse_suppress     ; 0以外の間、譜面は進めるがAPUレジスタへ書かない
.importzp morse_active       ; 0以外の間、動作中(Pulse2を使っている)。0ならupdateは何もしない
.importzp morse_sounding     ; 1=音を鳴らしている区間、0=無音の区間
.importzp morse_code         ; 再生中の文字の符号(左シフトで先頭から取り出す。morse.sの表参照)
.importzp morse_count        ; 再生中の文字で、まだ鳴らしていない符号の要素数

; ---- サウンド窓口(sound.s) ----
.importzp bgm_title_ptr    ; +0/+1 - 再生中BGMのタイトル文字列へのポインタ
.importzp sfx_title_ptr    ; +0/+1 - 再生中SFXのタイトル文字列へのポインタ
.importzp dtmf_title_ptr   ; +0/+1 - 再生中DTMFのタイトル文字列へのポインタ
.importzp morse_title_ptr  ; +0/+1 - 再生中モールスのタイトル文字列へのポインタ
.importzp sfx_priority     ; 再生中SFXの優先度(大きいほど強い。停止中は0)
.importzp noise_timer      ; ノイズ効果音の残りフレーム数(noise_sfx.s)
.importzp noise_type       ; 再生中ノイズの種別=優先度(停止中は0)
.importzp noise_volume     ; ノイズ効果音の現在の音量(noise_sfx.s専用)
.importzp noise_volume_init ; ノイズ効果音の初期音量。減衰の配分に使う(noise_sfx.s専用)
.importzp noise_fade_acc   ; ノイズ減衰の誤差蓄積(noise_sfx.s専用)
.importzp sound_desc_ptr   ; sound_play_*専用: 譜面記述子へのポインタ(+0/+1)
.importzp sound_score_lo   ; sound_play_*専用: 譜面アドレス下位byteの保持

; ---- 数値変換(num.s) ----
.importzp num_value_lo  ; num_*専用: 変換する値の下位byte
.importzp num_value_hi  ; num_*専用: 変換する値の上位byte
.importzp num_digit     ; num_dec_core専用: 現在の位の数字

; ---- math.s / vram_queue.s ----
.importzp abs_diff_b       ; abs_diff専用: 引数(減数)
.importzp vram_queue_count ; キューに積まれている書き込み数
.importzp vram_queue_put_hi ; vram_queue_put引数: PPUアドレス上位byte
.importzp vram_queue_put_lo ; vram_queue_put引数: PPUアドレス下位byte
.importzp vram_queue_put_tile ; vram_queue_put引数: 書くタイル

; ---- サンプル(state_game.s) ----
.importzp vram_queue_calc_row ; サンプル(state_game.s)専用: 行の計算
.importzp vram_queue_calc_col ; サンプル(state_game.s)専用: 列の計算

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
.import num_buf             ; num_*の変換結果(最大5文字+0終端の6byte)
