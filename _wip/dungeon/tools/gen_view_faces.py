#!/usr/bin/env python3
"""
gen_view_faces.py - 一人称表示の壁面テーブルを生成して標準出力へ出す。

モデル:
  プレイヤーはセル中心。壁セルは固体ブロック。
  座標は前方を Z、右を X、上を Y とし、セル (d, s) は
  Z が d-0.5..d+0.5、X が s-0.5..s+0.5、Y が -0.5..0.5 を占める。
  投影は u = 16 + 7X/Z、v = 13 - 7Y/Z。画面は x=2..29、y=2..23。
  タイル中心が面の投影内にあるタイルを塗る。

範囲は奥行き2マス先までで、画面に投影される面を全て含む。
正面は d>=1 の面、側面は中心軸を向く面 (s>0 は左面、s<0 は右面)。
並びは遠い面から近い面へ。同深度では側面を先に、正面を後に描く。
近景が遠景を上書きするので、遮蔽の条件分岐は置かない。

出力形式 (src/rogue_draw.inc の face_table):
  .byte d, s, (y, x0, x1)*, $FF   を面ごとに繰り返し、最後に $FF

あわせて floor_table (階段セルの床面。d=1,2 のセル) と
vis_table (3D視界。セル中心への線分が内部を通る壁セルが遮蔽物) も出す。
vis_table 形式: .byte d, s, 遮蔽物の数, (bd, bs)* を繰り返し、最後に $FF
"""

from fractions import Fraction


def face_order():
    order = []
    for d in (2, 1, 0):
        sides = sorted((s for s in range(-4, 5) if s != 0),
                       key=lambda s: -abs(s))
        for s in sides:
            if d == 0 and abs(s) != 1:
                continue
            if d == 1 and abs(s) > 3:
                continue
            order.append(("side", d, s))
        if d >= 1:
            for s in (range(-3, 4) if d == 2 else range(-1, 2)):
                order.append(("front", d, s))
    return order


def face_rows(kind, d, s):
    rows = []
    for ty in range(2, 24):
        v = Fraction(2 * ty + 1, 2)
        yr = (13 - v) / 7
        xs = []
        for tx in range(2, 30):
            u = Fraction(2 * tx + 1, 2)
            xr = (u - 16) / 7
            if kind == "front":
                z = Fraction(2 * d - 1, 2)
                x = xr * z
                y = yr * z
                hit = (s - Fraction(1, 2) <= x <= s + Fraction(1, 2)
                       and abs(y) <= Fraction(1, 2))
            else:
                x = Fraction(s) - Fraction(1, 2) if s > 0 \
                    else Fraction(s) + Fraction(1, 2)
                if xr == 0 or (x > 0) != (xr > 0):
                    continue
                z = x / xr
                y = yr * z
                hit = (Fraction(2 * d - 1, 2) <= z <= Fraction(2 * d + 1, 2)
                       and abs(y) <= Fraction(1, 2))
            if hit:
                xs.append(tx)
        if xs:
            assert xs == list(range(xs[0], xs[-1] + 1))
            rows.append((ty, xs[0], xs[-1]))
    return rows


def floor_rows(d, s):
    rows = []
    for ty in range(2, 24):
        v = Fraction(2 * ty + 1, 2)
        yr = (13 - v) / 7
        if yr >= 0:
            continue
        z = Fraction(-1, 2) / yr
        xs = []
        for tx in range(2, 30):
            u = Fraction(2 * tx + 1, 2)
            x = (u - 16) / 7 * z
            if (Fraction(2 * d - 1, 2) <= z < Fraction(2 * d + 1, 2)
                    and s - Fraction(1, 2) <= x < s + Fraction(1, 2)):
                xs.append(tx)
        if xs:
            assert xs == list(range(xs[0], xs[-1] + 1))
            rows.append((ty, xs[0], xs[-1]))
    return rows


def vis_blockers(d, s):
    blockers = []
    for bd in range(3):
        for bs in range(-3, 4):
            if (bd, bs) in ((d, s), (0, 0)):
                continue
            lo, hi = Fraction(0), Fraction(1)
            ok = True
            for a, c in ((d, bd), (s, bs)):
                if a == 0:
                    if not c - Fraction(1, 2) < 0 < c + Fraction(1, 2):
                        ok = False
                else:
                    t1 = (c - Fraction(1, 2)) / a
                    t2 = (c + Fraction(1, 2)) / a
                    lo = max(lo, min(t1, t2))
                    hi = min(hi, max(t1, t2))
            if ok and lo < hi:
                blockers.append((bd, bs))
    return blockers


def main():
    print("face_table:")
    for kind, d, s in face_order():
        print(f"    ; {kind} d={d} s={s}")
        print(f"    .byte {d},${s & 0xFF:02X}")
        for y, x0, x1 in face_rows(kind, d, s):
            print(f"    .byte {y},{x0},{x1}")
        print("    .byte $FF")
    print("    .byte $FF")
    print("floor_table:")
    for d, ss in ((2, range(-2, 3)), (1, range(-1, 2))):
        for s in ss:
            print(f"    ; floor d={d} s={s}")
            print(f"    .byte {d},${s & 0xFF:02X}")
            for y, x0, x1 in floor_rows(d, s):
                print(f"    .byte {y},{x0},{x1}")
            print("    .byte $FF")
    print("    .byte $FF")
    print("vis_table:")
    for d, ss in ((0, range(-1, 2)), (1, range(-2, 3)), (2, range(-3, 4))):
        for s in ss:
            blockers = vis_blockers(d, s)
            cells = ",".join(f"{bd},${bs & 0xFF:02X}" for bd, bs in blockers)
            print(f"    .byte {d},${s & 0xFF:02X},{len(blockers)}"
                  + (f",{cells}" if cells else ""))
    print("    .byte $FF")


if __name__ == "__main__":
    main()
