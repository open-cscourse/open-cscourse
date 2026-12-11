#!/usr/bin/env bash
# 由 .typ 源文件重新生成本目录的 SVG 图。需要 typst 0.15 和仓库根目录下的 .fonts/。
set -euo pipefail
cd "$(dirname "$0")"
R=$(git rev-parse --show-toplevel)
for s in 0 1 2 3 4 5 6; do typst compile --root $R --font-path $R/.fonts --input stage=$s digital.typ digital-$s.svg; done
