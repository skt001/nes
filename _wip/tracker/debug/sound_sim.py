#!/usr/bin/env python3
# /// script
# requires-python = ">=3.9"
# dependencies = ["numpy", "soundfile", "sounddevice"]
# ///
"""sound_sim.py - 譜面およびドライバ仕様書 (spec_c) の再生テスト用ドライバ。

譜面テキストを仕様どおりに解釈し、正弦波で直接再生またはファイルに書き出す。
"""

import argparse
import os
import sys

SR = 44100            # サンプルレート
TICK_SEC = 1.0 / 60   # 1 tick = 1/60 秒
RAMP_SEC = 0.005      # 発音・切断時のクリック防止ランプ
SILENT = 0x20         # 無音の音
HEX = b"0123456789abcdefABCDEF"
FORMATS = {".wav": ("WAV", "PCM_16"), ".ogg": ("OGG", "VORBIS"), ".mp3": ("MP3", "MPEG_LAYER_III")}

USAGE_TEXT = r"""使い方:
  uv run sound_sim.py '譜面'                直接再生
  uv run sound_sim.py -i 入力.txt           ファイルの譜面を直接再生
  uv run sound_sim.py '譜面' -o out.wav     書き出し (.wav / .mp3 / .ogg)
  --tick N (1音=Nティック, 1/60秒単位) / --vol N (0-100)
詳細とコマンド例は -h を参照。"""

EPILOG = r"""コマンド例:
  uv run sound_sim.py 'AAAA'                     直接再生 (A を4回)
  uv run sound_sim.py 'AAAA' --tick 10 --vol 30  速さと音量を指定
  uv run sound_sim.py -i input.txt               ファイルの譜面を直接再生
  uv run sound_sim.py -i input.txt -o out.wav    WAV に書き出し (.mp3 / .ogg も可)
  uv run sound_sim.py '\$02ABC\$03'               A を発音し B と C を接続 (レガート)
  uv run sound_sim.py '\$02AAA\$03' -o tie.ogg    A を3単位長のタイで鳴らす
  uv run sound_sim.py 'A\$0DB' --max-loops 5      CR を含む譜面は上限回数で止まる

注意:
  ・譜面はシェルの単一引用符 '...' で囲む ("..." だと \$ がシェルに解釈される)。
  ・仕様上、LF(0x0A) は予約の制御記号で無視される。CR(0x0D) は先頭復帰になるため、
    改行コードが CRLF のファイルは意図せず繰り返し再生される。
  ・1音=1単位長。既定は --tick 30 (0.5秒)。120BPM で1音を四分音符とした値。
  ・ノート番号はコード値そのまま。440Hz を 69 (MIDI の A4) とする平均律の正弦波。
  ・直接再生には PortAudio (Linux は libportaudio2 など) と音声出力が必要。
    使えない場合は -o でファイルに書き出す。
"""


def tokenize(data):
    """バイト列を文字コード列に変換する。\\$HH を最優先で解決する。"""
    codes = []
    bad = 0
    i = 0
    n = len(data)
    while i < n:
        b = data[i]
        if b == 0x5C:  # '\'
            m = data[i + 1:i + 4]
            if len(m) == 3 and m[0] == 0x24 and m[1] in HEX and m[2] in HEX:
                codes.append(int(m[1:].decode("ascii"), 16))
                i += 4
                continue
            bad += 1  # \$HH を構成しない \ はエラーとして無視
            i += 1
            continue
        codes.append(b)
        i += 1
    return codes, bad


def interpret(codes, max_loops, max_slots):
    """譜面を解釈し (音, 種別) の列を返す。種別: A=発音, T=タイ, L=レガート。"""
    n = len(codes)
    slots = []
    connected = False
    prev = None
    pos = 0
    loops = 0
    idle = 0       # 最後の音の処理からの経過トークン数
    reserved = 0
    stop = "譜面の終わり"
    while pos < n:
        c = codes[pos]
        pos += 1
        idle += 1
        if idle > 2 * n + 2:
            stop = "音のない繰り返し"
            break
        if c == 0x00:
            stop = "NUL"
            break
        if c == 0x0D:
            if max_loops and loops >= max_loops:
                stop = "最大周回数"
                break
            loops += 1
            pos = 0
            continue
        if c == 0x02:
            if not connected:
                connected = True
                prev = None
            continue
        if c == 0x03:
            connected = False
            continue
        if SILENT <= c <= 0x7E:
            if len(slots) >= max_slots:
                stop = "最大秒数"
                break
            if connected and prev is not None:
                kind = "T" if c == prev else "L"
            else:
                kind = "A"
            slots.append((c, kind))
            prev = c
            idle = 0
            continue
        reserved += 1  # 予約の制御記号は無視
    return slots, stop, reserved


