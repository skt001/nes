#!/usr/bin/env python3
"""
verify_morse_table.py - src/morse.s の文字と符号の対応表を、標準の
モールス符号表と直接・独立に照合する。あわせて、config.inc の
タイマ値から決まる周波数が目標700Hzに対して±1.5%以内であることも
確認する。

表の形式(src/morse.s 末尾): 添字は A-Z が0-25、0-9 が26-35。
1byteの下位3bitが符号の要素数(1-5)、上位5bitが要素を先頭から
並べたもの(bit7が先頭。1=長点、0=短点)。

使用例(プロジェクトルートで実行する想定):
    python3 debug/verify_morse_table.py
"""
import re
import sys
from pathlib import Path

SRC_DIR = Path(__file__).resolve().parent.parent / "src"
DEFAULT_TABLE = SRC_DIR / "morse.s"
DEFAULT_CONFIG = SRC_DIR / "config.inc"
CPU_CLOCK_NTSC = 1789773.0  # NES(NTSC)のCPU/APUクロック(Hz)
TARGET_FREQ = 700.0
TOLERANCE = 0.015

# 標準のモールス符号(国際モールス符号)。"."=短点、"-"=長点
STANDARD = {
    "A": ".-", "B": "-...", "C": "-.-.", "D": "-..", "E": ".",
    "F": "..-.", "G": "--.", "H": "....", "I": "..", "J": ".---",
    "K": "-.-", "L": ".-..", "M": "--", "N": "-.", "O": "---",
    "P": ".--.", "Q": "--.-", "R": ".-.", "S": "...", "T": "-",
    "U": "..-", "V": "...-", "W": ".--", "X": "-..-", "Y": "-.--",
    "Z": "--..",
    "0": "-----", "1": ".----", "2": "..---", "3": "...--",
    "4": "....-", "5": ".....", "6": "-....", "7": "--...",
    "8": "---..", "9": "----.",
}
ORDER = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"


def load_table(path: Path):
    """morse.s の morse_code_table ラベル以降の .byte 数値列を読む。"""
    values = []
    in_table = False
    for line in path.read_text(encoding="utf-8").splitlines():
        body = line.split(";", 1)[0].strip()
        if re.match(r"^morse_code_table:$", body):
            in_table = True
            continue
        if in_table:
            if body.startswith(".byte"):
                values += [int(t.strip()[1:], 16) for t in body[len(".byte"):].split(",")]
            elif body:
                break
    return values


def decode(value: int) -> str:
    """表の1byteを符号文字列へ戻す。要素数が範囲外なら空文字列。"""
    count = value & 0b111
    if not 1 <= count <= 5:
        return ""
    return "".join("-" if value & (1 << (7 - i)) else "." for i in range(count))


def load_timer(path: Path):
    """config.inc の MORSE_TIMER_LO の値を読む。"""
    for line in path.read_text(encoding="utf-8").splitlines():
        m = re.match(r"^MORSE_TIMER_LO\s*=\s*(\d+)", line)
        if m:
            return int(m.group(1))
    return None


def main():
    problems = []

    values = load_table(DEFAULT_TABLE)
    print(f"表の要素数: {len(values)} (期待 {len(ORDER)})")
    if len(values) != len(ORDER):
        problems.append(f"morse_code_table: 要素数が想定外 ({len(values)})")
    for ch, value in zip(ORDER, values):
        got = decode(value)
        want = STANDARD[ch]
        status = "OK" if got == want else "不一致"
        if got != want:
            problems.append(f"{ch}: 期待={want} 実際={got or '(要素数が範囲外)'} (byte=${value:02X})")
        print(f"  {ch} 期待={want:6s} 実際={got:6s} byte=${value:02X}  {status}")

    timer = load_timer(DEFAULT_CONFIG)
    if timer is None:
        problems.append("config.inc: MORSE_TIMER_LO が見つからない")
    else:
        want_timer = round(CPU_CLOCK_NTSC / (16.0 * TARGET_FREQ)) - 1
        got_freq = CPU_CLOCK_NTSC / (16.0 * (timer + 1))
        err = (got_freq - TARGET_FREQ) / TARGET_FREQ
        status = "OK"
        if timer != want_timer:
            status = "不一致"
            problems.append(f"MORSE_TIMER_LO: 期待={want_timer} 実際={timer}")
        if timer > 255:
            status = "255超"
            problems.append(f"MORSE_TIMER_LO: 255を超えた ({timer})")
        if abs(err) > TOLERANCE:
            status = "許容外"
            problems.append(f"周波数: 誤差 {err:+.2%} が±1.5%を超えた")
        print(f"  周波数 目標={TARGET_FREQ:.0f}Hz timer={timer} "
              f"実周波数={got_freq:.1f}Hz 誤差={err:+.2%}  {status}")

    if problems:
        print(f"不一致・問題: {len(problems)}件")
        for p in problems:
            print("  " + p)
        sys.exit(1)
    print("問題なし。morse_code_table は標準の符号表と一致した。")


if __name__ == "__main__":
    main()
