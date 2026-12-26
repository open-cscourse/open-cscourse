#!/usr/bin/env bash
# 构建独立实验指南 PDF 与实验幻灯片 PDF。
# Usage:
#   scripts/build_labs.sh              -> 构建全仓所有实验到 build/labs/<slug>/
#   scripts/build_labs.sh <dir|slug>   -> 仅构建指定实验
set -euo pipefail
cd "$(dirname "$0")/.."
./scripts/fetch_fonts.sh >/dev/null
source ./scripts/version_env.sh

build_one() {
  local target="$1"
  local info work slug name lab_dir out_dir
  info=$(python3 scripts/assemble_labs.py prepare "$target")
  work=$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["work"])' "$info")
  slug=$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["slug"])' "$info")
  name=$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["name"])' "$info")
  lab_dir=$(python3 -c 'import json,sys
for x in json.loads(sys.argv[1]):
    if x["slug"] == sys.argv[2]: print(x["dir"])
' "$(python3 scripts/assemble_labs.py list)" "$slug")

  if [ -x "$lab_dir/fig/build.sh" ]; then
    (cd "$lab_dir/fig" && ./build.sh)
  fi

  out_dir="build/labs/$slug"
  mkdir -p "$out_dir"

  if [ -f "$work/doc.md" ]; then
    ./scripts/md2typ.sh "$work/doc.md" "$work/doc-body.typ"
    sed -i '1i #import "/templates/style.typ": *' "$work/doc-body.typ"
    typst compile --root . --font-path .fonts "${TYPST_META_ARGS[@]}" "$work/doc.typ" "$out_dir/$name.pdf"
    echo "$out_dir/$name.pdf: $(du -h "$out_dir/$name.pdf" | cut -f1)"
  fi

  if [ -f "$work/slides.md" ]; then
    ./scripts/md2typ.sh "$work/slides.md" "$work/slides-body.typ"
    python3 - "$work/slides-body.typ" <<'PY'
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
    cat > "$work/slides.typ" <<'TYP'
#import "/templates/slides.typ": *
#import "slides-meta.typ": meta
#show: deck.with(meta: meta)
#include "slides-body.typ"
TYP
    typst compile --root . --font-path .fonts "${TYPST_META_ARGS[@]}" "$work/slides.typ" "$out_dir/$name-slides.pdf"
    echo "$out_dir/$name-slides.pdf: $(du -h "$out_dir/$name-slides.pdf" | cut -f1)"
  fi
}

if [ $# -gt 0 ]; then
  build_one "$1"
else
  mapfile -t slugs < <(python3 -c 'import json,sys
for x in json.loads(sys.stdin.read()): print(x["slug"])
' < <(python3 scripts/assemble_labs.py list))
  if [ "${#slugs[@]}" -eq 0 ]; then
    echo "当前仓库没有发现任何实验（**/labs/*/）"
    exit 0
  fi
  for s in "${slugs[@]}"; do
    build_one "$s"
  done
fi
