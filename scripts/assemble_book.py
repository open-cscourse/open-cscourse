#!/usr/bin/env python3
"""Assemble every 小节's content.md into one markdown file for the whole book.
Headings: 篇 #, 章 ##, 节 ###, 小节 ####, so a content.md (# 小节, ## 主题) is shifted down by 3."""
import os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from structure import walk, ROOT
def rebase(text, d):
    """小节里的相对图片路径改成相对仓库根的绝对路径（typst 以 --root . 编译）。"""
    return re.sub(r'(!\[(?:(?!\]\()[^\n])*\]\()(?![a-z]+://|/)([^)\s]+)', lambda m: f'{m.group(1)}/{d}/{m.group(2)}', text)
CN = '一二三四五六七八九十'
def shift(text, by=3):
    out, fence = [], None
    for line in text.split('\n'):
        f = re.match(r'\s*(```+|~~~+)', line)
        if f:
            tok = f.group(1)
            if fence is None: fence = tok
            elif line.strip().startswith(fence): fence = None
            out.append(line); continue
        if fence is None and re.match(r'#{1,6} ', line): line = '#' * by + line
        out.append(line)
    return '\n'.join(out)
def main():
    o, part, chap, sec = [], None, None, None
    rows = list(walk())
    has_content = {(ci, si) for _, ci, _, si, _, ui, _, d in rows if ui is not None and os.path.exists(f'{ROOT}/{d}/content.md')}
    for pname, ci, cn, si, sn, ui, un, d in rows:
        if pname != part: part = pname; o += [f'# 第{CN[len([x for x in o if x.startswith("# ")])]}篇　{pname}', '']
        if (ci, cn) != chap: chap = (ci, cn); o += [f'## 第 {ci} 章　{cn}', '']
        if (ci, si) != sec:
            sec = (ci, si); o += [f'### {ci}.{si}　{sn}', '']
            r = f'{ROOT}/{ci}-{cn}/{si}-{sn}/README.md'
            if os.path.exists(r):
                body = open(r, encoding='utf-8').read().split('\n')
                intro = [l for l in body[1:] if l.strip() and not l.startswith(('#', '|'))]
                if intro: o += [intro[0], '']
            if (ci, si) not in has_content:
                o += ['（本节的小节尚未划分。）', '']
        if ui is None: continue
        c = f'{ROOT}/{d}/content.md'
        if not os.path.exists(c): continue
        o += [f'#### {ci}.{si}.{ui}　{un}', '']
        t = open(c, encoding='utf-8').read()
        t = rebase(re.sub(r'\A#\s+.*\n', '', t), d)        # drop the 小节 title, the heading above replaces it
        o += [shift(t).strip(), '']
    os.makedirs(f'{ROOT}/build', exist_ok=True)
    open(f'{ROOT}/build/book.md', 'w', encoding='utf-8').write('\n'.join(o) + '\n')
    print(f'{ROOT}/build/book.md', sum(1 for x in o if x.startswith('#### ')), '个小节')
if __name__ == '__main__': main()
