#!/usr/bin/env python3
"""Geometric SVG bounding-box checker for Typst + CeTZ textbook figures.

Automatically detects and fails with non-zero exit code on:
1. Text overflowing its enclosing box (rect / rounded-rect):
   Any CeTZ `content(...)` block whose center lies inside a drawn box (w >= 14pt, h >= 10pt)
   must have its left/right/top/bottom edges stay within the box (tolerance 2.0pt).
2. Text clipped outside the SVG viewBox.

Usage:
  scripts/check_svg_boxes.py                        # scan entire repo (honoring scripts/svg-box-legacy.txt)
  scripts/check_svg_boxes.py <svg_or_dir> [...]     # strict check on specific files/dirs (no legacy exemptions)
  scripts/check_svg_boxes.py --strict               # scan entire repo with zero exemptions
"""

import argparse
import glob
import os
import re
import sys
import xml.etree.ElementTree as ET


REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DEFAULT_LEGACY_LIST = os.path.join(REPO_ROOT, "scripts", "svg-box-legacy.txt")


def parse_transform(t_str: str) -> tuple[float, float, float, float, float, float]:
    m = (1.0, 0.0, 0.0, 1.0, 0.0, 0.0)
    if not t_str:
        return m
    for fn, args_s in re.findall(r"(\w+)\(([^)]*)\)", t_str):
        vals = [float(x) for x in re.split(r"[\s,]+", args_s.strip()) if x]
        if fn == "translate":
            n = (1.0, 0.0, 0.0, 1.0, vals[0], vals[1] if len(vals) > 1 else 0.0)
        elif fn == "scale":
            n = (vals[0], 0.0, 0.0, vals[1] if len(vals) > 1 else vals[0], 0.0, 0.0)
        elif fn == "matrix" and len(vals) == 6:
            n = (vals[0], vals[1], vals[2], vals[3], vals[4], vals[5])
        else:
            continue
        a1, b1, c1, d1, e1, f1 = m
        a2, b2, c2, d2, e2, f2 = n
        m = (
            a1 * a2 + c1 * b2,
            b1 * a2 + d1 * b2,
            a1 * c2 + c1 * d2,
            b1 * c2 + d1 * d2,
            a1 * e2 + c1 * f2 + e1,
            b1 * e2 + d1 * f2 + f1,
        )
    return m


def path_bbox(
    d_str: str, m: tuple[float, float, float, float, float, float]
) -> tuple[tuple[float, float, float, float] | None, bool, int]:
    tokens = re.findall(
        r"[MmLlHhVvCcZz]|[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?", d_str
    )
    cx = cy = sx = sy = 0.0
    pts: list[tuple[float, float]] = []
    i = 0
    cmd: str | None = None
    has_close = False
    n_seg = 0
    while i < len(tokens):
        tk = tokens[i]
        if tk.isalpha():
            cmd = tk
            i += 1
            if cmd in ("Z", "z"):
                has_close = True
                cx, cy = sx, sy
            continue
        if cmd == "M":
            cx, cy = float(tokens[i]), float(tokens[i + 1])
            i += 2
            sx, sy = cx, cy
            pts.append((cx, cy))
            cmd = "L"
        elif cmd == "m":
            cx += float(tokens[i])
            cy += float(tokens[i + 1])
            i += 2
            sx, sy = cx, cy
            pts.append((cx, cy))
            cmd = "l"
        elif cmd == "L":
            cx, cy = float(tokens[i]), float(tokens[i + 1])
            i += 2
            pts.append((cx, cy))
            n_seg += 1
        elif cmd == "l":
            cx += float(tokens[i])
            cy += float(tokens[i + 1])
            i += 2
            pts.append((cx, cy))
            n_seg += 1
        elif cmd == "H":
            cx = float(tokens[i])
            i += 1
            pts.append((cx, cy))
            n_seg += 1
        elif cmd == "h":
            cx += float(tokens[i])
            i += 1
            pts.append((cx, cy))
            n_seg += 1
        elif cmd == "V":
            cy = float(tokens[i])
            i += 1
            pts.append((cx, cy))
            n_seg += 1
        elif cmd == "v":
            cy += float(tokens[i])
            i += 1
            pts.append((cx, cy))
            n_seg += 1
        elif cmd == "C":
            pts.extend(
                [
                    (float(tokens[i]), float(tokens[i + 1])),
                    (float(tokens[i + 2]), float(tokens[i + 3])),
                    (float(tokens[i + 4]), float(tokens[i + 5])),
                ]
            )
            cx, cy = float(tokens[i + 4]), float(tokens[i + 5])
            i += 6
            n_seg += 1
        elif cmd == "c":
            pts.extend(
                [
                    (cx + float(tokens[i]), cy + float(tokens[i + 1])),
                    (cx + float(tokens[i + 2]), cy + float(tokens[i + 3])),
                    (cx + float(tokens[i + 4]), cy + float(tokens[i + 5])),
                ]
            )
            cx += float(tokens[i + 4])
            cy += float(tokens[i + 5])
            i += 6
            n_seg += 1
        else:
            i += 1
    if not pts:
        return None, False, 0
    a, b, c, d, e, f = m
    xs = [a * x + c * y + e for x, y in pts]
    ys = [b * x + d * y + f for x, y in pts]
    return (min(xs), min(ys), max(xs), max(ys)), has_close, n_seg


