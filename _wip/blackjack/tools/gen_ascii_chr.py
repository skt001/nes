#!/usr/bin/env python3
"""
gen_ascii_chr.py - 「タイル番号 = ASCIIコード」規約に沿った、印字可能
ASCII (0x20-0x7E) の8x8ビットマップフォントを生成し、CHR-ROM(8KiB)
として書き出す。

- フォントは DejaVu Sans Mono Bold (Bitstream Vera License, 再配布可)
  を小サイズで直接描画し、8x8へ2値化したもの。8x8という制約上、
  完全に整った書体ではなく「実用最低限」の品質(0とO等、一部字形が
  近い文字はある)。あくまでCHR-ROM未確定時のプレースホルダ用途。
- 背景(パターンテーブル1)とスプライト(パターンテーブル0)の両方に
  同一のフォントデータを格納する。これにより、タイル番号が同じなら
  背景・スプライトのどちらで使っても同じ見た目になる(「見た目も
  背景とスプライトで一致させる」という方針に対応)。
- タイル$00(ASCIIのNUL、印字可能域0x20-0x7Eの範囲外)は生成対象と
  せず、常に空白(16byte全0)のままにする。$20(スペース)は可視ピクセルを
  持たないため、自然に何も描画しないタイルになる(clear_nametableの
  埋め値や文字列中の空白はいずれも$20を使う)。
"""

from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

FONT_PATH = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf"
RENDER_SIZE = 9
Y_OFFSET = -1
X_OFFSET = 0
THRESHOLD = 110


def char_bits(ch, font):
    img = Image.new("L", (8, 8), 0)
    draw = ImageDraw.Draw(img)
    draw.text((X_OFFSET, Y_OFFSET), ch, fill=255, font=font)
    px = img.load()
    return [[1 if px[x, y] >= THRESHOLD else 0 for x in range(8)] for y in range(8)]


def bits_to_tile_bytes(bits):
    """8x8の0/1グリッドをNES CHRタイル形式(16byte: plane0 8byte + plane1 8byte)へ。
    plane1は使わず(単色フォントのため)全0。bit7=左端(x=0)、bit0=右端(x=7)。"""
    plane0 = bytearray(8)
    for y in range(8):
        b = 0
        for x in range(8):
            if bits[y][x]:
                b |= (1 << (7 - x))
        plane0[y] = b
    plane1 = bytes(8)
    return bytes(plane0) + plane1


def build_pattern_table():
    font = ImageFont.truetype(FONT_PATH, RENDER_SIZE)
    table = bytearray(16 * 256)   # 256タイル x 16byte = 4096byte (1パターンテーブル分)
    for code in range(0x20, 0x7F):   # 印字可能ASCII: space(0x20) - ~(0x7E)
        ch = chr(code)
        bits = char_bits(ch, font)
        tile = bits_to_tile_bytes(bits)
        table[code * 16:(code + 1) * 16] = tile
    return bytes(table)


def main():
    out_dir = Path(__file__).resolve().parent.parent / "src"
    pattern_table = build_pattern_table()          # 4096 byte
    chr_rom = pattern_table + pattern_table          # sprite用 + BG用 (同一フォント) = 8192 byte
    assert len(chr_rom) == 8192, len(chr_rom)

    out_path = out_dir / "ascii.chr"
    out_path.write_bytes(chr_rom)
    print(f"wrote {len(chr_rom)} bytes to {out_path}")


if __name__ == "__main__":
    main()
