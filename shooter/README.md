# STAR VECTOR

ASCII文字だけで描く縦スクロールシューティング。NES ASCIIテンプレート
（`../template/`）をコピーして作ったプロジェクトで、テンプレートの
思想（ASCII一致CHR、文字で書く譜面、状態ごとの独立ループ、完全同期と
処理落ちカウンタ、固定ROMサイズ）をそのまま使う。開発規約は
`doc/CONVENTIONS.md`、譜面仕様は `doc/SCORE_SPEC.txt` を参照する。

3ステージ＋周回、敵5種、ボス3種。タイトルでCONFIGを選ぶと残機
（1〜9）とボム（0〜5）を設定できる。ボス撃破で必ず1UPが落ちる。
パワー最大時にPを取ると、ボム在庫を消費せずボム効果が発動する。

## 操作

- 十字キー: 移動
- A: ショット
- B: ボム
- START: ゲーム開始／ポーズ
- SELECT: ポーズ中にタイトルへ戻る

## ビルド方法

```sh
make               # build/shooter.nes ほか、デバッグ用ファイル一式を生成
make verify        # ビルドして debug/verify_rom.py で確認
make clean         # ビルド成果物を削除
```

ca65 / ld65 は `../.tools/cc65/bin/` があればそれを使い、無ければ
PATH上のものを使う。`build/shooter.nes` はMesen等のNESエミュレータで
実行できる。

## 構成

```text
src/            アセンブリソース一式
nrom256.cfg     ld65 リンカ設定（PRG/CHR/セグメント配置）
Makefile        ca65/ld65 の呼び出し
doc/            譜面仕様・開発規約・変更履歴
debug/          検証道具（debug/README.md参照）
tools/          生成・変換スクリプト（CHR・周期表・.dbg→.mlb変換）
build/          ビルド成果物（Makefileが生成）
```

譜面の再生は記述子方式である。タイトル・テンポ・譜面（SFXは優先度も）
を1組にした記述子を `bgm_data.s` / `sfx_data.s` に置き、
`sound_play_bgm` / `sound_play_sfx` へ渡す。形式は `src/sound.s` の
先頭に書いてある。

乱数は2テーブルXOR（周期65280）で、START押下時のフレームカウンタを
シードにする。HUDの更新はdirtyフラグ方式で、変わったときだけNMIが
転送する。
