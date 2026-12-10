#!/usr/bin/env bash
# markdown -> typst 正文（不含版式），供书和幻灯片共用。Usage: md2typ.sh in.md out.typ
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
pandoc "$1" -f markdown-citations -t typst --wrap=none --lua-filter="$here/templates/callouts.lua" -o "$2"
# 没有标题的 figure（pandoc 把表格都包成 figure）补上 caption: none，否则 touying 会报错
sed -i 's/^#figure($/#figure(caption: none,/' "$2"
