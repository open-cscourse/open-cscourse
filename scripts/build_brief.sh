#!/usr/bin/env bash
# 简明版。Usage: build_brief.sh book          -> build/book-brief.pdf（全书）
#               环境变量 BRIEF_BUILD 可改输出目录（相对仓库根，默认 build）
#               build_brief.sh slides <章号>  -> build/slides-brief/<章号>-<章名>.pdf（一章一份幻灯片）
set -euo pipefail
cd "$(dirname "$0")/.."
B=${BRIEF_BUILD:-build}   # 输出目录（相对仓库根）；几个人同时构建时各设一个，例如 build/me
export BRIEF_BUILD=$B
./scripts/fetch_fonts.sh >/dev/null
source ./scripts/version_env.sh
if [ "$1" = book ]; then
  python3 scripts/assemble_brief.py book
  ./scripts/md2typ.sh $B/brief.md $B/brief-body.typ
  sed -i '1i #import "/templates/style.typ": *' $B/brief-body.typ
  cat > $B/brief.typ <<'TYP'
#import "/templates/book.typ": *
#show: book.with(subtitle: "计算机系统导论与智能计算系统　简明版")
#include "brief-body.typ"
TYP
  typst compile --root . --font-path .fonts "${TYPST_META_ARGS[@]}" $B/brief.typ $B/book-brief.pdf
  echo "$B/book-brief.pdf: $(du -h $B/book-brief.pdf | cut -f1)"
else
  src=$(python3 scripts/assemble_brief.py slides "$2")
  MAX_BYTES=0 bash -c "source ./scripts/version_env.sh; source <(sed -n '/^compile()/,/^}/p' scripts/build_slides.sh); compile '${src#$PWD/}'"
fi
