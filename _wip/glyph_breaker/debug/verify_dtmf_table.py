#!/usr/bin/env python3
"""
verify_dtmf_table.py - src/dtmf_table.s の値を、tools/gen_dtmf_table.py を
経由せず、NESのAPUパルスチャンネルの周波数計算式とDTMFの規格値から
直接・独立に照合する。

  - キー配置が標準の4x4(1234/5678/9 0 * #/ABCD 配置)であること
  - 各タイマ値が、式 round(f_cpu / (16 * f)) - 1 から直接求めた値と一致すること
  - タイマ値が255以下であること(上位bitを0で書く前提)
  - タイマ値から逆算した周波数が、規格の周波数に対して±1.5%以内であること

使用例(プロジェクトルートで実行する想定):
    python3 debug/verify_dtmf_table.py
"""
import re
import sys
from pathlib import Path

DEFAULT_TABLE = Path(__file__).resolve().parent.parent / "src" / "dtmf_table.s"
CPU_CLOCK_NTSC = 1789773.0  # NES(NTSC)のCPU/APUクロック(Hz)

# DTMFの規格値(ITU-T Q.23)
ROW_FREQS = (697, 770, 852, 941)
COL_FREQS = (1209, 1336, 1477, 1633)
KEYPAD = ("123A", "456B", "789C", "*0#D")
TOLERANCE = 0.015


def expected_timer(freq: float) -> int:
    return round(CPU_CLOCK_NTSC / (16.0 * freq)) - 1


def actual_freq(timer: int) -> float:
    return CPU_CLOCK_NTSC / (16.0 * (timer + 1))


def load_table(path: Path):
    """dtmf_table.s から、ラベルごとのデータ(文字列または数値列)を読む。"""
    data = {}
    label = None
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.split(";", 1)[0].strip()
        m = re.match(r"^(\w+):$", line)
        if m:
            label = m.group(1)
            data[label] = []
            continue
        if label and line.startswith(".byte"):
            body = line[len(".byte"):].strip()
            if body.startswith('"'):
                data[label] = body.strip('"')
            else:
                data[label] += [int(t.strip()[1:], 16) for t in body.split(",")]
    return data


def main():
    data = load_table(DEFAULT_TABLE)
    problems = []

    keys = data.get("dtmf_key_char")
    want_keys = "".join(KEYPAD)
    print(f"キー配置: {keys!r}")
    if keys != want_keys:
        problems.append(f"キー配置が標準と違う: 期待={want_keys!r}")

    for name, freqs in (("dtmf_row_timer", ROW_FREQS), ("dtmf_col_timer", COL_FREQS)):
        timers = data.get(name)
        if not isinstance(timers, list) or len(timers) != len(freqs):
            problems.append(f"{name}: 要素数が想定外 ({timers})")
            continue
        for freq, t in zip(freqs, timers):
            want = expected_timer(freq)
            got_freq = actual_freq(t)
            err = (got_freq - freq) / freq
            status = "OK"
            if t != want:
                status = "不一致"
                problems.append(f"{name}: {freq}Hz のタイマ値 期待={want} 実際={t}")
            if t > 255:
                status = "255超"
                problems.append(f"{name}: {freq}Hz のタイマ値が255を超えた ({t})")
            if abs(err) > TOLERANCE:
                status = "許容外"
                problems.append(f"{name}: {freq}Hz の誤差 {err:+.2%} が±1.5%を超えた")
            print(f"  {name:15s} {freq:5d}Hz timer={t:3d} 実周波数={got_freq:7.1f}Hz 誤差={err:+.2%}  {status}")

    if problems:
        print(f"不一致・問題: {len(problems)}件")
        for p in problems:
            print("  " + p)
        sys.exit(1)
    print("問題なし。dtmf_table.s は式と規格値から直接求めた内容と一致した。")


if __name__ == "__main__":
    main()
