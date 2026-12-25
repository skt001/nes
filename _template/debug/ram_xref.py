#!/usr/bin/env python3
"""
ram_xref.py - RAM変数の参照関係(どのファイルが書き、どのファイルが読むか)を
ソースから導出する。

変数の追加・変更の影響範囲を調べるための補助ツールで、ビルドや検証の
必須手順ではない。必要なときだけ実行する。標準ライブラリのみで動く。

    python3 debug/ram_xref.py                 全変数の一覧(大きさ・書き手・読み手)
    python3 debug/ram_xref.py --var NAME      1変数の参照箇所(ファイル:行、読み書き)
    python3 debug/ram_xref.py --shared        複数ファイルが書く変数
    python3 debug/ram_xref.py --check         整合の検査(ERRORがあれば終了コード1)
    python3 debug/ram_xref.py --compare DIR   別のsrcディレクトリとの参照関係の差分
                                              (--rename OLD=NEW で名前の対応を渡せる)
    --src DIR で対象のsrcディレクトリを変えられる(既定: src)。

--checkが検査すること:
  ERROR  ram.sの変数とram.incの宣言の食い違い
  ERROR  どこからも参照されない変数
  ERROR  説明に「〜専用」とあるのに、実際の参照が専用の範囲を超えている
         (〜が手続き名なら、その手続きのあるファイルだけが読めて、
          「引数」と書いていなければ書くのも同じファイルだけ。
          〜がファイル名ならそのファイルだけ。どちらでもなければ、
          読むファイルが1つだけであること)
  WARN   説明が空の変数

限界: 読み書きの判定は命令のニーモニックによる簡易判定で、間接参照
(ptr0経由など)や、ほかの手続きへの引数渡しの先は追跡しない。変数名の
一致はコメントを除いたコード部の単語単位で見る。結果は調査の手がかり
として使い、最終判断はソースを読んで行う。
"""
import argparse
import re
import sys
from pathlib import Path

WRITE_OPS = {"sta", "stx", "sty", "inc", "dec"}
SHIFT_OPS = {"asl", "lsr", "rol", "ror"}
SKIP_DIRECTIVES = (".export", ".exportzp", ".import", ".importzp", ".proc",
                   ".endproc", ".segment", ".include")


def strip_comment(line):
    in_str = False
    for i, ch in enumerate(line):
        if ch == '"':
            in_str = not in_str
        elif ch == ";" and not in_str:
            return line[:i]
    return line


def load(src):
    """src ディレクトリから参照関係を作る。"""
    src = Path(src)
    defs, order, seg = {}, [], None
    for line in (src / "ram.s").read_text(encoding="utf-8").splitlines():
        m = re.match(r'\s*\.segment\s+"(\w+)"', line)
        if m:
            seg = m.group(1)
        m = re.match(r"^([A-Za-z_]\w*):\s*\.res\s+(\S+)", line)
        if m:
            defs[m.group(1)] = {"seg": seg, "size": m.group(2)}
            order.append(m.group(1))
    decl = {}
    for line in (src / "ram.inc").read_text(encoding="utf-8").splitlines():
        m = re.match(r"\.import(?:zp)?\s+([^;]+?)\s*(?:;(.*))?$", line)
        if m:
            names = [n.strip() for n in m.group(1).split(",")]
            for n in names:
                decl[n] = (m.group(2) or "").strip()
    procs = {}
    refs = {n: [] for n in defs}          # name -> [(file, line_no, 'r'/'w'/'rw')]
    names_re = re.compile(r"[A-Za-z_]\w*")
    for path in sorted(list(src.glob("*.s")) + list(src.glob("*.inc"))):
        if path.name in ("ram.s", "ram.inc"):
            continue
        for no, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            code = strip_comment(raw)
            m = re.match(r"\s*\.proc\s+(\w+)", code)
            if m:
                procs[m.group(1)] = path.name
            body = re.sub(r"^\s*[@A-Za-z_]\w*:\s*", "", code).strip()
            if not body or body.startswith(SKIP_DIRECTIVES):
                continue
            tokens = [t for t in names_re.findall(body) if t in defs]
            if not tokens:
                continue
            op = body.split()[0].lower()
            operand = body[len(body.split()[0]):].strip().lower()
            if op in WRITE_OPS:
                kind = "w" if op in ("sta", "stx", "sty") else "rw"
            elif op in SHIFT_OPS and operand not in ("", "a"):
                kind = "rw"
            else:
                kind = "r"
            for t in set(tokens):
                refs[t].append((path.name, no, kind))
    return {"defs": defs, "order": order, "decl": decl, "procs": procs, "refs": refs}


def files_of(refs, want):
    return sorted({f for f, _, k in refs if want in k})


def short(files):
    return ",".join(f[:-2] if f.endswith(".s") else f for f in files) or "-"


