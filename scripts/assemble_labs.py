#!/usr/bin/env python3
"""独立实验指南与实验幻灯片装配脚本。
扫描全仓任意章/节/小节下的 labs/<实验名>/ 目录（完全独立于正式成书与正式 PPT）。
Usage:
  assemble_labs.py list              -> 输出 GitHub Actions / 构建脚本使用的 JSON 列表
  assemble_labs.py prepare <实验目录> -> 在 build/labs-work/<slug>/ 下生成 doc.md/doc.typ 与 slides.md/slides-meta.typ
"""
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from assemble_book import rebase, shift
from structure import ROOT, dirs, num


def load_parts():
    parts = {}
    for line in open(f"{ROOT}/scripts/parts.tsv", encoding="utf-8"):
        n, a, b = line.rstrip("\n").split("\t")
        for i in range(int(a), int(b) + 1):
            parts[i] = n
    return parts


def discover_labs():
    parts = load_parts()
    found = []

    def add_from(parent_rel, ci, cn, si=None, sn=None, ui=None, un=None):
        labs_root = f"{ROOT}/{parent_rel}/labs"
        if not os.path.isdir(labs_root):
            return
        for name in sorted(os.listdir(labs_root)):
            if name.startswith("."):
                continue
            full = f"{labs_root}/{name}"
            if not os.path.isdir(full):
                continue
            if not (os.path.exists(f"{full}/content.md") or os.path.exists(f"{full}/slides.md")):
                continue
            nums = [str(ci)] + ([str(si)] if si is not None else []) + ([str(ui)] if ui is not None else [])
            loc_id = ".".join(nums)
            loc_parts = [f"第 {ci} 章 {cn}"]
            if si is not None and ui is not None:
                loc_parts.append(f"{ci}.{si}.{ui} {un}")
            elif si is not None:
                loc_parts.append(f"{ci}.{si} {sn}")
            found.append(
                {
                    "idx": len(found) + 1,
                    "slug": f"{loc_id}-{name}",
                    "loc_id": loc_id,
                    "loc_label": "　".join(loc_parts),
                    "part": parts[ci],
                    "ci": ci,
                    "cn": cn,
                    "si": si,
                    "sn": sn,
                    "ui": ui,
                    "un": un,
                    "name": name,
                    "dir": f"{parent_rel}/labs/{name}",
                }
            )

    for cd in dirs(ROOT):
        ci, cn = num(cd), cd.split("-", 1)[1]
        add_from(cd, ci, cn)
        for sd in dirs(f"{ROOT}/{cd}"):
            si, sn = num(sd), sd.split("-", 1)[1]
            add_from(f"{cd}/{sd}", ci, cn, si, sn)
            for ud in dirs(f"{ROOT}/{cd}/{sd}"):
                ui, un = num(ud), ud.split("-", 1)[1]
                add_from(f"{cd}/{sd}/{ud}", ci, cn, si, sn, ui, un)
    return found


def sanitize_headings(md_text):
    """把标题里的全角空格换成普通半角空格，防止 book.typ 的 renumber 把实验标题改写成‘第 X 节’。"""
    out, fence = [], None
    for line in md_text.split("\n"):
        f = re.match(r"\s*(```+|~~~+)", line)
        if f:
            tok = f.group(1)
            if fence is None:
                fence = tok
            elif line.strip().startswith(fence):
                fence = None
            out.append(line)
            continue
        if fence is None and re.match(r"#{1,6} ", line):
            line = line.replace("　", " ")
        out.append(line)
    return "\n".join(out)


def q(val):
    return '"' + str(val).replace("\\", "\\\\").replace('"', '\\"') + '"'


def prepare_one(lab):
    work = f"{ROOT}/build/labs-work/{lab['slug']}"
    os.makedirs(work, exist_ok=True)
    d = lab["dir"]

    c_path = f"{ROOT}/{d}/content.md"
    if os.path.exists(c_path):
        raw = open(c_path, encoding="utf-8").read()
        m = re.match(r"\A#\s+(.*)\n", raw)
        title = m.group(1).strip() if m else lab["name"]
        body = re.sub(r"\A#\s+.*\n", "", raw)
        body = shift(sanitize_headings(rebase(body, d)), by=1).strip() + "\n"
        open(f"{work}/doc.md", "w", encoding="utf-8").write(body)
        open(f"{work}/doc.typ", "w", encoding="utf-8").write(
            '#import "/templates/book.typ": *\n'
            f"#show: book.with(title: {q(title)}, subtitle: {q('实验指南　' + lab['loc_label'])}, title-size: 32pt)\n"
            '#include "doc-body.typ"\n'
        )

    s_path = f"{ROOT}/{d}/slides.md"
    if os.path.exists(s_path):
        raw = open(s_path, encoding="utf-8").read().strip()
        m = re.match(r"\A#\s+(.*)", raw)
        title = m.group(1).strip() if m else lab["name"]
        body = rebase(re.sub(r"\A#\s+.*\n?", "", raw).strip(), d)
        open(f"{work}/slides.md", "w", encoding="utf-8").write(f"# {title}\n\n{body}\n")
        sec_expr = f"({lab['si']}, {q(lab['sn'])})" if lab["si"] is not None else "none"
        open(f"{work}/slides-meta.typ", "w", encoding="utf-8").write(
            f'#let meta = (part: "实验指南", lab: {q(title)}, loc: {q(lab["loc_label"])},\n'
            f'  chapter: ({lab["ci"]}, {q(lab["cn"])}), section: {sec_expr},\n'
            f"  subs: ((1, {q(title)}),), present: (1,), strict: true)\n"
        )
    print(json.dumps({"work": work, "slug": lab["slug"], "name": lab["name"]}, ensure_ascii=False))


def main():
    mode = sys.argv[1]
    labs = discover_labs()
    if mode == "list":
        slim = [{"idx": x["idx"], "slug": x["slug"], "name": x["name"], "dir": x["dir"]} for x in labs]
        print(json.dumps(slim, ensure_ascii=False))
    elif mode == "prepare":
        target = sys.argv[2].rstrip("/")
        rel = os.path.relpath(target, ROOT) if os.path.isabs(target) else target
        for lab in labs:
            if lab["dir"] == rel or lab["slug"] == target:
                prepare_one(lab)
                return
        sys.exit(f"未找到实验：{target}")
    else:
        sys.exit(f"未知子命令：{mode}")


if __name__ == "__main__":
    main()
