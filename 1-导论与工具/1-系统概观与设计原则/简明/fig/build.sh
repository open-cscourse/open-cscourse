#!/usr/bin/env bash
# 由 .typ 源文件重新生成本目录的 SVG 图。需要 typst 0.15 和仓库根目录下的 .fonts/。
set -euo pipefail
cd "$(dirname "$0")"
R=$(git rev-parse --show-toplevel)
for s in 0 1 2 3; do typst compile --root $R --font-path $R/.fonts --input stage=$s stack.typ stack-$s.svg; done
typst compile --root $R --font-path $R/.fonts latency.typ latency.svg
typst compile --root $R --font-path $R/.fonts naming.typ naming.svg
