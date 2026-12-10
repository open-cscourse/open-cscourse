#!/usr/bin/env python3
"""简明版：每节目录下的 简明/content.md 与 简明/slides.md。
Usage: assemble_brief.py book            -> build/brief.md（全书，篇 #、章 ##、节 ###、节内各部分 ####）
       assemble_brief.py slides <章号>   -> build/brief-slides/<章号>-<章名>.md 与 -meta.typ（一章一份，= 是节）
       assemble_brief.py chapters        -> 有简明版幻灯片的章，GitHub Actions matrix 用的 JSON"""
import json, os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from structure import walk, ROOT
from assemble_book import rebase, shift, CN
def sections():
    """(篇, 章号, 章名, 节号, 节名, 节目录)，按全书顺序，每节一次"""
    seen = []
    for p, ci, cn, si, sn, *_ in walk():
        if not seen or seen[-1][1:4:2] != (ci, si): seen.append((p, ci, cn, si, sn, f'{ci}-{cn}/{si}-{sn}'))
    return seen
mode = sys.argv[1]
B = os.environ.get('BRIEF_BUILD', 'build')   # 输出目录（相对仓库根），几个人同时构建时各用各的
if mode == 'book':
    o, part, chap = [], None, None
    for p, ci, cn, si, sn, d in sections():
        if p != part: part = p; o += [f'# 第{CN[len([x for x in o if x.startswith("# ")])]}篇　{p}', '']
        if ci != chap:
            chap = ci; o += [f'## 第 {ci} 章　{cn}', '']
            intro = f'{ROOT}/{ci}-{cn}/简明.md'
            if os.path.exists(intro):
                t = re.sub(r'\A#\s+.*\n', '', open(intro, encoding='utf-8').read())
                o += [rebase(t, f'{ci}-{cn}').strip(), '']
        o += [f'### {ci}.{si}　{sn}', '']
        c = f'{ROOT}/{d}/简明/content.md'
        if os.path.exists(c):
            t = re.sub(r'\A#\s+.*\n', '', open(c, encoding='utf-8').read())
            o += [shift(rebase(t, f'{d}/简明')).strip(), '']
        else: o += ['（本节简明版待写。）', '']
    os.makedirs(f'{ROOT}/{B}', exist_ok=True)
    open(f'{ROOT}/{B}/brief.md', 'w', encoding='utf-8').write('\n'.join(o) + '\n')
    print(f'{ROOT}/{B}/brief.md')
elif mode == 'chapters':
    out = {}
    for p, ci, cn, si, sn, d in sections():
        if os.path.exists(f'{ROOT}/{d}/简明/slides.md'): out[ci] = cn
    print(json.dumps([{'id': str(k), 'name': v} for k, v in sorted(out.items())], ensure_ascii=False))
elif mode == 'slides':
    want = int(sys.argv[2])
    secs = [s for s in sections() if s[1] == want]
    o, present = [], []
    for p, ci, cn, si, sn, d in secs:
        f = f'{ROOT}/{d}/简明/slides.md'
        if not os.path.exists(f): continue
        t = re.sub(r'\A#\s+.*\n', '', open(f, encoding='utf-8').read().strip())
        o += [f'# {ci}.{si}　{sn}', '', rebase(t, f'{d}/简明'), '']; present.append(si)
    if not present: sys.exit(f'第 {want} 章没有简明版幻灯片')
    p, ci, cn = secs[0][:3]
    os.makedirs(f'{ROOT}/{B}/brief-slides', exist_ok=True)
    path = f'{ROOT}/{B}/brief-slides/{ci}-{cn}.md'
    open(path, 'w', encoding='utf-8').write('\n'.join(o) + '\n')
    q = lambda x: '"' + str(x).replace('\\', '\\\\').replace('"', '\\"') + '"'
    open(path[:-3] + '-meta.typ', 'w', encoding='utf-8').write(
        f'#let meta = (part: {q(p)}, chapter: ({ci}, {q(cn)}), section: none,\n'
        f'  subs: ({", ".join(f"({s[3]}, {q(s[4])})" for s in secs)},),\n'
        f'  present: ({", ".join(map(str, present))},),\n  strict: true)\n')
    print(path)
