#!/usr/bin/env bash
# 简明版。Usage: build_brief.sh book          -> build/brief.pdf（全书）
#               build_brief.sh slides <章号>  -> build/brief-slides/<章号>-<章名>.pdf（一章一份幻灯片）
set -euo pipefail
cd "$(dirname "$0")/.."
./scripts/fetch_fonts.sh >/dev/null
if [ "$1" = book ]; then
  python3 scripts/assemble_brief.py book
  ./scripts/md2typ.sh build/brief.md build/brief-body.typ
  sed -i '1i #import "/templates/style.typ": *' build/brief-body.typ
  cat > build/brief.typ <<'TYP'
#import "/templates/book.typ": *
#show: book.with(subtitle: "计算机系统导论与智能计算系统　简明版")
#include "brief-body.typ"
TYP
  typst compile --root . --font-path .fonts build/brief.typ build/brief.pdf
  echo "build/brief.pdf: $(du -h build/brief.pdf | cut -f1)"
else
  src=$(python3 scripts/assemble_brief.py slides "$2")
  MAX_BYTES=0 bash -c "source <(sed -n '/^compile()/,/^}/p' scripts/build_slides.sh); compile '${src#$PWD/}'"
fi
