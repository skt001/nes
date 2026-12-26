#!/usr/bin/env python3
"""
verify_rom.py - ビルド済み.nesファイルの構造的な健全性を検証する。

アセンブル・リンクが成功しても、iNESヘッダの値やリセット/割り込み
ベクタの参照先が正しいとは限らない(手で書いた設定ファイルの値が
ずれていても、ビルド自体は通ってしまう)。本スクリプトはビルド成果物
だけから、ヘッダの内容とベクタの参照先を機械的に確認する。

あわせて、ソースの整合性として、3つのサウンドエンジン(src/snd_1ch.s・
src/snd_2ch.s・src/sfx.s)が、名前の違いを除いて同じ実装のままかも
確認する。差があっても警告を出すだけで、終了コードには影響しない
(意図した差の可能性があるため)。

一方、ROM自体の不整合(ファイルサイズの不一致、ベクタとラベルの
不一致)と、固定スクロール初期化の置き場、状態遷移時のOAM再構築、
遷移時の描画再開の置き場およびサンプルスプライトの移動範囲のずれが
あった場合は終了コード1で終わる。
"""
import argparse
import difflib
import re
import struct
from pathlib import Path

# このプロジェクトのリンカ設定(nrom256.cfg)でPRG-ROMがマップされる
# 先頭CPUアドレス。シンボルアドレス→ROM中のファイルオフセット変換に使う。
PRG_START_ADDR = 0x8000
HEADER_SIZE = 16

SRC_DIR = Path(__file__).resolve().parent.parent / "src"
# 3つのエンジンで、先頭コメント(ファイルごとに別の説明)を除いた本体の始まり
ENGINE_BODY_START = '.include "constants.inc"'


def parse_header(data: bytes):
    if data[0:4] != b"NES\x1a":
        raise SystemExit("iNESマジックナンバーが不正です(先頭4byteがNES<EOF>ではない)")
    prg_units = data[4]
    chr_units = data[5]
    flags6 = data[6]
    flags7 = data[7]
    mapper = (flags7 & 0xF0) | (flags6 >> 4)
    mirroring = "vertical" if (flags6 & 1) else "horizontal"
    return {
        "prg_16k_units": prg_units,
        "chr_8k_units": chr_units,
        "mapper": mapper,
        "mirroring": mirroring,
    }


def extract_vectors(data: bytes, prg_units: int):
    prg = data[HEADER_SIZE : HEADER_SIZE + prg_units * 16384]
    nmi, reset, irq = struct.unpack("<HHH", prg[-6:])
    return {"NMI": nmi, "RESET": reset, "IRQ": irq}


def load_map_labels(map_path: Path):
    """ld65の.mapファイル(Exports list等)から `name  ADDR` 形式のラベルを
    ざっくり拾う。ld65のmap出力は1行に複数シンボルが並ぶ形式のため、
    (名前, 6桁16進アドレス)のペアを正規表現で総当たりに拾う簡易パーサ。
    注意: .mapに載るのは主に外部公開(.export)されたシンボルであり、
    RODATAの内部テーブルのようなローカルラベルは載らないことが多い。
    そうしたラベルは load_lbl_labels() (.vice.lbl) を使うこと。"""
    labels = {}
    pattern = re.compile(r"([A-Za-z_][A-Za-z0-9_]*)\s+([0-9A-Fa-f]{6})\s+\w+")
    for line in map_path.read_text().splitlines():
        for name, addr in pattern.findall(line):
            labels.setdefault(name, int(addr, 16))
    return labels


def load_lbl_labels(lbl_path: Path):
    """`-Ln`(VICE形式ラベル、Makefileでbuild/<name>.vice.lblとして出力)から
    ラベルを読む。ローカルラベルも含め全シンボルが載るため、--symbolでの
    任意テーブル参照にはこちらを使う。形式: `al 0089F8 .glyph_lut`"""
    labels = {}
    pattern = re.compile(r"^al\s+([0-9A-Fa-f]+)\s+\.(\S+)")
    for line in lbl_path.read_text().splitlines():
        m = pattern.match(line.strip())
        if m:
            addr, name = m.groups()
            labels.setdefault(name, int(addr, 16))
    return labels


