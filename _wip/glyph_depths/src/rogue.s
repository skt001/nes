; ============================================================
; rogue.s - GLYPH DEPTHS 本体
; 共通、生成、視界・描画、ターン・戦闘の各部を読み込む。
; 差分ファイル(rogue_draw.inc / rogue_turn_ext.inc)は
; ビルド時の -I 指定で src_rogue/ または src_dungeon/ から読む。
; ============================================================

.include "rogue_common.inc"
.include "rogue_gen.inc"
.include "rogue_draw.inc"
.include "rogue_turn.inc"
.include "rogue_turn_ext.inc"
.include "rogue_astar.inc"