def cmd_list(x):
    print(f"{'変数':26} {'区分':9} {'大きさ':>10}  書き手 / 読み手")
    for n in x["order"]:
        d, r = x["defs"][n], x["refs"][n]
        print(f"{n:26} {d['seg']:9} {d['size']:>10}  {short(files_of(r, 'w'))} / {short(files_of(r, 'r'))}")
    print(f"\n{len(x['order'])} 変数")


def cmd_var(x, name):
    if name not in x["defs"]:
        print(f"{name}: ram.s に定義がありません")
        return 1
    d = x["defs"][name]
    print(f"{name}  [{d['seg']}  .res {d['size']}]")
    print(f"説明: {x['decl'].get(name, '') or '(なし)'}")
    for f, no, k in x["refs"][name]:
        print(f"  {f}:{no}  {k}")
    return 0


def cmd_shared(x):
    for n in x["order"]:
        w = files_of(x["refs"][n], "w")
        if len(w) >= 2:
            print(f"{n:26} 書き手: {short(w)}  /  読み手: {short(files_of(x['refs'][n], 'r'))}")


def cmd_check(x):
    errors, warns = [], []
    ram_names, inc_names = set(x["defs"]), set(x["decl"])
    for n in sorted(ram_names - inc_names):
        errors.append(f"{n}: ram.s にあるが ram.inc に宣言がない")
    for n in sorted(inc_names - ram_names):
        errors.append(f"{n}: ram.inc にあるが ram.s に定義がない")
    for n in x["order"]:
        refs = x["refs"][n]
        if not refs:
            errors.append(f"{n}: どこからも参照されていない")
        desc = x["decl"].get(n, "")
        if not desc and n != "OAM_BUF":
            warns.append(f"{n}: 説明が空")
        if "専用" not in desc or not refs:
            continue
        m = re.search(r"([A-Za-z0-9_.]+)専用", desc)
        owner = m.group(1) if m else "この用途"      # 手続き名・ファイル名が読み取れない書き方
        readers, writers = files_of(refs, "r"), files_of(refs, "w")
        if owner in x["procs"]:
            ofile = x["procs"][owner]
        elif owner.endswith(".s"):
            ofile = owner
        else:
            ofile = None
        if ofile:
            bad_r = [f for f in readers if f != ofile]
            bad_w = [] if "引数" in desc else [f for f in writers if f != ofile]
            if bad_r or bad_w:
                errors.append(f"{n}: 「{owner}専用」だが {ofile} 以外が{'読み' if bad_r else '書き'}"
                              f"({short(bad_r or bad_w)})")
        elif len(readers) >= 2:
            errors.append(f"{n}: 「{owner}専用」だが読むファイルが複数({short(readers)})")
    for w in warns:
        print("WARN ", w)
    for e in errors:
        print("ERROR", e)
    print(f"\nERROR {len(errors)} 件 / WARN {len(warns)} 件 / 変数 {len(x['order'])} 個")
    return 1 if errors else 0


def cmd_compare(new, old, renames):
    mp = dict(renames)
    old_names = {mp.get(n, n): n for n in old["order"]}
    added = [n for n in new["order"] if n not in old_names]
    removed = [o for n, o in old_names.items() if n not in new["defs"]]
    print("追加:", ", ".join(added) or "なし")
    print("削除:", ", ".join(removed) or "なし")
    changed = 0
    for n in new["order"]:
        if n not in old_names:
            continue
        o = old_names[n]
        a = (files_of(old["refs"][o], "w"), files_of(old["refs"][o], "r"))
        b = (files_of(new["refs"][n], "w"), files_of(new["refs"][n], "r"))
        if a != b:
            changed += 1
            print(f"変更: {n}\n   書き {short(a[0])} -> {short(b[0])}\n   読み {short(a[1])} -> {short(b[1])}")
    print(f"参照関係が変わった既存変数: {changed} 個")


def main():
    ap = argparse.ArgumentParser(description="RAM変数の参照関係を導出する(任意利用)")
    ap.add_argument("--src", default="src")
    ap.add_argument("--var")
    ap.add_argument("--shared", action="store_true")
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--compare", metavar="DIR")
    ap.add_argument("--rename", action="append", default=[], metavar="OLD=NEW")
    a = ap.parse_args()
    x = load(a.src)
    if a.var:
        return cmd_var(x, a.var)
    if a.shared:
        return cmd_shared(x) or 0
    if a.check:
        return cmd_check(x)
    if a.compare:
        renames = dict(r.split("=", 1) for r in a.rename)   # 比較先(DIR)の名前 -> このsrcの名前
        cmd_compare(x, load(a.compare), renames)
        return 0
    cmd_list(x)
    return 0


if __name__ == "__main__":
    sys.exit(main())