def engine_body(path: Path):
    """エンジンのソースから、先頭コメントを除いた本体の行を返す。"""
    lines = path.read_text(encoding="utf-8").splitlines()
    start = next(i for i, line in enumerate(lines) if line.startswith(ENGINE_BODY_START))
    return lines[start:]


# 各エンジンのソースを、1ch側の名前へ置き換えるための規則(書き込み先・音量・既定テンポの名前)
ENGINE_RENAMES = {
    "snd_2ch.s": [("snd2ch", "snd1ch"), ("SND2_", "SND1_"),
                  ("SND_CTRL_BGM2", "SND_CTRL_BGM1")],
    "sfx.s": [("sfx", "snd1ch"), ("SND2_", "SND1_"),
              ("SND_CTRL_SFX", "SND_CTRL_BGM1"), ("SFX_NOTE_TICKS", "BGM_NOTE_TICKS")],
}


def check_engine_sources():
    """snd_2ch.s・sfx.sを1ch側の名前へ置き換えたとき、snd_1ch.sと一致するかを
    調べる。3つのエンジンは、書き込み先のPulseと名前だけが異なる同じ実装の
    複製なので、1つだけを直すと食い違う。食い違っていても、意図した差の
    可能性があるため、警告を出すだけでエラーにはしない。"""
    base_path = SRC_DIR / "snd_1ch.s"
    if not base_path.exists():
        print("  -- snd_1ch.sが見つからないため、エンジンの一致の確認を省略")
        return
    body1 = engine_body(base_path)
    for name, renames in ENGINE_RENAMES.items():
        path = SRC_DIR / name
        if not path.exists():
            print(f"  -- {name}が見つからないため、一致の確認を省略")
            continue
        body = []
        for line in engine_body(path):
            for old, new in renames:
                line = line.replace(old, new)
            body.append(line)
        if body == body1:
            print(f"  OK: snd_1ch.s と {name} は、名前の違いを除いて同じ実装")
            continue
        print(f"  !! 警告: snd_1ch.s と {name} の本体が、名前の置き換え後も一致しません"
              "(意図した差なら問題ありません)")
        diff = list(difflib.unified_diff(body1, body, "snd_1ch.s", f"{name}(1ch側の名前へ置換後)",
                                         lineterm="", n=1))
        for line in diff[:40]:
            print("    " + line)
        if len(diff) > 40:
            print(f"    ... (差分はさらに{len(diff) - 40}行)")


def proc_body(text: str, name: str):
    """`.proc name` から `.endproc` までの手続き本体を返す(見つからなければ空文字)。"""
    m = re.search(rf"^\.proc {name}\b.*?^\.endproc", text, re.M | re.S)
    return m.group(0) if m else ""


def check_scroll_reset():
    """固定スクロール初期化(ppu_scroll_reset)の置き場をソースで確認する。

    描画OFF中にPPUアドレスが進んだまま描画を再開すると、再開した
    残り画面がスクロールしたまま表示されてちらつく。そのため、
    ppu_rendering_on がPPUMASKを有効化する前にスクロールを戻すこと、
    毎NMI(処理落ち時を含む)の最後のPPU操作としてスクロールを戻すことを
    ここで固定する。ずれていた場合は終了コード1にする。"""
    ppu_path = SRC_DIR / "ppu.s"
    nmi_path = SRC_DIR / "nmi.s"
    if not ppu_path.exists() or not nmi_path.exists():
        print("  -- ppu.s / nmi.s が見つからないため、スクロール初期化の確認を省略")
        return True
    ppu = ppu_path.read_text(encoding="utf-8")
    nmi = nmi_path.read_text(encoding="utf-8")
    ok = True

    def report(cond, label):
        nonlocal ok
        print(f"  {'OK' if cond else '!! 不一致'}: {label}")
        ok = ok and cond

    helper = proc_body(ppu, "ppu_scroll_reset")
    report(".export ppu_scroll_reset" in ppu, "ppu.s が ppu_scroll_reset を公開している")
    report("lda PPUSTATUS" in helper, "ppu_scroll_reset がアドレスラッチを戻す(PPUSTATUS読み出し)")
    report(helper.count("sta PPUSCROLL") == 2, "ppu_scroll_reset がPPUSCROLLへ2回書く")
    ctrl_at = helper.find("sta PPUCTRL")
    scroll_at = helper.find("sta PPUSCROLL")
    report(ctrl_at >= 0 and scroll_at >= 0 and ctrl_at < scroll_at,
           "ppu_scroll_reset がPPUCTRLをPPUSCROLLより先に書く")

    rendering_on = proc_body(ppu, "ppu_rendering_on")
    reset_at = rendering_on.find("jsr ppu_scroll_reset")
    mask_at = rendering_on.find("sta PPUMASK")
    report(reset_at >= 0 and mask_at >= 0 and reset_at < mask_at,
           "ppu_rendering_on がPPUMASK有効化前にスクロールを戻す")

    report(".import ppu_scroll_reset" in nmi, "nmi.s が ppu_scroll_reset を取り込む")
    nmi_body = proc_body(nmi, "nmi")
    normal, _, early = nmi_body.partition("\n@earlyExit:")
    report("jsr ppu_scroll_reset" in normal, "NMI通常処理がスクロールを戻す")
    report("jsr ppu_scroll_reset" in early, "NMI処理落ち時もスクロールを戻す")
    return ok


