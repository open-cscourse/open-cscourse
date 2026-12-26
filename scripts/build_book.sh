#!/usr/bin/env bash
# 全书：markdown -> typst -> PDF。需要 pandoc、typst，以及 scripts/fetch_fonts.sh 下载的字体和 Noto CJK。
set -euo pipefail
cd "$(dirname "$0")/.."
./scripts/fetch_fonts.sh >/dev/null
source ./scripts/version_env.sh
python3 scripts/assemble_book.py
./scripts/md2typ.sh build/book.md build/book-body.typ
sed -i '1i #import "/templates/style.typ": *' build/book-body.typ
cat > build/book.typ <<'TYP'
#import "/templates/book.typ": *
#show: book
#include "book-body.typ"
TYP
typst compile --root . --font-path .fonts "${TYPST_META_ARGS[@]}" build/book.typ build/book.pdf
echo "build/book.pdf: $(du -h build/book.pdf | cut -f1)"
