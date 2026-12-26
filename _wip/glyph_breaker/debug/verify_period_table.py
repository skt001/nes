#!/usr/bin/env python3
"""
verify_period_table.py - src/period_table.s の値を、
tools/gen_period_table.py を経由せず、NESのAPUパルスチャンネルの
周波数計算式から直接・独立に再計算して照合する。

「生成スクリプトの出力を、生成スクリプト自身で再検算しても、
 スクリプト自体に誤りがあれば気づけない」という理由で、計算式から
直接組み立て直して比較する用途の、生成スクリプトとは独立したツール。

使用例(プロジェクトルートで実行する想定):
    python3 debug/verify_period_table.py
"""
import sys
from pathlib import Path

DEFAULT_TABLE = Path(__file__).resolve().parent.parent / "src" / "period_table.s"
CPU_CLOCK_NTSC = 1789773.0  # NES(NTSC)のCPU/APUクロック(Hz)


def midi_note_freq(note: int) -> float:
    """MIDIノート番号(69=A4=440Hz)から周波数(Hz)を求める。"""
    return 440.0 * (2.0 ** ((note - 69) / 12.0))


def expected_period(note: int) -> int:
    """NESパルスチャンネルのタイマ値。$4002/$4003に書く11bit値。
    period = round(f_cpu / (16 * f_note)) - 1 を 0-2047 にクランプする。"""
    p = round(CPU_CLOCK_NTSC / (16.0 * midi_note_freq(note))) - 1
    return max(0, min(2047, p))


def load_period_table(path: Path):
    """period_table.s から period_lo / period_hi の.byte列を出現順に読む。"""
    values = []
    for line in path.read_text().splitlines():
        line = line.strip()
        if line.startswith(".byte"):
            for tok in line[len(".byte"):].split(","):
                tok = tok.strip()
                if tok.startswith("$"):
                    values.append(int(tok[1:], 16))
    if len(values) != 256:
        raise SystemExit(f"想定外の要素数: {len(values)} (period_lo 128 + period_hi 128 = 256を期待)")
    return values[0:128], values[128:256]


def main():
    period_lo, period_hi = load_period_table(DEFAULT_TABLE)

    mismatches = []
    for note in range(128):
        want = expected_period(note)
        got = period_lo[note] | (period_hi[note] << 8)
        if got != want:
            mismatches.append((note, want, got))

    print(f"検証したノート数: 128")
    if mismatches:
        print(f"不一致: {len(mismatches)}件")
        for note, want, got in mismatches[:20]:
            print(f"  note={note}: 期待値={want} 実際={got}")
    else:
        print("不一致なし。period_table.s は式から直接再計算した値と完全に一致した。")

    # 参考: テンプレートの譜面で使う音(C4=60 は基準、E5=76 は sfx_data.s)
    for note, name in ((60, "C4"), (76, "E5")):
        p = expected_period(note)
        print(f"参考: note={note} ({name}) 期待period={p}"
              f" freq={midi_note_freq(note):.2f}Hz")

    if mismatches:
        sys.exit(1)


if __name__ == "__main__":
    main()