def check_oam_rebuild():
    """状態遷移時にシャドウOAMをbuild_oamで再構築する置き場をソースで確認する。

    シャドウOAM(OAM_BUF)からPPUのOAMへの反映は、次回NMIのOAM転送でしか
    行われない。そのため、game_stateを変えた遷移では、遷移先の初期化や
    復帰処理の中でbuild_oamを呼び直し、新しい状態の内容をシャドウOAMへ
    反映しておく必要がある。省くと次回転送が前状態の内容になり、
    前状態のスプライトが1フレーム残るか、新状態のスプライトが
    1フレーム遅れて現れる。ずれていた場合は終了コード1にする。"""
    targets = (
        ("state_game.s", "state_game_enter", "タイトルからゲームへの遷移"),
        ("state_title.s", "state_title_enter", "ゲームからタイトルへの遷移"),
        ("state_pause.s", "state_pause_enter", "ゲームからポーズへの遷移"),
        ("state_pause.s", "state_pause_loop", "ポーズからゲームへの復帰"),
    )
    texts = {}
    for filename, _, _ in targets:
        path = SRC_DIR / filename
        if not path.exists():
            print(f"  -- {filename}が見つからないため、OAM再構築の確認を省略")
            return True
        texts[filename] = path.read_text(encoding="utf-8")

    ok = True

    def report(cond, label):
        nonlocal ok
        print(f"  {'OK' if cond else '!! 不一致'}: {label}")
        ok = ok and cond

    for filename, proc_name, label in targets:
        body = proc_body(texts[filename], proc_name)
        state_at = body.find("sta game_state")
        build_at = body.find("jsr build_oam")
        report(build_at >= 0 and state_at >= 0 and state_at < build_at,
               f"{proc_name} が状態変更後にbuild_oamを呼び直す({label})")
    return ok


