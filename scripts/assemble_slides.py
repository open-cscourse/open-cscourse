#!/usr/bin/env python3
"""Assemble one 节's slide deck from its 小节 slides.md files.
Usage: assemble_slides.py <章号>.<节号> [小节号]   -> build/slides/<章号>.<节号>[.<小节号>]-<名>.md"""
import os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from structure import walk, ROOT
def rebase(text, d):
    """小节里的相对图片路径改成相对仓库根的绝对路径（typst 以 --root . 编译）。"""
    return re.sub(r'(!\[[^\]]*\]\()(?![a-z]+://|/)([^)\s]+)', lambda m: f'{m.group(1)}/{d}/{m.group(2)}', text)
want = sys.argv[1]
rows = [r for r in walk() if f'{r[1]}.{r[3]}' == want and r[7]]
only = int(sys.argv[2]) if len(sys.argv) > 2 else None
if only is not None: rows = [r for r in rows if r[5] == only]
if not rows: sys.exit(f'no 小节 in 节 {want}')
ci, cn, si, sn = rows[0][1], rows[0][2], rows[0][3], rows[0][4]
o = []
n = 0
for _, _, _, _, _, ui, un, d in rows:
    f = f'{ROOT}/{d}/slides.md'
    if not os.path.exists(f): continue
    t = open(f, encoding='utf-8').read().strip()
    t = rebase(re.sub(r'\A#\s+.*\n', '', t), d)                     # replace the 小节 title slide with a numbered one
    o += [f'# {ci}.{si}.{ui}　{un}', '', t, '']; n += 1
os.makedirs(f'{ROOT}/build/slides', exist_ok=True)
p = f'{ROOT}/build/slides/{ci}.{si}-{sn}.md' if only is None else f'{ROOT}/build/slides/{ci}.{si}.{only}-{rows[0][6]}.md'
open(p, 'w', encoding='utf-8').write('\n'.join(o) + '\n')
print(p, n, '个小节')
