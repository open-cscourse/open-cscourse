#!/usr/bin/env bash
# 由 .typ 源文件重新生成本目录的 SVG 图。需要 typst 0.15 和仓库根目录下的 .fonts/。
set -euo pipefail
cd "$(dirname "$0")"
R=$(git rev-parse --show-toplevel)
T="typst compile --root $R --font-path $R/.fonts"
for f in cycles array shape machine dataflow pipe; do $T $f.typ $f.svg; done
for s in 0 1; do $T --input stage=$s roof.typ roof-$s.svg; done
for s in 0 1; do $T --input stage=$s axes.typ axes-$s.svg; done