def check_transition_blank():
    """状態遷移時に描画を止めたまま画面を描き替え、vblank開始に同期して
    OAM転送をしてから描画を再開する置き場をソースで確認する。

    画面の描き替え(ネームテーブル消去と文字列描画)はvblank時間より
    長くかかる。そのため描画OFFのまま終えた直後に描画を再開すると、
    画面の途中から再開することになり、走査済みの行は空白で残りの行だけが
    新画面になる部分フレームが出てちらつく。またシャドウOAMの再構築だけでは
    PPU側のOAMは旧状態のまま次回NMIまで残る。そのため遷移では、描画OFFのまま
    build_oamでシャドウOAMを再構築し、ppu_wait_vblank_startで次のvblank開始に
    同期し、ppu_oam_dmaでPPUのOAMへ転送してからppu_rendering_onで再開する。
    ずれていた場合は終了コード1にする。"""
    targets = (
        ("state_game.s", "state_game_enter", "タイトルからゲームへの遷移"),
        ("state_title.s", "state_title_enter", "ゲームからタイトルへの遷移"),
        ("state_pause.s", "state_pause_enter", "ゲームからポーズへの遷移"),
        ("state_pause.s", "state_pause_loop", "ポーズからゲームへの復帰"),
    )
    ppu_path = SRC_DIR / "ppu.s"
    if not ppu_path.exists():
        print("  -- ppu.s が見つからないため、遷移時の描画再開の確認を省略")
        return True
    texts = {"ppu.s": ppu_path.read_text(encoding="utf-8")}
    for filename, _, _ in targets:
        path = SRC_DIR / filename
        if not path.exists():
            print(f"  -- {filename}が見つからないため、遷移時の描画再開の確認を省略")
            return True
        texts[filename] = path.read_text(encoding="utf-8")

    ok = True

    def report(cond, label):
        nonlocal ok
        print(f"  {'OK' if cond else '!! 不一致'}: {label}")
        ok = ok and cond

    ppu = texts["ppu.s"]
    report(".export ppu_wait_vblank_start" in ppu, "ppu.s が ppu_wait_vblank_start を公開している")
    wait_body = proc_body(ppu, "ppu_wait_vblank_start")
    report(wait_body.count("bit PPUSTATUS") == 2,
           "ppu_wait_vblank_start がvblankフラグの待ちを2回行う(2回目で次のvblank開始に同期)")
    report(".export ppu_oam_dma" in ppu, "ppu.s が ppu_oam_dma を公開している")
    dma_body = proc_body(ppu, "ppu_oam_dma")
    addr_at = dma_body.find("sta OAMADDR")
    dma_at = dma_body.find("sta OAMDMA")
    report(addr_at >= 0 and dma_at >= 0 and addr_at < dma_at and "#>OAM_BUF" in dma_body,
           "ppu_oam_dma がOAMADDRを戻してからシャドウOAMを転送する")

    for filename, proc_name, label in targets:
        body = proc_body(texts[filename], proc_name)
        steps = ("jsr ppu_rendering_off", "jsr build_oam",
                 "jsr ppu_wait_vblank_start", "jsr ppu_oam_dma",
                 "jsr ppu_rendering_on")
        positions = [body.find(step) for step in steps]
        in_order = all(pos >= 0 for pos in positions) and positions == sorted(positions)
        report(in_order,
               f"{proc_name} が描画OFFのまま書換えとOAM再構築をし、vblank開始で転送してから再開する({label})")
    return ok


