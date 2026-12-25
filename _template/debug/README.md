# debug/ について

ビルド成果物・CHR-ROM・生成テーブル・RAM変数の参照関係を確認する
ツール一式と、ヘッドレスシミュレータ `nes_sim.c`。`tools/`(ビルド前に使う生成・変換)と
役割が異なるため分けてある。いずれもプロジェクトルートで実行する
(`python3 debug/スクリプト名.py`)。Pillowが必要なものがある。

- **verify_rom.py** ―― `.nes` のヘッダ・サイズ・ベクタと、状態遷移や
  スクロール初期化の置き場、サンプルスプライトの移動範囲を確認する。
  `--map build/template.map` でベクタとラベルの一致、`--symbol 名前` で
  RODATA上のシンボルの実バイト列を取り出せる。3つのサウンドエンジンが
  名前の違いを除いて同じ実装かも確認する(食い違いは警告のみ)。
- **ram_xref.py** ―― RAM変数の参照関係を `src/` から導出する。
  `--var 名前` で参照箇所、`--shared` で複数ファイルが書く変数、
  `--check` で `ram.s` と `ram.inc` の食い違い・未参照変数・「〜専用」
  記載と実際の参照のずれを検査する。任意利用でビルドの必須手順ではない。
- **rng_sim.py** ―― `src/rng.s` をPythonへ移植したもの。乱数を使う
  機能を追加する際、大量のseedで統計的性質を検証する。
  `--verify-fix` で境界値の挙動を確認できる。
- **sound_sim.py** ―― 譜面を解釈して正弦波で再生、または音声ファイルへ
  書き出す。譜面を耳で確認するのに使う(依存はスクリプト冒頭に記載)。
- **chr_to_png.py** ―― CHR-ROM(`src/ascii.chr`)のタイルをPNGへ変換して
  目視確認する。
- **verify_period_table.py** ―― `src/period_table.s` の値をAPU周波数
  計算式から直接再計算して照合する。
- **verify_dtmf_table.py** ―― `src/dtmf_table.s` のキー配置とタイマ値を、
  APU周波数計算式とDTMFの規格値から直接再計算して照合する。実周波数の
  誤差が規格の±1.5%以内かも確認する。
- **verify_morse_table.py** ―― `src/morse.s` の文字と符号の対応表を、
  標準のモールス符号表と照合する。`config.inc` のタイマ値から決まる
  周波数が目標700Hzの±1.5%以内かも確認する。
- **verify_num.py** ―― `src/num.s` の数値変換(16進2桁・4桁、10進3桁・5桁)を境界値で確認する。テンプレートを一時ディレクトリへ複写し、複写先の入口だけを検証用に差し替えてビルドし、同梱の `debug/nes_sim.c` のシミュレータで実行してRAM上の結果を照合する。ca65/ld65 は PATH、なければ `~/.local/bin` を探す。
- **nes_sim.c** ―― ヘッドレスNESシミュレータ(NROM)。入力の台本実行、画面のPPM出力、RAM読み出し、APU書き込み回数の集計ができる。ビルドは `cc -O2 -o /tmp/nes_sim debug/nes_sim.c`。使い方は引数なしで実行すると表示される。主な形は `nes_sim build/template.nes --frames 600 --input 30-32:S --dump 600:/tmp/out.ppm --ram 200,201` で、入力マスクは A B s(Select) S(Start) U D L R の文字で書く。
- **ascii_art_conv.py** ―― テキストの見た目幅などを測る補助。
