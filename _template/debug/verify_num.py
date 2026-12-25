#!/usr/bin/env python3
"""num.s の数値変換を、実際にコードを動かして境界値で確認する。

テンプレートを一時ディレクトリへ複写し、複写先の main.s だけを
検証用の入口に差し替えてビルドする。検証用の入口は各変換を呼び、
結果(num_buf)を test_results へ写して止まる。それを nes_sim で
実行し、RAM上の結果を期待値と照合する。製品コードには検証専用の
表示や分岐を残さない。

nes_sim.c は ../_wip/dungeon/debug/nes_sim.c を使う。
実行はプロジェクトルートで: python3 debug/verify_num.py
"""

import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
NES_SIM_C = ROOT.parent / "_wip" / "dungeon" / "debug" / "nes_sim.c"
SLOT = 6  # num_buf の大きさ(最大5文字+0終端)

# (手続き, 値, 期待する文字列)
CASES = [
    ("num_hex2", 0x00, "00"),
    ("num_hex2", 0x0A, "0A"),
    ("num_hex2", 0x9F, "9F"),
    ("num_hex2", 0xFF, "FF"),
    ("num_hex4", 0x0000, "0000"),
    ("num_hex4", 0x00FF, "00FF"),
    ("num_hex4", 0xABCD, "ABCD"),
    ("num_hex4", 0xFFFF, "FFFF"),
    ("num_dec3", 0, "000"),
    ("num_dec3", 9, "009"),
    ("num_dec3", 10, "010"),
    ("num_dec3", 99, "099"),
    ("num_dec3", 100, "100"),
    ("num_dec3", 255, "255"),
    ("num_dec5", 0, "00000"),
    ("num_dec5", 9, "00009"),
    ("num_dec5", 10, "00010"),
    ("num_dec5", 99, "00099"),
    ("num_dec5", 100, "00100"),
    ("num_dec5", 255, "00255"),
    ("num_dec5", 256, "00256"),
    ("num_dec5", 9999, "09999"),
    ("num_dec5", 10000, "10000"),
    ("num_dec5", 65535, "65535"),
]


def find_tool(name):
    path = shutil.which(name)
    if path:
        return path
    candidate = Path.home() / ".local" / "bin" / name
    if candidate.exists():
        return str(candidate)
    raise SystemExit(f"{name} が見つからない")


def harness_source():
    lines = [
        '.include "constants.inc"',
        '.include "ram.inc"',
        ".import num_hex2, num_hex4, num_dec3, num_dec5",
        ".export main, test_results",
        '.segment "BSS"',
        "",
        f"test_results: .res {len(CASES) * SLOT}",
        '.segment "CODE"',
        "",
        "; 破壊: A, X, Y (検証用の入口。戻らない)",
        ".proc main",
    ]
    for i, (func, value, _expected) in enumerate(CASES):
        lines.append(f"    lda #${value & 0xFF:02X}")
        if func in ("num_hex4", "num_dec5"):
            lines.append(f"    ldy #${(value >> 8) & 0xFF:02X}")
        lines.append(f"    jsr {func}")
        lines.append("    ldx #0")
        lines.append(f"@copy{i}:")
        lines.append("    lda num_buf,x")
        lines.append(f"    sta test_results+{i * SLOT},x")
        lines.append("    inx")
        lines.append(f"    cpx #{SLOT}")
        lines.append(f"    bne @copy{i}")
    lines += ["@stop:", "    jmp @stop", ".endproc", ""]
    return "\n".join(lines)


def main():
    if not NES_SIM_C.exists():
        raise SystemExit(f"nes_sim.c が見つからない: {NES_SIM_C}")
    ca65 = find_tool("ca65")
    ld65 = find_tool("ld65")

    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp) / "template"
        shutil.copytree(
            ROOT, work, ignore=shutil.ignore_patterns("build", "__pycache__")
        )
        (work / "src" / "main.s").write_text(harness_source())
        subprocess.run(
            ["make", f"CA65={ca65}", f"LD65={ld65}"],
            cwd=work, check=True, capture_output=True, text=True,
        )

        labels = {}
        for line in (work / "build" / "template.vice.lbl").read_text().splitlines():
            m = re.match(r"al ([0-9A-Fa-f]+) \.(\S+)$", line)
            if m:
                labels[m.group(2)] = int(m.group(1), 16)
        base = labels["test_results"]

        nes_sim = Path(tmp) / "nes_sim"
        subprocess.run(
            ["cc", "-O2", "-o", str(nes_sim), str(NES_SIM_C)],
            check=True, capture_output=True, text=True,
        )

        # nes_sim の --ram は1回に32アドレスまで。分けて読む。
        total = len(CASES) * SLOT
        ram = bytearray(total)
        for start in range(0, total, 32):
            addrs = ",".join(
                f"{base + i:X}" for i in range(start, min(start + 32, total))
            )
            out = subprocess.run(
                [str(nes_sim), str(work / "build" / "template.nes"),
                 "--frames", "10", "--ram", addrs],
                check=True, capture_output=True, text=True,
            ).stdout
            if "bad_opcodes=0" not in out:
                raise SystemExit(f"bad_opcodes が0でない:\n{out}")
            for addr, val in re.findall(r"\$([0-9A-F]{4})=([0-9A-F]{2})", out):
                ram[int(addr, 16) - base] = int(val, 16)

    failed = 0
    for i, (func, value, expected) in enumerate(CASES):
        slot = bytes(ram[i * SLOT:(i + 1) * SLOT])
        got = slot.split(b"\x00", 1)[0].decode("ascii", "replace")
        terminated = slot[len(expected)] == 0
        ok = got == expected and terminated
        if not ok:
            failed += 1
        print(f"{'OK ' if ok else 'NG '} {func}({value}) = {got!r}"
              f" (期待 {expected!r}, 0終端 {'あり' if terminated else 'なし'})")
    if failed:
        print(f"{failed}件不一致")
        return 1
    print(f"全{len(CASES)}件一致")
    return 0


if __name__ == "__main__":
    sys.exit(main())
