#!/usr/bin/env python3
"""
gen_dtmf_table.py - DTMFのキー配置と、各周波数群のNES Pulseタイマ値の表を
生成し、src/dtmf_table.s として書き出す。

DTMFは、低群(行)の1周波数と高群(列)の1周波数を同時に鳴らして1つのキーを
表す。低群をPulse1、高群をPulse2に割り当てる。

  低群(行) 697 / 770 / 852 / 941 Hz
  高群(列) 1209 / 1336 / 1477 / 1633 Hz
  timer(f) = round(1789773 / (16 * f)) - 1

Pulseのタイマは11bitだが、DTMFの全周波数で値が255以下に収まる。
$4003/$4007(上位bit)へ書く値を常に0にできるのは、この前提による。
255を超える場合は、表を作らずに失敗する。
"""

from pathlib import Path

CPU_CLOCK_NTSC = 1789773.0
ROW_FREQS = (697, 770, 852, 941)
COL_FREQS = (1209, 1336, 1477, 1633)
KEY_CHARS = "123A456B789C*0#D"   # 添字 = 行*4+列


def timer(freq):
    return round(CPU_CLOCK_NTSC / (16 * freq)) - 1


def bytes_line(values):
    return "    .byte " + ", ".join(f"${v:02X}" for v in values)


def main():
    rows = [timer(f) for f in ROW_FREQS]
    cols = [timer(f) for f in COL_FREQS]
    too_big = [v for v in rows + cols if v > 255]
    if too_big:
        raise SystemExit(f"タイマ値が255を超えた: {too_big}")

    lines = []
    lines.append("; ============================================================")
    lines.append("; dtmf_table.s - DTMFのキー配置と、各周波数群のPulseタイマ値の表")
    lines.append("; tools/gen_dtmf_table.py により自動生成。手編集しないこと。")
    lines.append("; タイマ値は255以下のため、上位bitは常に0である。")
    lines.append("; ============================================================")
    lines.append("")
    lines.append(".export dtmf_key_char, dtmf_row_timer, dtmf_col_timer")
    lines.append("")
    lines.append(".segment \"RODATA\"")
    lines.append("")
    lines.append("; キーの文字。添字は 行*4+列。")
    lines.append("dtmf_key_char:")
    lines.append(f"    .byte \"{KEY_CHARS}\"")
    lines.append("")
    lines.append("; 行(低群 " + " / ".join(str(f) for f in ROW_FREQS) + " Hz)のタイマ値")
    lines.append("dtmf_row_timer:")
    lines.append(bytes_line(rows))
    lines.append("")
    lines.append("; 列(高群 " + " / ".join(str(f) for f in COL_FREQS) + " Hz)のタイマ値")
    lines.append("dtmf_col_timer:")
    lines.append(bytes_line(cols))
    lines.append("")

    out_path = Path(__file__).resolve().parent.parent / "src" / "dtmf_table.s"
    out_path.write_text("\n".join(lines), encoding="utf-8")
    print(f"wrote {out_path} (行{len(rows)}・列{len(cols)})")


if __name__ == "__main__":
    main()
