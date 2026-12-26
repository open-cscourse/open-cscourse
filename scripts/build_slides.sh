#!/usr/bin/env bash
# 一个节 -> 一份幻灯片 PDF。Usage: build_slides.sh <章号>.<节号>
# 节的幻灯片源超过 MAX_BYTES 时（typst 会耗尽 CI 内存），改为每个小节单独出一个 PDF。
set -euo pipefail
cd "$(dirname "$0")/.."
MAX_BYTES=${MAX_BYTES:-300000}
./scripts/fetch_fonts.sh >/dev/null
source ./scripts/version_env.sh

compile() {  # compile <markdown>；封面与目录页的信息来自 assemble_slides.py 生成的 -meta.typ
  local src=$1 base="${1%.md}" name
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
            out.append('#focus-slide[#metadata[' + l[3:] + ']<oc-topic>' + l[3:] + ']'); continue
    out.append(l)
hdr = '#import "@preview/touying:0.8.0": *\n#import themes.metropolis: *\n#import "/templates/style.typ": *\n'
open(p, 'w', encoding='utf-8').write(hdr + '\n'.join(out))
PY
  cat > "$base.typ" <<TYP
#import "/templates/slides.typ": *
#import "$name-meta.typ": meta
#show: deck.with(meta: meta)
#include "$name-body.typ"
TYP
  typst compile --root . --font-path .fonts "${TYPST_META_ARGS[@]}" "$base.typ" "$base.pdf"
  echo "$base.pdf: $(du -h "$base.pdf" | cut -f1)"
}

python3 scripts/assemble_slides.py "$1"
src=$(ls build/slides/"$1"-*.md)
name=$(basename "${src%.md}")
if [ "$(wc -c < "$src")" -le "$MAX_BYTES" ]; then
  compile "$src"
else
  echo "$src 超过 $MAX_BYTES 字节，按小节分别编译"
  rm "$src"
  for u in $(python3 -c "
import sys; sys.path.insert(0, 'scripts'); from structure import walk
import os
print(' '.join(str(r[5]) for r in walk() if f'{r[1]}.{r[3]}' == '$1' and r[7] and os.path.exists(r[7] + '/slides.md')))"); do
    python3 scripts/assemble_slides.py "$1" "$u" >/dev/null
    s=$(ls build/slides/"$1.$u"-*.md)
    n=$(basename "${s%.md}")
    compile "$s"
  done
fi
