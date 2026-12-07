#!/usr/bin/env bash
# markdown -> typst -> PDF. Needs pandoc and typst, plus a CJK font (Noto CJK).
set -euo pipefail
cd "$(dirname "$0")/.."
python3 scripts/assemble_book.py
pandoc build/book.md -s -t typst --wrap=none --toc --toc-depth=3 \
  -V title="OPEN CSCOURSE" -V subtitle="计算机系统导论与智能计算系统开源知识库" \
  -V mainfont="Noto Serif CJK SC" -V fontsize=10pt -V papersize=a4 \
  -V section-numbering="1.1.1.1.1" \
  -V header-includes='#show raw: set text(font: "Noto Sans Mono CJK SC", size: 8.5pt)
#set par(justify: true, leading: 0.72em)
#show heading: set block(above: 1.2em, below: 0.7em)' \
  -o build/book.typ
typst compile --font-path /usr/share/fonts build/book.typ build/book.pdf
echo "build/book.pdf: $(du -h build/book.pdf | cut -f1)"
