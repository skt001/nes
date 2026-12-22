#!/usr/bin/env python3
"""
gen_period_table.py - MIDIノート番号(0-127)からNES Pulseチャンネルの
period値(11bit)への変換テーブルを生成し、src/period_table.s として
書き出す。

  freq(n)   = 440 * 2^((n-69)/12)
  period(n) = round(1789773 / (16 * freq(n))) - 1

11bit(0-2047)を超える値(主に低音側、note0/13等の未使用領域を含む)は
2047へクランプする(実用域では参照されない値だが、誤って参照された
場合にも異常な周期にならないようにする安全策)。
"""

from pathlib import Path

CPU_CLOCK_NTSC = 1789773.0
MAX_PERIOD = 2047


def freq(note):
    return 440.0 * (2 ** ((note - 69) / 12))


def period(note):
    p = round(CPU_CLOCK_NTSC / (16 * freq(note))) - 1
    if p < 0:
        p = 0
    if p > MAX_PERIOD:
        p = MAX_PERIOD
    return p


def main():
    periods = [period(n) for n in range(128)]
    lo = [p & 0xFF for p in periods]
    hi = [(p >> 8) & 0xFF for p in periods]

    clamped = [n for n in range(128) if period(n) == MAX_PERIOD and
               round(CPU_CLOCK_NTSC / (16 * freq(n))) - 1 > MAX_PERIOD]
    if clamped and clamped == list(range(clamped[0], clamped[-1] + 1)):
        clamped_desc = f"note {clamped[0]}-{clamped[-1]}"
    elif clamped:
        clamped_desc = "note " + ",".join(str(n) for n in clamped)
    else:
        clamped_desc = "(none)"

    lines = []
    lines.append("; ============================================================")
    lines.append("; period_table.s - MIDIノート番号(添字0-127) -> Pulse periodの表")
    lines.append("; tools/gen_period_table.py により自動生成。手編集しないこと。")
    lines.append(f"; 実用域外(period>{MAX_PERIOD})はクランプ済み: {clamped_desc}")
    lines.append("; ============================================================")
    lines.append("")
    lines.append(".export period_lo, period_hi")
    lines.append("")
    lines.append(".segment \"RODATA\"")
    lines.append("")
    lines.append("period_lo:")
    for i in range(0, 128, 16):
        chunk = ", ".join(f"${b:02X}" for b in lo[i:i+16])
        lines.append(f"    .byte {chunk}")
    lines.append("")
    lines.append("period_hi:")
    for i in range(0, 128, 16):
        chunk = ", ".join(f"${b:02X}" for b in hi[i:i+16])
        lines.append(f"    .byte {chunk}")
    lines.append("")

    out_path = Path(__file__).resolve().parent.parent / "src" / "period_table.s"
    out_path.write_text("\n".join(lines), encoding="utf-8")
    print(f"wrote {out_path} ({len(periods)} entries, {len(clamped)} clamped)")


if __name__ == "__main__":
    main()
