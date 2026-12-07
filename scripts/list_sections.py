#!/usr/bin/env python3
"""List the 节 that have at least one slides.md, as a GitHub Actions matrix."""
import json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from structure import walk, ROOT
out = {}
for _, ci, cn, si, sn, ui, un, d in walk():
    if d and os.path.exists(f'{ROOT}/{d}/slides.md'): out[f'{ci}.{si}'] = sn
m = [{'id': k, 'name': v} for k, v in sorted(out.items(), key=lambda x: [int(y) for y in x[0].split('.')])]
print(json.dumps(m, ensure_ascii=False))
