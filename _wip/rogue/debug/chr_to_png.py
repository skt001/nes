#!/usr/bin/env python3
"""
chr_to_png.py - CHR-ROM(src/ascii.chr)のタイルをPNGへ変換して目視確認する。

このプロジェクトはNESの実機・エミュレータでの見た目を、アセンブル結果
だけからは確認できない(ビルドが通ってもグラフィックが正しいとは限らない)。
本スクリプトはCHR-ROMの生の2bppタイルデータをデコードし、実際にどう
見えるかをPNGとして書き出すためのもの。開発中に何度も使うことになった
ため、後任のために整理して同梱する。

使用例(プロジェクトルートで実行する想定):
    # 印字可能ASCII(0x20-0x7E)全体をグリッド表示
    python3 debug/chr_to_png.py --grid --out /tmp/grid.png

    # 単一タイルを拡大表示(10進 or $16進 or 'A'のような1文字で指定可)
    python3 debug/chr_to_png.py --tile '@' --out /tmp/tile.png --scale 20

    # 指定タイルを実際の背景パレットで敷き詰めた時の見た目を確認
    # (例: タイル$00をclear_nametable相当で並べた場合の背景)
    python3 debug/chr_to_png.py --tile 0x00 --tiled --rows 4 --cols 6 \\
        --fg-color 255,255,255 --bg-color 0,0,0 --out /tmp/tiled.png

前半4KiB(スプライト用パターンテーブル0)と後半4KiB(背景用パターン
テーブル1)は本プロジェクトでは常に同一データのため、本スクリプトは
前半のみを見る(--use-background-halfで後半を見ることもできる)。
"""
import argparse
from pathlib import Path

try:
    from PIL import Image
except ImportError:
    raise SystemExit("Pillow が必要です: pip install Pillow --break-system-packages")

DEFAULT_CHR = Path(__file__).resolve().parent.parent / "src" / "ascii.chr"


def parse_code(s: str) -> int:
    """タイル番号の指定を解釈する。'$2A' / '0x2A' / '42' / 'A' のいずれも可。"""
    s = s.strip()
    if len(s) == 1:
        return ord(s)
    if s.startswith("$"):
        return int(s[1:], 16)
    if s.startswith("0x") or s.startswith("0X"):
        return int(s, 16)
    return int(s, 10)


def parse_color(s: str):
    parts = [int(p) for p in s.split(",")]
    if len(parts) != 3:
        raise ValueError("色は R,G,B の形式で指定してください(例: 255,255,255)")
    return tuple(parts)


def load_pattern_table(chr_path: Path, use_background_half: bool) -> bytes:
    data = chr_path.read_bytes()
    if len(data) != 8192:
        raise SystemExit(f"想定外のCHR-ROMサイズ: {len(data)} byte (8192を期待)")
    return data[4096:8192] if use_background_half else data[0:4096]


def tile_pixels(pattern_table: bytes, code: int):
    """タイル1枚を8x8の2bpp値(0-3)の二次元配列として返す。"""
    off = code * 16
    plane0 = pattern_table[off : off + 8]
    plane1 = pattern_table[off + 8 : off + 16]
    rows = []
    for y in range(8):
        row = []
        for x in range(8):
            b0 = (plane0[y] >> (7 - x)) & 1
            b1 = (plane1[y] >> (7 - x)) & 1
            row.append(b0 | (b1 << 1))
        rows.append(row)
    return rows


def render_tile(pattern_table, code, scale, fg=(255, 255, 255), bg=(0, 0, 0)):
    bits = tile_pixels(pattern_table, code)
    img = Image.new("RGB", (8 * scale, 8 * scale), bg)
    px = img.load()
    for y in range(8):
        for x in range(8):
            if bits[y][x]:  # このフォントは1bpp相当(値0=背景色、非0=前景色)として扱う
                for dx in range(scale):
                    for dy in range(scale):
                        px[x * scale + dx, y * scale + dy] = fg
    return img


def render_grid(pattern_table, codes, cols, scale, fg=(255, 255, 255), bg=(0, 0, 0)):
    rows_n = (len(codes) + cols - 1) // cols
    img = Image.new("RGB", (cols * 8 * scale, rows_n * 8 * scale), (64, 64, 64))
    for i, code in enumerate(codes):
        tile_img = render_tile(pattern_table, code, scale, fg, bg)
        img.paste(tile_img, ((i % cols) * 8 * scale, (i // cols) * 8 * scale))
    return img


def render_tiled(pattern_table, code, rows, cols, scale, fg, bg):
    """1種類のタイルを rows x cols に敷き詰める。背景クリア時の見た目の
    再現など、『同じタイルがネームテーブル全体に並んだらどう見えるか』
    を確認する用途を想定。"""
    tile_img = render_tile(pattern_table, code, scale, fg, bg)
    img = Image.new("RGB", (8 * scale * cols, 8 * scale * rows), bg)
    for r in range(rows):
        for c in range(cols):
            img.paste(tile_img, (c * 8 * scale, r * 8 * scale))
    return img


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--chr", type=Path, default=DEFAULT_CHR, help="CHR-ROMファイル(既定: src/ascii.chr)")
    ap.add_argument("--use-background-half", action="store_true", help="後半4KiB(背景用パターンテーブル1)を見る")
    ap.add_argument("--tile", type=str, help="単一タイルを表示(例: '@', '0x40', '$40', '64')")
    ap.add_argument("--grid", action="store_true", help="印字可能ASCII(0x20-0x7E)全体をグリッド表示")
    ap.add_argument("--tiled", action="store_true", help="--tileで指定したタイルを--rows x --colsで敷き詰める")
    ap.add_argument("--rows", type=int, default=4)
    ap.add_argument("--cols", type=int, default=16)
    ap.add_argument("--scale", type=int, default=8, help="1タイル(8x8)を何倍に拡大するか")
    ap.add_argument("--fg-color", type=str, default="255,255,255", help="前景色 R,G,B(既定は白)")
    ap.add_argument("--bg-color", type=str, default="0,0,0", help="背景色 R,G,B(既定は黒)")
    ap.add_argument("--out", type=Path, required=True, help="出力PNGパス")
    args = ap.parse_args()

    pattern_table = load_pattern_table(args.chr, args.use_background_half)
    fg = parse_color(args.fg_color)
    bg = parse_color(args.bg_color)

    if args.grid:
        codes = list(range(0x20, 0x7F))
        img = render_grid(pattern_table, codes, args.cols, args.scale, fg, bg)
    elif args.tile is not None and args.tiled:
        code = parse_code(args.tile)
        img = render_tiled(pattern_table, code, args.rows, args.cols, args.scale, fg, bg)
    elif args.tile is not None:
        code = parse_code(args.tile)
        img = render_tile(pattern_table, code, args.scale, fg, bg)
    else:
        raise SystemExit("--tile か --grid のいずれかを指定してください")

    args.out.parent.mkdir(parents=True, exist_ok=True)
    img.save(args.out)
    print(f"wrote {args.out}")


if __name__ == "__main__":
    main()
