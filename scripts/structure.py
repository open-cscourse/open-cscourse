#!/usr/bin/env python3
"""The book's structure, read from the directory tree plus scripts/parts.tsv."""
import os, re
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
num = lambda n: int(re.match(r'(\d+)-', n).group(1))
def dirs(path):
    out = [d for d in os.listdir(path) if re.match(r'\d+-', d) and os.path.isdir(f'{path}/{d}')]
    return sorted(out, key=num)
def walk():
    """yields (篇, 章号, 章名, 节号, 节名, 小节号, 小节名, 小节目录) ; 小节 fields are None for an empty 节"""
    parts = {}
    for l in open(f'{ROOT}/scripts/parts.tsv', encoding='utf-8'):
        n, a, b = l.rstrip('\n').split('\t')
        for i in range(int(a), int(b) + 1): parts[i] = n
    for cd in dirs(ROOT):
        ci, cn = num(cd), cd.split('-', 1)[1]
        for sd in dirs(f'{ROOT}/{cd}'):
            si, sn = num(sd), sd.split('-', 1)[1]
            subs = dirs(f'{ROOT}/{cd}/{sd}')
            if not subs: yield (parts[ci], ci, cn, si, sn, None, None, None); continue
            for ud in subs:
                yield (parts[ci], ci, cn, si, sn, num(ud), ud.split('-', 1)[1], f'{cd}/{sd}/{ud}')
