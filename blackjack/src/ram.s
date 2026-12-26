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

; ---- ブラックジャック状態 ----
bj_chips: .res 1 ; チップ
bj_phase: .res 1 ; 局面
bj_p_count: .res 1 ; プレイヤー枚数
bj_d_count: .res 1 ; ディーラー枚数
bj_deck_pos: .res 1 ; 山札位置
bj_num_value: .res 1
bj_addr_lo: .res 1
bj_addr_hi: .res 1
bj_attr_value: .res 1
bj_attr_index: .res 1
bj_draw_row: .res 1
bj_hand_count: .res 1
bj_deal_who: .res 1
bj_shuffle_i: .res 1
bj_shuffle_j: .res 1
bj_shuffle_card: .res 1
bj_card: .res 1 ; カード
bj_card_col: .res 1 ; カード列
bj_card_row: .res 1 ; カード行
bj_hidden: .res 1 ; 伏せ札
bj_value: .res 1 ; 合計計算
bj_aces: .res 1 ; エース数
bj_p_value: .res 1 ; プレイヤー合計
bj_d_value: .res 1 ; ディーラー合計
bj_p_natural: .res 1
bj_d_natural: .res 1
bj_result: .res 1 ; 勝敗
bj_loop: .res 1 ; ループ
.exportzp bj_chips,bj_phase,bj_p_count,bj_d_count,bj_deck_pos,bj_num_value,bj_addr_lo,bj_addr_hi,bj_attr_value,bj_attr_index,bj_draw_row,bj_hand_count,bj_deal_who,bj_shuffle_i,bj_shuffle_j,bj_shuffle_card
.exportzp bj_card,bj_card_col,bj_card_row,bj_hidden,bj_value,bj_aces,bj_p_value,bj_d_value,bj_result, bj_p_natural, bj_d_natural,bj_loop

; ---- 共有スクラッチポインタ ----
ptr0: .res 2
.exportzp ptr0

; ---- PPU転送・文字列描画 ----
clear_nametable_page: .res 1
draw_string_addr_hi:  .res 1
.exportzp clear_nametable_page, draw_string_addr_hi

; ---- 描画(OAM構築) ----
oam_index:    .res 1
.exportzp oam_index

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
.exportzp sfx_play_ptr_lo, sfx_ptr, sfx_pos, sfx_base_hi, sfx_tick
.exportzp sfx_note_ticks, sfx_suppress, sfx_active, sfx_connected, sfx_prev_note

; ---- サウンド窓口(sound.s) ----
bgm_title_ptr:     .res 2
sfx_title_ptr:     .res 2
sfx_priority:      .res 1
noise_timer:       .res 1
noise_type:        .res 1
noise_volume:      .res 1
noise_volume_init: .res 1
noise_fade_acc:    .res 1
sound_desc_ptr:    .res 2
sound_score_lo:    .res 1
.exportzp bgm_title_ptr, sfx_title_ptr, sfx_priority, sound_desc_ptr, sound_score_lo
.exportzp noise_timer, noise_type, noise_volume, noise_volume_init, noise_fade_acc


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
bj_deck: .res 52 ; 山札
bj_p_hand: .res 9 ; プレイヤー手札
bj_d_hand: .res 9 ; ディーラー手札
bj_attr: .res 64 ; 属性
.export bj_deck,bj_p_hand,bj_d_hand,bj_attr