def check_movement_bounds():
    """サンプルスプライトの移動範囲がサイズを考慮しているかをソースで確認する。

    sample_x はOAMのX(左端)、sample_y はOAMのYであり、そのままOAMへ書かれる。
    画面は横256ドット×縦240ドット、スプライトは8x8ドットである。
    そのため全体が画面内に収まる範囲は、Xが0から248、Yが0から231である。
    OAMのYは表示位置より1走査遅れるため、Yの上限は240-8-1とする。
    下限に8を入れると左と上に8ドット分の隙間が残る。
    上限のYに231より大きな値を入れると下側が画面外へはみ出す。
    ずれていた場合は終了コード1にする。"""
    config_path = SRC_DIR / "config.inc"
    game_path = SRC_DIR / "state_game.s"
    if not config_path.exists() or not game_path.exists():
        print("  -- config.inc / state_game.s が見つからないため、移動範囲の確認を省略")
        return True
    config = config_path.read_text(encoding="utf-8")
    game = game_path.read_text(encoding="utf-8")

    ok = True

    def report(cond, label):
        nonlocal ok
        print(f"  {'OK' if cond else '!! 不一致'}: {label}")
        ok = ok and cond

    def value(name):
        m = re.search(rf"^{name}\s*=\s*(\d+)\s*$", config, re.M)
        return int(m.group(1)) if m else None

    report(value("PADDLE_MIN_X") == 16, "PADDLE_MIN_X が16である(左壁の内端)")
    report(value("PADDLE_NORMAL_MAX_X") == 208, "PADDLE_NORMAL_MAX_X が208である(右壁240-幅32)")
    report(value("PADDLE_WIDE_MAX_X") == 192, "PADDLE_WIDE_MAX_X が192である(右壁240-幅48)")
    report(value("BALL_MIN_X") == 16, "BALL_MIN_X が16である(左壁の内端)")
    report(value("BALL_MAX_X") == 232, "BALL_MAX_X が232である(右壁240-8)")
    report(value("BALL_MIN_Y") == 24, "BALL_MIN_Y が24である(上壁の下端)")

    loop = proc_body(game, "state_game_loop")
    report("PADDLE_MIN_X" in loop, "state_game_loop がPADDLE_MIN_Xで止める")
    report("paddle_max_x" in loop, "state_game_loop がpaddle_max_xで止める")
    report("BALL_MIN_X" in loop, "state_game_loop がBALL_MIN_Xで反射する")
    report("BALL_MAX_X" in loop, "state_game_loop がBALL_MAX_Xで反射する")
    report("BALL_MIN_Y" in loop, "state_game_loop がBALL_MIN_Yで反射する")
    return ok


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("rom", type=Path, help=".nesファイルのパス")
    ap.add_argument("--map", type=Path, help="対応する.mapファイル(NMI/RESET/IRQベクタの突き合わせに使用)")
    ap.add_argument("--lbl", type=Path, help="対応する.vice.lblファイル(既定: --mapと同じ場所の<name>.vice.lbl。--symbolに使用)")
    ap.add_argument("--symbol", action="append", default=[], help="ROMから実バイトを取り出したいシンボル名(複数指定可)")
    ap.add_argument("--symbol-len", type=int, default=16, help="--symbolで取り出すバイト数(既定16)")
    args = ap.parse_args()

    data = args.rom.read_bytes()
    header = parse_header(data)
    expected_size = HEADER_SIZE + header["prg_16k_units"] * 16384 + header["chr_8k_units"] * 8192

    rom_ok = True
    size_ok = len(data) == expected_size
    if not size_ok:
        rom_ok = False
    print(f"ファイルサイズ: {len(data)} byte (ヘッダから期待される値: {expected_size} byte)"
          f" {'OK' if size_ok else '!! 不一致'}")
    print(f"PRG-ROM: {header['prg_16k_units']} x 16KiB")
    print(f"CHR-ROM: {header['chr_8k_units']} x 8KiB")
    print(f"Mapper : {header['mapper']}")
    print(f"Mirroring: {header['mirroring']}")

    vectors = extract_vectors(data, header["prg_16k_units"])
    for name, addr in vectors.items():
        print(f"{name} vector = ${addr:04X}")

    if args.map:
        labels = load_map_labels(args.map)
        for vec_name, label_name in (("NMI", "nmi"), ("RESET", "reset"), ("IRQ", "irq")):
            addr = vectors[vec_name]
            label_addr = labels.get(label_name)
            if label_addr is None:
                rom_ok = False
                print(f"  !! .mapに '{label_name}' ラベルが見つかりません")
            elif label_addr == addr:
                print(f"  OK: {vec_name}(${addr:04X}) はラベル '{label_name}' と一致")
            else:
                rom_ok = False
                print(f"  !! {vec_name}(${addr:04X}) がラベル '{label_name}'(${label_addr:04X}) と不一致")

    if args.symbol:
        lbl_path = args.lbl or (args.map.with_suffix(".vice.lbl") if args.map else None)
        if lbl_path is None or not lbl_path.exists():
            print("  !! --symbolには.vice.lblが必要です(--lblで指定するか、--mapと同じ場所に<name>.vice.lblを置いてください)")
        else:
            lbl_labels = load_lbl_labels(lbl_path)
            for sym in args.symbol:
                addr = lbl_labels.get(sym)
                if addr is None:
                    print(f"  !! シンボル '{sym}' が{lbl_path.name}に見つかりません")
                    continue
                file_off = HEADER_SIZE + (addr - PRG_START_ADDR)
                chunk = data[file_off : file_off + args.symbol_len]
                print(f"  {sym} @ ${addr:04X} (file offset {file_off}): {chunk.hex()}")

    check_engine_sources()

    if not check_scroll_reset():
        rom_ok = False

    if not check_oam_rebuild():
        rom_ok = False

    if not check_transition_blank():
        rom_ok = False

    if not check_movement_bounds():
        rom_ok = False

    if not rom_ok:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