def check_svg_file(svg_path: str, tol_pt: float = 2.0) -> list[str]:
    errs: list[str] = []
    try:
        root = ET.parse(svg_path).getroot()
    except Exception as exc:
        return [f"{os.path.basename(svg_path)}: SVG XML 解析失败 ({exc})"]

    vb = [float(x) for x in root.attrib.get("viewBox", "0 0 0 0").split()]
    vw, vh = (vb[2], vb[3]) if len(vb) == 4 else (0.0, 0.0)
    boxes: list[tuple[float, float, float, float]] = []
    tboxes: list[tuple[tuple[float, float, float, float], int]] = []

    def walk(el: ET.Element, cur_m: tuple[float, float, float, float, float, float]) -> None:
        if el.tag.endswith("defs"):
            return
        m = cur_m
        if "transform" in el.attrib:
            a1, b1, c1, d1, e1, f1 = cur_m
            a2, b2, c2, d2, e2, f2 = parse_transform(el.attrib["transform"])
            m = (
                a1 * a2 + c1 * b2,
                b1 * a2 + d1 * b2,
                a1 * c2 + c1 * d2,
                b1 * c2 + d1 * d2,
                a1 * e2 + c1 * f2 + e1,
                b1 * e2 + d1 * f2 + f1,
            )
        children = list(el)
        for idx, ch in enumerate(children):
            ctag = ch.tag.split("}")[-1]
            if ctag == "defs":
                continue
            cm = m
            if "transform" in ch.attrib:
                a1, b1, c1, d1, e1, f1 = m
                a2, b2, c2, d2, e2, f2 = parse_transform(ch.attrib["transform"])
                cm = (
                    a1 * a2 + c1 * b2,
                    b1 * a2 + d1 * b2,
                    a1 * c2 + c1 * d2,
                    b1 * c2 + d1 * d2,
                    a1 * e2 + c1 * f2 + e1,
                    b1 * e2 + d1 * f2 + f1,
                )
            if ctag == "path" and "d" in ch.attrib:
                fill = ch.attrib.get("fill", "")
                stroke = ch.attrib.get("stroke", "")
                if fill == "none" and not stroke:
                    if idx + 1 < len(children) and children[idx + 1].tag.endswith("g"):
                        ng = sum(
                            1 for u in children[idx + 1].iter() if u.tag.endswith("use")
                        )
                        bb, _, _ = path_bbox(ch.attrib["d"], cm)
                        if bb and ng > 0 and (bb[2] - bb[0]) > 0.5 and (bb[3] - bb[1]) > 0.5:
                            tboxes.append((bb, ng))
                else:
                    bb, closed, nseg = path_bbox(ch.attrib["d"], cm)
                    if bb and closed and nseg >= 4:
                        w = bb[2] - bb[0]
                        h = bb[3] - bb[1]
                        if not (vw > 0 and w > 0.96 * vw and h > 0.96 * vh) and w >= 14.0 and h >= 10.0:
                            boxes.append(bb)
            elif ctag == "g":
                walk(ch, m)

    walk(root, (1.0, 0.0, 0.0, 1.0, 0.0, 0.0))
    bname = os.path.basename(svg_path)

    for tb, ng in tboxes:
        tx0, ty0, tx1, ty1 = tb
        tw, th = tx1 - tx0, ty1 - ty0
        tcx, tcy = 0.5 * (tx0 + tx1), 0.5 * (ty0 + ty1)

        if vw > 0 and (tx0 < -tol_pt or tx1 > vw + tol_pt or ty0 < -tol_pt or ty1 > vh + tol_pt):
            errs.append(
                f"{bname}: 文字超出画布边界（字框 ({tx0:.1f},{ty0:.1f})-({tx1:.1f},{ty1:.1f}) vs 画布 {vw:.1f}x{vh:.1f}pt）"
            )

        cands = [b for b in boxes if b[0] <= tcx <= b[2] and b[1] <= tcy <= b[3]]
        if not cands:
            continue
        cands.sort(key=lambda b: (b[2] - b[0]) * (b[3] - b[1]))
        bx0, by0, bx1, by1 = cands[0]
        bw, bh = bx1 - bx0, by1 - by0
        over_x = max(0.0, bx0 - tx0) + max(0.0, tx1 - bx1)
        over_y = max(0.0, by0 - ty0) + max(0.0, ty1 - by1)
        if over_x > tol_pt or over_y > tol_pt:
            errs.append(
                f"{bname}: 文字超出外框（{ng} 个字形宽 {tw:.1f}pt×高 {th:.1f}pt，外框仅 {bw:.1f}pt×{bh:.1f}pt，"
                f"横向溢出 {over_x:.1f}pt、纵向溢出 {over_y:.1f}pt；请加宽 rect、精简字数或分行）"
            )
    return errs