def render(slots, unit_sec, amp):
    import numpy as np

    n = len(slots)
    bounds = np.round(np.arange(n + 1) * unit_sec * SR).astype(np.int64)
    lens = np.diff(bounds)
    notes = np.array([s[0] for s in slots], dtype=np.float64)
    silent = notes == SILENT
    freq = np.repeat(np.where(silent, 0.0, 440.0 * 2.0 ** ((notes - 69) / 12.0)), lens)
    gain = np.repeat((~silent).astype(np.float64), lens)

    ramp = max(1, int(RAMP_SEC * SR))
    for i in range(n + 1):
        # 連続(タイ/レガート)でつながる境界以外は、前後に短いランプを入れて分離する
        if 0 < i < n and slots[i][1] != "A" and not silent[i] and not silent[i - 1]:
            continue
        b = bounds[i]
        r_out = min(ramp, int(lens[i - 1]) // 2) if i > 0 else 0
        r_in = min(ramp, int(lens[i]) // 2) if i < n else 0
        if r_out:
            gain[b - r_out:b] *= np.linspace(1.0, 0.0, r_out)
        if r_in:
            gain[b:b + r_in] *= np.linspace(0.0, 1.0, r_in)

    phase = np.cumsum(2.0 * np.pi * freq / SR)  # 位相は連続 (レガートでもクリックしない)
    sig = np.sin(phase) * gain * amp
    sig = np.concatenate([sig, np.zeros(int(0.05 * SR))])
    return sig.astype(np.float32)


def write_file(path, data):
    import soundfile as sf

    fmt, sub = FORMATS[os.path.splitext(path)[1].lower()]
    if fmt not in sf.available_formats():
        raise RuntimeError(f"この環境の libsndfile は {fmt} 出力に未対応です。.wav か .ogg を使ってください。")
    sf.write(path, data, SR, format=fmt, subtype=sub)


def play(data):
    try:
        import sounddevice as sd
    except Exception as e:  # PortAudio が見つからない場合など
        raise RuntimeError(f"直接再生を初期化できません ({e})。-o でファイルに書き出してください。")
    try:
        sd.play(data, SR)
        sd.wait()
    except KeyboardInterrupt:
        sd.stop()
    except Exception as e:
        raise RuntimeError(f"再生に失敗しました ({e})。-o でファイルに書き出してください。")


def build_parser():
    p = argparse.ArgumentParser(
        prog="sound_sim.py",
        description="譜面テキスト (spec_c) を解釈し、直接再生またはファイルに書き出す。",
        epilog=EPILOG,
        formatter_class=argparse.RawDescriptionHelpFormatter,
        allow_abbrev=False,
    )
    p.add_argument("score", nargs="?", help="譜面の文字列 (-i と併用不可)")
    p.add_argument("-i", "--input", metavar="FILE", help="譜面ファイル (バイナリで読む)")
    p.add_argument("-o", "--output", metavar="FILE", help="書き出し先 (.wav / .mp3 / .ogg)。省略時は直接再生")
    p.add_argument("--tick", type=float, default=30.0, metavar="N",
                   help="1音の長さ。1 tick = 1/60 秒 (既定 30 = 0.5秒)")
    p.add_argument("--vol", type=float, default=50.0, metavar="N", help="音量 0-100 (既定 50)")
    p.add_argument("--max-loops", type=int, default=3, metavar="N",
                   help="CR による先頭復帰の上限回数 (既定 3, 0 で回数無制限)")
    p.add_argument("--max-sec", type=float, default=60.0, metavar="S",
                   help="生成する長さの上限(秒) (既定 60, 常に有効)")
    p.add_argument("--usage", action="store_true", help="簡単な使い方を表示して終了")
    return p


def main(argv=None):
    parser = build_parser()
    args = parser.parse_args(argv)

    if args.usage:
        print(USAGE_TEXT)
        return 0
    if args.score is None and args.input is None:
        print(USAGE_TEXT, file=sys.stderr)
        return 2
    if args.score is not None and args.input is not None:
        parser.error("譜面の文字列と -i は同時に指定できません")
    if not args.tick > 0:
        parser.error("--tick は 0 より大きい値にしてください")
    if not 0 <= args.vol <= 100:
        parser.error("--vol は 0-100 で指定してください")
    if args.max_loops < 0 or not args.max_sec > 0:
        parser.error("--max-loops は 0 以上、--max-sec は 0 より大きい値にしてください")
    if args.output and os.path.splitext(args.output)[1].lower() not in FORMATS:
        parser.error("-o の拡張子は .wav / .mp3 / .ogg のいずれかにしてください")

    if args.input is not None:
        try:
            with open(args.input, "rb") as f:
                data = f.read()
        except OSError as e:
            print(f"sound_sim: 入力を読めません: {e}", file=sys.stderr)
            return 1
    else:
        data = os.fsencode(args.score)  # 引数の元のバイト列を得る

    unit_sec = args.tick * TICK_SEC
    codes, bad = tokenize(data)
    slots, stop, reserved = interpret(codes, args.max_loops, int(args.max_sec / unit_sec))
    print(f"[sound_sim] 音 {len(slots)} 個 / {len(slots) * unit_sec:.2f} 秒 / 終了: {stop}"
          f" / 無視した \\ {bad} / 無視した予約制御記号 {reserved}", file=sys.stderr)
    if not slots:
        print("[sound_sim] 再生する音がありません", file=sys.stderr)
        return 0

    try:
        sig = render(slots, unit_sec, args.vol / 100.0)
        if args.output:
            write_file(args.output, sig)
            print(f"[sound_sim] 書き出しました: {args.output}", file=sys.stderr)
        else:
            play(sig)
    except RuntimeError as e:
        print(f"sound_sim: {e}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
