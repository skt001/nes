#!/usr/bin/env python3
"""
gen_rng_table.py - RNG.md記載のRND_256/RND_255テーブルをそのまま
src/rng_table.s へ書き出す。値はRNG.mdからの転記(手編集による
誤記を避けるため、生成スクリプト経由に統一している)。

RND_256: 256要素、0x00-0xFFの全値を重複なく1回ずつ含む。
RND_255: 255要素、重複なし。0-255のうち欠けている値は0x34(RNG.md本文の
         想定とは異なり0x00ではない。tools実行時にも欠落値を検証・出力する)。
"""

from pathlib import Path

RND_256 = """
96 14 B2 1A AE B8 16 C9 E9 8F 08 80 03 B6 92 C2
27 C6 B3 E2 FE 3B 8D 42 0C 0F 45 BE 74 86 C0 DE
87 E6 FD E4 4A 21 7A 79 95 44 68 3F 67 E5 E3 23
F2 D7 43 09 55 E1 59 AA 2A 9F A2 17 6C F1 AD 54
DD 78 4C 00 E7 6B 3A 65 FA 5E 9A 36 1D 69 EA C7
A6 AB 62 B7 58 EF 56 41 D0 C3 47 18 24 10 39 3D
61 DA 77 A5 51 8A 13 D6 BB 49 7E 9D D9 B4 EC 83
F5 7C E8 3E 73 46 DC 2D 91 F6 C4 70 05 4B 12 84
6A 34 ED C8 F7 2C 06 40 2F 8C 2E 81 D3 35 CC 6D
FC 8B FF 4E 25 9C 0A D4 26 50 37 28 CA 9E 4D 2B
C1 7B A4 C5 EB D1 20 AC 66 A3 BC 5B 9B 71 8E F4
19 33 1C 38 B9 4F CB BD 7F 89 B1 CD 57 0B 85 CE
CF 5A A8 97 5D 76 07 93 0D 63 0E BA 53 6F DB 98
A1 3C 99 A0 94 48 5C 6E D8 DF 11 AF D2 F9 82 52
F0 FB 15 EE 1B 88 32 22 B5 D5 BF F3 A7 90 31 1F
B0 E0 A9 29 F8 02 64 04 01 72 1E 7D 30 60 75 5F
"""

RND_255 = """
B9 94 D6 6D 73 E1 FF 8C F9 0E DC 64 57 F1 EC 44
7A E2 09 1C 29 37 2B 91 02 9C E5 76 7C 1A 04 E7
97 69 FA EA 9B 28 C0 A8 D1 B1 74 E8 B0 D5 A0 BB
1F 22 C7 0B 58 06 0C FB 6F 88 BA EE 4C 24 81 AE
48 DD 68 EF 72 9A DA 67 C5 DE 3B 86 54 11 D3 8A
62 2C D9 40 F8 CD F7 8D 45 E6 5A BD 55 65 6A BF
0F A3 AA CF 8F CA 5C 6E 95 30 3E DF B3 9D E9 87
39 0D B5 36 63 51 D7 FC A7 7F C3 26 4B 4D C4 77
0A 05 A2 42 19 21 17 4A 66 C1 1B 7E 59 AC 49 E0
8E A4 D0 1E 1D FE 2D 5B 83 D2 D4 85 52 3D A5 61
A1 C6 B7 BC 82 F3 7B 4F E3 F5 32 FD 6C AB 14 56
5D 3A 75 46 80 33 38 F6 5E 16 47 03 ED 4E B6 B8
F0 35 53 13 78 18 7D 60 B4 93 12 70 79 50 F2 41
98 EB CC BE 9F 5F 3C 08 E4 6B AF D8 C8 B2 3F CB
20 27 2A 25 07 92 8B 2F A9 DB 71 90 10 C9 01 00
C2 A6 9E 43 2E 89 F4 AD 99 CE 31 23 15 96 84
"""


def parse(text):
    return [int(x, 16) for x in text.split()]


def main():
    table256 = parse(RND_256)
    table255 = parse(RND_255)

    assert len(table256) == 256, len(table256)
    assert len(set(table256)) == 256, "RND_256に重複がある"
    assert len(table255) == 255, len(table255)
    assert len(set(table255)) == 255, "RND_255に重複がある"

    missing = sorted(set(range(256)) - set(table255))
    print(f"RND_255から欠けている値: {[hex(v) for v in missing]}")

    lines = []
    lines.append("; ============================================================")
    lines.append("; rng_table.s - RNG.md記載のRND_256/RND_255テーブル")
    lines.append("; tools/gen_rng_table.py により自動生成。手編集しないこと。")
    lines.append(f"; RND_255から欠けている値: {', '.join(hex(v) for v in missing)}")
    lines.append("; ============================================================")
    lines.append("")
    lines.append(".export rng_table_256, rng_table_255")
    lines.append("")
    lines.append(".segment \"RODATA\"")
    lines.append("")
    lines.append("rng_table_256:")
    for i in range(0, 256, 16):
        chunk = ", ".join(f"${b:02X}" for b in table256[i:i + 16])
        lines.append(f"    .byte {chunk}")
    lines.append("")
    lines.append("rng_table_255:")
    for i in range(0, 255, 16):
        chunk = ", ".join(f"${b:02X}" for b in table255[i:i + 16])
        lines.append(f"    .byte {chunk}")
    lines.append("")

    out_path = Path(__file__).resolve().parent.parent / "src" / "rng_table.s"
    out_path.write_text("\n".join(lines), encoding="utf-8")
    print(f"wrote {out_path} (256+255 entries)")


if __name__ == "__main__":
    main()