def load_legacy_list(path: str) -> set[str]:
    if not path or not os.path.isfile(path):
        return set()
    out: set[str] = set()
    with open(path, encoding="utf-8") as fh:
        for line in fh:
            s = line.strip()
            if s and not s.startswith("#"):
                out.add(s)
    return out


def collect_svgs(targets: list[str]) -> list[str]:
    if not targets:
        found = glob.glob(os.path.join(REPO_ROOT, "**", "*.svg"), recursive=True)
        out = []
        for p in sorted(found):
            rel = os.path.relpath(p, REPO_ROOT).replace(os.sep, "/")
            if rel.startswith(("build/", ".git/")):
                continue
            out.append(p)
        return out
    out = []
    for t in targets:
        if os.path.isfile(t) and t.endswith(".svg"):
            out.append(os.path.abspath(t))
        elif os.path.isdir(t):
            fig_d = os.path.join(t, "fig")
            if os.path.isdir(fig_d):
                out.extend(sorted(os.path.abspath(p) for p in glob.glob(os.path.join(fig_d, "*.svg"))))
            else:
                out.extend(
                    sorted(
                        os.path.abspath(p)
                        for p in glob.glob(os.path.join(t, "**", "*.svg"), recursive=True)
                        if "/build/" not in p and "/.git/" not in p
                    )
                )
    return out


def main() -> int:
    parser = argparse.ArgumentParser(description="检查 Typst+CeTZ 生成的 SVG 是否存在文字超出外框或画布。")
    parser.add_argument("targets", nargs="*", help="待检查的 SVG 文件或目录；留空时扫描全仓")
    parser.add_argument("--tol", type=float, default=2.0, help="允许的几何误差（pt，默认 2.0）")
    parser.add_argument("--ignore-list", default=None, help="历史豁免清单路径（全仓扫描默认使用 scripts/svg-box-legacy.txt）")
    parser.add_argument("--strict", action="store_true", help="忽略历史豁免清单，严格检查全部 SVG")
    args = parser.parse_args()

    svgs = collect_svgs(args.targets)
    legacy: set[str] = set()
    if not args.strict:
        if args.ignore_list is not None:
            legacy = load_legacy_list(args.ignore_list)
        elif not args.targets and os.path.isfile(DEFAULT_LEGACY_LIST):
            legacy = load_legacy_list(DEFAULT_LEGACY_LIST)

    all_errs: list[str] = []
    skipped = 0
    checked = 0
    for s in svgs:
        rel = os.path.relpath(s, REPO_ROOT).replace(os.sep, "/")
        if rel in legacy:
            skipped += 1
            continue
        checked += 1
        for e in check_svg_file(s, tol_pt=args.tol):
            all_errs.append(f"{rel}: {e}")

    if all_errs:
        print(f"FAIL  检查 {checked} 张 SVG（历史豁免 {skipped} 张），检测到 {len(all_errs)} 处文字超出外框：")
        for e in all_errs:
            print(f"  - {e}")
        return 1
    msg = f"PASS  {checked} 张 SVG 几何外框检查全部通过（零文字出框）"
    if skipped:
        msg += f"（另含 {skipped} 张早期保护区历史图见 scripts/svg-box-legacy.txt）"
    print(msg)
    return 0


if __name__ == "__main__":
    sys.exit(main())
