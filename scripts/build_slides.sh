#!/usr/bin/env bash
# 一个节 -> 一份幻灯片 PDF。Usage: build_slides.sh <章号>.<节号>
set -euo pipefail
cd "$(dirname "$0")/.."
./scripts/fetch_fonts.sh >/dev/null
python3 scripts/assemble_slides.py "$1"
src=$(ls build/slides/"$1"-*.md)
base="${src%.md}"
name=$(basename "$base")
./scripts/md2typ.sh "$src" "$base-body.typ"
# 只有标题、没有内容的幻灯片是主题分隔页，换成 focus-slide
python3 - "$base-body.typ" <<'PY'
import re, sys
p = sys.argv[1]; L = open(p, encoding='utf-8').read().split('\n'); out = []
for i, l in enumerate(L):
    if l.startswith('== '):
        j = i + 1
        while j < len(L) and (not L[j].strip() or re.fullmatch(r'<[^>]*>', L[j].strip())): j += 1
        if j == len(L) or L[j].startswith('='):
            out.append('#focus-slide[' + l[3:] + ']'); continue
    out.append(l)
hdr = '#import "@preview/touying:0.8.0": *\n#import themes.metropolis: *\n#import "/templates/style.typ": *\n'
open(p, 'w', encoding='utf-8').write(hdr + '\n'.join(out))
PY
cat > "$base.typ" <<TYP
#import "/templates/slides.typ": *
#show: deck.with(title: [${name#*-}], subtitle: [OPEN CSCOURSE · ${1}])
#include "$name-body.typ"
TYP
typst compile --root . --font-path .fonts "$base.typ" "$base.pdf"
echo "$base.pdf: $(du -h "$base.pdf" | cut -f1)"
