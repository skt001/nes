#!/usr/bin/env python3
"""
dbg_to_mlb.py - cc65/ld65 の .dbg (--dbgfile) から Mesen 用の .mlb
ラベルファイルを生成する。

.mlb書式(Mesenが解釈する簡易テキスト形式。1行1ラベル):
    Type:Address:Label[:Comment]
    Type:  R = 内部RAM ($0000-$07FF)
           G = レジスタ(CPUアドレス空間上の名前付きアドレス。PPU/APU等)
           P = PRG-ROM(バンク0基準のオフセット。今回はNROM/バンク切替
               なしなので CPUアドレス($8000-$FFFF) - $8000 で求まる)
    Address: 16進数、プレフィックスなし

.dbgの `type=equ` シンボルは、実際のメモリアドレスを指すもの
(ram.inc由来のRAM変数)と、単なる数値定数(BTN_A や STATE_TITLE 等)が
区別なく混在しているため、後者を誤ってアドレスラベル化しないよう、
RAM変数もコード/データ側のラベルも、`type=lab` シンボルを
セグメント名で振り分けて .dbg から抽出する(CODE/RODATA は P、
ZEROPAGE/OAM_BUF_SEG/BSS は R)。ハードウェアレジスタは
本プロジェクトで使用する分を明示的に列挙する。
"""

import sys
from pathlib import Path


SEG_TYPES = {"CODE": "P", "RODATA": "P",
             "ZEROPAGE": "R", "OAM_BUF_SEG": "R", "BSS": "R"}


def parse_dbg(dbg_path):
    """.dbg を読み、(セグメントID→名前, [(name, val, seg)]) を返す。"""
    segments = {}
    labels = []
    with open(dbg_path, encoding="utf-8") as f:
        for line in f:
            if line.startswith("seg\t"):
                fields = {}
                for part in line.strip().split("\t", 1)[1].split(","):
                    if "=" in part:
                        k, v = part.split("=", 1)
                        fields[k] = v
                if "id" in fields and "name" in fields:
                    segments[int(fields["id"])] = fields["name"].strip('"')
                continue
            if not line.startswith("sym\t"):
                continue
            rest = line.strip().split("\t", 1)[1]
            fields = {}
            for part in rest.split(","):
                if "=" in part:
                    k, v = part.split("=", 1)
                    fields[k] = v
            if fields.get("type") != "lab":
                continue
            if "val" not in fields or "seg" not in fields:
                continue
            name = fields["name"].strip('"')
            val = int(fields["val"], 16)
            seg = int(fields["seg"])
            labels.append((name, val, seg))
    return segments, labels


def qualify_locals(labels):
    """
    '@'始まりのローカルラベルを、直前(アドレス的に手前)にある
    通常ラベル(=概ねプロシージャの先頭)の名前で修飾する。
    (scopeレコードのparent/scope IDを辿るより、アドレス順で解決する
    方が単純かつ確実なため、この方式を採る)
    """
    by_seg = {}
    for name, val, seg in labels:
        by_seg.setdefault(seg, []).append((name, val))

    proc_starts = {
        seg: sorted(((v, n) for n, v in entries if not n.startswith("@")))
        for seg, entries in by_seg.items()
    }

    result = []
    for name, val, seg in labels:
        if name.startswith("@"):
            starts = proc_starts.get(seg, [])
            owner = None
            for start_val, start_name in starts:
                if start_val <= val:
                    owner = start_name
                else:
                    break
            qname = f"{owner}_{name[1:]}" if owner else name[1:]
        else:
            qname = name
        result.append((qname, val, seg))
    return result


HARDWARE_REGS = [
    ("PPUCTRL", 0x2000), ("PPUMASK", 0x2001), ("PPUSTATUS", 0x2002),
    ("OAMADDR", 0x2003), ("OAMDATA", 0x2004), ("PPUSCROLL", 0x2005),
    ("PPUADDR", 0x2006), ("PPUDATA", 0x2007),
    ("SND1_CTRL", 0x4000), ("SND1_SWEEP", 0x4001),
    ("SND1_LO", 0x4002), ("SND1_HI", 0x4003),
    ("SND2_CTRL", 0x4004), ("SND2_SWEEP", 0x4005),
    ("SND2_LO", 0x4006), ("SND2_HI", 0x4007),
    ("TRI_CTRL", 0x4008), ("TRI_LO", 0x400A), ("TRI_HI", 0x400B),
    ("NOISE_CTRL", 0x400C), ("NOISE_FREQ", 0x400E), ("NOISE_LEN", 0x400F),
    ("DMC_CTRL", 0x4010), ("DMC_LOAD", 0x4011),
    ("DMC_ADDR", 0x4012), ("DMC_LEN", 0x4013),
    ("OAMDMA", 0x4014), ("SND_STATUS", 0x4015),
    ("JOYPAD1", 0x4016), ("JOYPAD2", 0x4017),
]


def build_mlb(dbg_path):
    seen = {}
    lines = []

    def add(mtype, addr, name):
        key = name
        n = 1
        while key in seen and seen[key] != (mtype, addr):
            n += 1
            key = f"{name}_{n}"
        if key in seen:
            return
        seen[key] = (mtype, addr)
        lines.append(f"{mtype}:{addr:X}:{key}")

    for name, val in HARDWARE_REGS:
        add("G", val, name)

    segments, raw_labels = parse_dbg(dbg_path)
    qualified = qualify_locals(raw_labels)
    for name, val, seg in qualified:
        mtype = SEG_TYPES.get(segments.get(seg, ""))
        if mtype == "P":
            if val < 0x8000:
                continue
            add("P", val - 0x8000, name)
        elif mtype == "R":
            add("R", val, name)

    return lines


def main():
    if len(sys.argv) != 3:
        print("usage: dbg_to_mlb.py <template.dbg> <out.mlb>", file=sys.stderr)
        sys.exit(1)

    dbg_path = Path(sys.argv[1])
    out_path = Path(sys.argv[2])

    lines = build_mlb(dbg_path)
    out_path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"wrote {len(lines)} labels to {out_path}")


if __name__ == "__main__":
    main()
