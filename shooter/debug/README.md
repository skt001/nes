# debug/ の道具

エミュレータなしで確認するための道具一式。テンプレート（`../../template/debug/`）
と共通のものに、このプロジェクト専用の `nes_sim` と `verify_rom.py` を加えた形。

- `verify_rom.py`: ROMのサイズ・ヘッダ・ベクターの整合、固定スクロール
  初期化の置き場、状態遷移時のOAM再構築、プレイヤーの移動範囲を確認する。
  `make verify` から呼ぶ。
- `nes_sim` / `nes_sim.c`: ヘッドレスシミュレータ。スクリプト入力、
  フレームダンプ（PPM）、ネームテーブル表示、RAM確認ができる。
  例: `./debug/nes_sim build/shooter.nes --frames 600 --input 60-62:S --nt0`
- `ram_xref.py`: RAM変数の宣言（ram.inc）と実体（ram.s）の対応と、
  未参照変数を確認する。`python3 debug/ram_xref.py --check`
- `rng_sim.py`: 乱数生成のシミュレーションと境界値確認。
- `sound_sim.py`: 譜面エンジンのシミュレーション。
- `verify_period_table.py`: ノート番号→APU周期表が式と一致するか確認する。
- `chr_to_png.py`: CHR-ROMをPNGに描く。
- `ascii_art_conv.py`: ASCIIアート変換の補助。
