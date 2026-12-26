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
RAM変数は ram.inc を直接読み取って抽出する。ハードウェアレジスタは
本プロジェクトで使用する分を明示的に列挙する。
コード/データ側のラベル(`type=lab`)は .dbg からそのまま抽出する。
"""

import re
import sys
from pathlib import Path


def parse_dbg(dbg_path):
    """.dbg を読み、(name, val, seg) のラベル一覧を返す(type=labのみ)。"""
    labels = []
    with open(dbg_path, encoding="utf-8") as f:
        for line in f:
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
    return labels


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


def parse_ram_inc(path):
    """ram.inc から 'name = $hex' 形式の行を抽出する。"""
    entries = []
    pat = re.compile(r"^([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(\$[0-9A-Fa-f]+|\d+)\s*$")
    with open(path, encoding="utf-8") as f:
        for raw in f:
            code = raw.split(";", 1)[0].strip()
            if not code:
                continue
            m = pat.match(code)
            if not m:
                continue
            name, valtok = m.group(1), m.group(2)
            val = int(valtok[1:], 16) if valtok.startswith("$") else int(valtok)
            entries.append((name, val))
    return entries


HARDWARE_REGS = [
    ("PPUCTRL", 0x2000), ("PPUMASK", 0x2001), ("PPUSTATUS", 0x2002),
    ("OAMADDR", 0x2003), ("OAMDATA", 0x2004), ("PPUSCROLL", 0x2005),
    ("PPUADDR", 0x2006), ("PPUDATA", 0x2007), ("OAMDMA", 0x4014),
    ("JOYPAD1", 0x4016), ("JOYPAD2", 0x4017),
]


def build_mlb(dbg_path, ram_inc_path):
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

    for name, val in parse_ram_inc(ram_inc_path):
        add("R", val, name)

    for name, val in HARDWARE_REGS:
        add("G", val, name)

    raw_labels = parse_dbg(dbg_path)
    qualified = qualify_locals(raw_labels)
    for name, val, seg in qualified:
        if seg not in (0, 1):     # CODE / RODATA 以外は対象外
            continue
        if val < 0x8000:
            continue
        add("P", val - 0x8000, name)

    return lines


def main():
    if len(sys.argv) != 3:
        print("usage: dbg_to_mlb.py <template.dbg> <out.mlb>", file=sys.stderr)
        sys.exit(1)

    dbg_path = Path(sys.argv[1])
    out_path = Path(sys.argv[2])
    ram_inc_path = dbg_path.resolve().parent.parent / "src" / "ram.inc"

    lines = build_mlb(dbg_path, ram_inc_path)
    out_path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"wrote {len(lines)} labels to {out_path}")


if __name__ == "__main__":
    main()
