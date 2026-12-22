#!/usr/bin/env python3
"""
rng_sim.py - src/rng.s (rng_init / rng_next) をPythonへ忠実に移植したもの。

このプロジェクトの開発環境にはNESエミュレータが無く、実機での動作は
確認できない。RNGを使う機能(敵の出現位置、背景の星配置など)を
「大量に試行した時の統計的な性質」だけでも実機無しに検証できるよう、
6502側のロジックをそのままPythonへ写した。

新しくRNGを使う機能を追加した際は、6502側のコードだけでなく、まず
ここに同じロジックを移植してから多数のseedで検証すると安全。

rng_index255 は255→0のラップアラウンド時、次のindexとして参照する
前に255から0へ補正してから rng_table_255 を読む(有効indexは
0-254、詳細は src/rng.s 参照)。--verify-fix で、この境界値
(seed=255)が例外なく処理できることを確認できる。

使用例(プロジェクトルートで実行する想定):
    # 通常のseedで、二画面分(=starfield.sと同じ回数)乱数を引いた時の
    # 分布を確認する
    python3 debug/rng_sim.py --stats --seeds 0,1,77,128,254

    # rng_table_256 / rng_table_255 それ自体の偏りを確認する
    python3 debug/rng_sim.py --uniformity

    # rng_index255の境界値(seed=255)を確認する
    python3 debug/rng_sim.py --verify-fix
"""
import argparse
from collections import Counter
from pathlib import Path

DEFAULT_TABLE = Path(__file__).resolve().parent.parent / "src" / "rng_table.s"


def load_tables(path: Path):
    """rng_table.s から rng_table_256(256byte)・rng_table_255(255byte)を
    出現順に読み取る。ラベル名ではなく `.byte` 行の出現順に依存する
    簡易パーサ(このプロジェクトの生成スクリプトの出力形式に合わせたもの)。"""
    values = []
    for line in path.read_text().splitlines():
        line = line.strip()
        if line.startswith(".byte"):
            for tok in line[len(".byte"):].split(","):
                tok = tok.strip()
                if tok.startswith("$"):
                    values.append(int(tok[1:], 16))
    if len(values) != 511:
        raise SystemExit(f"想定外の要素数: {len(values)} (256+255=511を期待)。"
                          " テーブルの並び順が変わっていないか確認してください。")
    return values[0:256], values[256:511]


class Rng:
    """rng.s の rng_init / rng_next を忠実に再現したもの(修正後の挙動)。

    rng_index255が255(rng_table_255の有効indexは0-254)の状態で
    next()が呼ばれた場合、読む前に0へ補正する。
    """

    def __init__(self, rng256, rng255):
        self.rng256 = rng256
        self.rng255 = rng255
        self.idx256 = 0
        self.idx255 = 0

    def next(self):
        v256 = self.rng256[self.idx256]
        self.idx256 = (self.idx256 + 1) & 0xFF

        if self.idx255 == 255:
            self.idx255 = 0   # 範囲外なので読む前に0へ補正する
        v255 = self.rng255[self.idx255]

        self.idx255 = (self.idx255 + 1) & 0xFF  # Yレジスタは8bitでラップする(実機の挙動)
        if self.idx255 == 255:
            self.idx255 = 0

        return v256 ^ v255

    def init(self, seed: int):
        """rng_init(A=seed) を再現する。"""
        self.idx255 = seed & 0xFF
        for _ in range(seed & 0xFF):
            self.next()
        self.idx256 = (seed ^ 0xA5) & 0xFF


def cmd_uniformity(rng256, rng255):
    for name, table, mask in (("rng_table_256", rng256, 0xFF), ("rng_table_255", rng255, 0x1F)):
        c = Counter(v & mask for v in table)
        print(f"{name}: 下位{mask.bit_length()}bit(0-{mask})の出現回数 "
              f"min={min(c.values())} max={max(c.values())} "
              f"(理想は {len(table)/(mask+1):.2f} 前後)")


def cmd_stats(rng256, rng255, seeds, draws):
    for seed in seeds:
        r = Rng(rng256, rng255)
        r.init(seed)
        vals = [r.next() for _ in range(draws)]
        c = Counter(v & 0x1F for v in vals)
        nonzero_ratio = sum(1 for v in vals if (v & 0x1F) < 5) / len(vals)  # starfield.sのAND $1F・5種割当を仮定
        print(f"seed={seed:3d}: {draws}回抽選, 下位5bit分布 min={min(c.values())} max={max(c.values())}, "
              f"『0-4』の出現率={nonzero_ratio:.1%} (starfield.s相当の設定なら理論値5/32={5/32:.1%})")


def cmd_verify_fix(rng256, rng255):
    print("修正済みバグの境界値(frame_counter=255でrng_initが呼ばれる場合)を確認します...")
    r = Rng(rng256, rng255)
    r.init(255)
    print(f"  例外なく完了: idx256={r.idx256} idx255={r.idx255}")
    print("  (修正前はrng_table_255の範囲外読み出しが発生していた箇所)")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--table", type=Path, default=DEFAULT_TABLE, help="rng_table.sのパス(既定: src/rng_table.s)")
    ap.add_argument("--uniformity", action="store_true", help="rng_table_256/255自体の偏りを確認する")
    ap.add_argument("--stats", action="store_true", help="指定seedで抽選した際の分布を確認する")
    ap.add_argument("--seeds", type=str, default="0,1,77,128,254", help="--stats用のseed(カンマ区切り)")
    ap.add_argument("--draws", type=int, default=1920, help="--stats用の抽選回数(既定は星背景と同じ1920=2画面分)")
    ap.add_argument("--verify-fix", action="store_true", help="rng_index255境界値バグの修正を確認する")
    args = ap.parse_args()

    rng256, rng255 = load_tables(args.table)

    if not (args.uniformity or args.stats or args.verify_fix):
        args.stats = True  # 引数なしなら基本統計だけ表示する

    if args.uniformity:
        cmd_uniformity(rng256, rng255)
    if args.stats:
        seeds = [int(s) for s in args.seeds.split(",")]
        cmd_stats(rng256, rng255, seeds, args.draws)
    if args.verify_fix:
        cmd_verify_fix(rng256, rng255)


if __name__ == "__main__":
    main()
