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
sound_desc_ptr: .res 2
sound_score_lo: .res 1
.exportzp bgm_title_ptr, sfx_title_ptr, sfx_priority, sound_desc_ptr, sound_score_lo

; ---- math.s / vram_queue.s ----
vram_queue_count:       .res 1
vram_queue_put_hi:      .res 1
vram_queue_put_lo:      .res 1
vram_queue_put_tile:    .res 1
.exportzp vram_queue_count, vram_queue_put_hi, vram_queue_put_lo, vram_queue_put_tile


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

.segment "ZEROPAGE"
trk_ch: .res 1 ; 編集チャンネル (0=Pulse1, 1=Pulse2)
trk_key: .res 1 ; 鍵盤カーソル位置 (0-71音, 72休符, 73戻る, 74進む)
trk_step: .res 1 ; 編集ステップ (0-47)
trk_tempo: .res 1 ; テンポ (1音あたりのフレーム数)
trk_play: .res 1 ; 演奏中フラグ
trk_tick: .res 1 ; 次のステップまでの残りフレーム数
trk_repeat_lr: .res 1 ; 左右キーのリピートタイマ
trk_draw_row: .res 1 ; 譜面描画中の行番号
trk_draw_col: .res 1 ; draw_at専用、描画先の列番号
trk_cell_tile: .res 1 ; 画面更新するセルの文字
trk_prev_step: .res 1 ; 前回の編集ステップ (画面更新用)
trk_repeat_a: .res 1 ; Aボタンのリピートタイマ
trk_repeat_b: .res 1 ; Bボタンのリピートタイマ
trk_digit_h: .res 1 ; テンポ表示の百の位
trk_digit_t: .res 1 ; テンポ表示の十の位
trk_digit_o: .res 1 ; テンポ表示の一の位
trk_preview: .res 1 ; プレビュー音の再生中フラグ
trk_seq_tmp: .res 1 ; draw_dynamic専用一時変数
trk_seq_y: .res 1 ; draw_dynamic専用Y退避
.exportzp trk_ch, trk_key, trk_step, trk_tempo, trk_play, trk_tick, trk_repeat_lr, trk_draw_row, trk_draw_col, trk_cell_tile, trk_prev_step, trk_repeat_a, trk_preview, trk_repeat_b, trk_digit_h, trk_digit_t, trk_digit_o, trk_seq_tmp, trk_seq_y
.segment "BSS"
trk_seq: .res 96
.export trk_seq
